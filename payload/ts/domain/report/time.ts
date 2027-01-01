// Where the time of a run went, worked out from what was recorded: from the approval of its plan to its end, or to the moment it is asked
// for, which is handed in. What the record holds nothing of is told as not recorded and never as none.
import type { TaskId } from "../../core/ids.ts";
import { chooses, tells } from "../../core/rule.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { AgentEntry } from "../agents/types.ts";
import { fullTestRunsOf, type MadeTestRun, type NamedTestRun } from "../evidence/test-runs.ts";
import { PLAN } from "../plan/steps.ts";
import type { Task } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import { landingReportOf } from "./landings.ts";
import { approvedAt, countedIn, type RecordedRun, secondsFrom } from "./run-of-a-report.ts";
import type { ReturnedLanding, TimeAccount } from "./types.ts";
import { timeAtWork } from "./work.ts";

const sum = (values: readonly number[]): number => values.reduce((all, one) => all + one, 0);

// ---- spans of time between two entries

/** A time from one entry to another. */
interface Span {
  readonly from: Timestamp;
  /** Null while nothing has ended it. */
  readonly to: Timestamp | null;
}
/** A question that was put to the principal. */
interface PutQuestion extends Span {
  /** Null while it is open. */
  readonly closed: "answered" | "cause-gone" | null;
}

/** How long it lasted up to a moment. What an agent did may have ended later than that. */
const lasted = ({ from, to }: Span, until: Timestamp): number => Math.max(0, secondsFrom(from, to === null || to > until ? until : to));
/** The seconds in which at least one of them lasted. They are in the order they began. */
function secondsOfAny(spans: readonly Span[], until: Timestamp): number {
  let all = 0;
  let counted = 0;
  for (const { from, to } of spans) {
    const end = secondsOf(to ?? until);
    all += Math.max(0, end - Math.max(counted, secondsOf(from)));
    counted = Math.max(counted, end);
  }
  return all;
}

/** Each question put since a moment, in the order they were put. */
function questionsPut(counted: readonly RunEntry[], since: Timestamp): readonly PutQuestion[] {
  const put = new Map<string, PutQuestion>();
  for (const { at, entry } of counted) {
    if (entry.kind === "open-question-asked") put.set(entry.question, { from: at, to: null, closed: null });
    const open = entry.kind === "open-question-closed" ? put.get(entry.question) : undefined;
    if (entry.kind === "open-question-closed" && open !== undefined) put.set(entry.question, { ...open, to: at, closed: entry.how });
  }
  return [...put.values()].filter(({ from }) => from > since);
}

function questionsOf(counted: readonly RunEntry[], since: Timestamp | null, until: Timestamp): TimeAccount["questions"] {
  if (since === null) return null;
  const put = questionsPut(counted, since);
  const answered = put.filter(({ closed }) => closed === "answered");
  return { put: put.length, answered: answered.length, waitedSeconds: sum(answered.map((one) => lasted(one, until))), openSeconds: secondsOfAny(put, until) };
}

/** A halt given while another stands is the same halt in other words. */
function haltsOf(counted: readonly RunEntry[]): readonly Span[] {
  const halts: Span[] = [];
  for (const { at, entry } of counted) {
    const last = halts.at(-1);
    if (entry.kind === "halt-given" && last?.to !== null) halts.push({ from: at, to: null });
    if (entry.kind === "halt-ended" && last !== undefined) halts.splice(-1, 1, { ...last, to: at });
  }
  return halts;
}

// ---- the account

/** A run and what was read of it. */
export interface AccountedRun {
  readonly run: RecordedRun;
  /** The agents that worked for the run. */
  readonly agents: readonly Pick<AgentEntry, "at" | "joined" | "state" | "task">[];
  /** The tasks of its plan. */
  readonly planned: readonly Pick<Task, "id" | "minutes">[];
  /** The whole test command as it is approved, and the test runs of the project in the order of their results. */
  readonly fullTestRuns: { readonly named: NamedTestRun; readonly made: readonly MadeTestRun[] };
  /** How long each task waited for room on the machine. Null where that is not known. */
  readonly waitsForRoom: readonly { readonly task: TaskId; readonly seconds: number }[] | null;
  /** The entries of the sessions that directed the run. */
  readonly sessions: readonly SessionEntry[];
  readonly now: Timestamp;
}

/** From the first review to the last landing of a task that mends a cause some review found. */
function reviewOf({ reviews: [first], resolutions, causeLinks }: Pick<RunState, "reviews" | "resolutions" | "causeLinks">, landed: ReadonlyMap<TaskId, Timestamp>): TimeAccount["review"] {
  if (first === undefined) return null;
  const mending = new Set([...resolutions.flatMap(({ resolution, task }) => (resolution === "fix" && task !== null ? [task] : [])), ...causeLinks.map(({ task }) => task)]);
  const after = [...mending].flatMap((task) => landed.get(task) ?? []).filter((at) => at > first.at);
  return { seconds: Math.max(0, ...after.map((at) => secondsFrom(first.at, at))), fixes: after.length };
}

function decisionsOf(decisions: RunState["decisions"], since: Timestamp | null, until: Timestamp): TimeAccount["decisions"] {
  const ruled = [...decisions.values()].flatMap(({ recommended, ruled: by }) => {
    if (since === null || by === null || by.at <= since || by.at > until) return [];
    return [by.direction === null ? "own" : by.ruling === recommended ? "recommended" : "other"];
  });
  const howMany = (how: string): number => ruled.filter((one) => one === how).length;
  return { asRecommended: howMany("recommended"), otherwise: howMany("other"), byTheOrchestrator: howMany("own") };
}

export const accountOfTheTime = chooses({
  name: "account-of-the-time",
  decides: "A run's time is counted from the approval of its plan to its end, or to now while it is open, and nothing after the end counts. What several did at once is added up, for it is their time and not the clock's.",
  appliesTo: "tool",
  decide: ({ run, agents, planned, fullTestRuns: { named, made }, waitsForRoom, sessions, now }: AccountedRun): TimeAccount => {
    const { state } = run;
    // A closed run may be looked back on at any time, and its figures are then those of its end.
    const until = state.closed?.at ?? now;
    const inTime = <One extends { readonly at: Timestamp }>(all: readonly One[]): readonly One[] => all.filter(({ at }) => at <= until);
    const counted = inTime(countedIn(run));
    const approved = approvedAt(counted, PLAN);

    const halts = haltsOf(counted);
    const { madeReady, returns } = landingReportOf({ run, made: [], until, among: null });
    const worked = timeAtWork(counted);
    const landed = planned.flatMap(({ id, minutes }) => {
      const work = worked.get(id);
      return minutes === null || work === undefined || work.landedAt === null ? [] : [{ minutes, seconds: work.seconds }];
    });
    // One at a time, since the length of a run is known only beside its own result.
    const ofTheRun = made.filter(({ run: { intended } }) => intended.at >= state.begunAt);
    const full = ofTheRun.flatMap((one) => inTime(fullTestRunsOf(named, [one])).map(({ passed, at }) => ({ passed, seconds: secondsFrom(one.run.intended.at, at) })));
    const endsOfTurns = inTime(sessions).filter(({ at }) => at >= state.begunAt).map(({ entry }) => entry);
    return {
      began: state.begunAt, approved, until, ended: state.closed?.how ?? null,
      agents: inTime(agents).flatMap(({ at, joined, state: is, task }) => (joined === null ? [] : [{ agent: joined.agent, task, seconds: lasted({ from: at, to: "at" in is ? is.at : null }, until) }])),
      questions: questionsOf(counted, approved, until),
      waitingForRoom: waitsForRoom === null ? null : sum(waitsForRoom.map(({ seconds }) => seconds)),
      halted: sum(halts.map((one) => lasted(one, until))), halts: halts.length,
      madeReady, returns,
      review: reviewOf({ reviews: inTime(state.reviews), resolutions: inTime(state.resolutions), causeLinks: inTime(state.causeLinks) }, new Map(counted.flatMap(({ at, entry }) => (entry.kind === "landed" ? [[entry.task, at]] : [])))),
      fullTestRuns: { passed: full.filter(({ passed }) => passed).length, failed: full.filter(({ passed }) => !passed).length, seconds: sum(full.map(({ seconds }) => seconds)) },
      tasks: { landed: landed.length, workedSeconds: sum(landed.map(({ seconds }) => seconds)), plannedMinutes: sum(landed.map(({ minutes }) => minutes)) },
      decisions: decisionsOf(state.decisions, approved, until),
      actionsTold: inTime(state.pendingActionsTold).map(({ action }) => action),
      turnEnds: { all: endsOfTurns.filter(({ kind }) => kind === "turn-ended").length, late: endsOfTurns.filter((entry) => entry.kind === "answer-was-late" && entry.event === "turn-end").length },
    };
  },
});

// ---- its lines

/** Each value there is with the number of times it is there, the commonest first. Of two as common the first one stands first. */
function tally(values: readonly string[]): { readonly names: readonly string[]; readonly times: readonly string[] } {
  const counts = [...Map.groupBy(values, (one) => one)].map(([name, same]) => ({ name, times: same.length })).toSorted((a, b) => b.times - a.times);
  return { names: counts.map(({ name }) => name), times: counts.map(({ times }) => String(times)) };
}

export const lengthOfTheRunIsTold = tells({
  name: "length-of-the-run-is-told",
  decides: "The account says how long the run took from the approval of its plan, and whether it is over.",
  appliesTo: "tool",
  decide: ({ approved, until, ended }: TimeAccount): { readonly seconds: number; readonly ended: "finished" | "abandoned" | "not-yet" } | null =>
    approved === null ? null : { seconds: secondsFrom(approved, until), ended: ended ?? "not-yet" },
});

/** The three lists go together: each reason, how often it was given, and the seconds until those tasks were ready again. */
type Returned = { readonly returned: number; readonly reasons: readonly string[]; readonly times: readonly string[]; readonly seconds: readonly string[]; readonly reworkedSeconds: number };
export const returnsAreTold = tells({
  name: "returns-are-told",
  decides: "The account says how many landings were sent back, for what, and how long it took until each was ready again. That there was none is told only where a task was ready to land.",
  appliesTo: "tool",
  decide: ({ madeReady, returns }: TimeAccount): Returned | null => {
    const { names, times } = tally(returns.map(({ reason }) => reason));
    const reworked = (of: readonly ReturnedLanding[]): number => sum(of.map(({ reworkedSeconds }) => reworkedSeconds ?? 0));
    const seconds = names.map((name) => String(reworked(returns.filter(({ reason }) => reason === name))));
    return madeReady === 0 ? null : { returned: returns.length, reasons: names, times, seconds, reworkedSeconds: reworked(returns) };
  },
});

export const reviewToLastFixIsTold = tells({
  name: "review-to-last-fix-is-told",
  decides: "The account says how long it took from the first review to the last landing of a task that mends what a review found.",
  appliesTo: "tool",
  decide: ({ review }: TimeAccount): { readonly seconds: number; readonly fixes: number } | null => (review === null ? null : { ...review }),
});

export const fullTestRunsAreTold = tells({
  name: "full-test-runs-are-told",
  decides: "The account says how many runs of all the tests passed and failed, and how long they took.",
  appliesTo: "tool",
  decide: ({ fullTestRuns: { passed, failed, seconds } }: TimeAccount): { readonly passed: number; readonly failed: number; readonly seconds: number } | null =>
    passed + failed === 0 ? null : { passed, failed, seconds },
});

export const timeOfTheAgentsIsTold = tells({
  name: "time-of-the-agents-is-told",
  decides: "The account says how many agents worked for the run, and how long all of them did.",
  appliesTo: "tool",
  decide: ({ agents }: TimeAccount): { readonly agents: number; readonly seconds: number } | null =>
    agents.length === 0 ? null : { agents: agents.length, seconds: sum(agents.map(({ seconds }) => seconds)) },
});

export const waitsForRoomAreTold = tells({
  name: "waits-for-room-are-told",
  decides: "The account says how long tasks waited for room on the machine.",
  appliesTo: "tool",
  decide: ({ waitingForRoom }: TimeAccount): { readonly seconds: number } | null => (waitingForRoom === null ? null : { seconds: waitingForRoom }),
});

export const haltsAreTold = tells({
  name: "halts-are-told",
  decides: "The account says how often the principal halted the run, and how long it stood still.",
  appliesTo: "tool",
  decide: ({ halts, halted }: TimeAccount): { readonly halts: number; readonly seconds: number } | null => (halts === 0 ? null : { halts, seconds: halted }),
});

export const workAgainstThePlanIsTold = tells({
  name: "work-against-the-plan-is-told",
  decides: "The account holds the time the landed tasks were worked on against the minutes the plan gave them.",
  appliesTo: "tool",
  decide: ({ tasks: { landed, workedSeconds, plannedMinutes } }: TimeAccount): { readonly landed: number; readonly workedSeconds: number; readonly plannedMinutes: number } | null =>
    landed === 0 ? null : { landed, workedSeconds, plannedMinutes },
});

export const questionsAnsweredAreTold = tells({
  name: "questions-answered-are-told",
  decides: "The account says how many questions the principal answered since the plan was approved, and how long those stood open.",
  appliesTo: "tool",
  decide: ({ questions }: TimeAccount): { readonly answered: number; readonly seconds: number } | null =>
    questions === null || questions.answered === 0 ? null : { answered: questions.answered, seconds: questions.waitedSeconds },
});

type Ruled = { readonly ruled: number; readonly asRecommended: number; readonly otherwise: number; readonly byTheOrchestrator: number };
export const decisionsAreTold = tells({
  name: "decisions-are-told",
  decides: "The account says how many decisions were ruled since the plan was approved: as recommended, another way, or by the orchestrator itself.",
  appliesTo: "tool",
  decide: ({ decisions: { asRecommended, otherwise, byTheOrchestrator } }: TimeAccount): Ruled | null => {
    const ruled = asRecommended + otherwise + byTheOrchestrator;
    return ruled === 0 ? null : { ruled, asRecommended, otherwise, byTheOrchestrator };
  },
});

export const actionsAskedForAreTold = tells({
  name: "actions-asked-for-are-told",
  decides: "The account says how often bionic told the orchestrator that something waits to be done, and what.",
  appliesTo: "tool",
  decide: ({ actionsTold }: TimeAccount): { readonly told: number; readonly actions: readonly string[]; readonly times: readonly string[] } | null => {
    const { names, times } = tally(actionsTold);
    return actionsTold.length === 0 ? null : { told: actionsTold.length, actions: names, times };
  },
});

export const lateAnswersAreTold = tells({
  name: "late-answers-are-told",
  decides: "The account says how many turns ended while the run was open, and at how many of those ends bionic's checks ran out of time.",
  appliesTo: "tool",
  decide: ({ turnEnds: { all, late } }: TimeAccount): { readonly ended: number; readonly late: number } | null => (all + late === 0 ? null : { ended: all, late }),
});

export const timeRules = [
  accountOfTheTime,
  lengthOfTheRunIsTold, returnsAreTold, reviewToLastFixIsTold, fullTestRunsAreTold, waitsForRoomAreTold, workAgainstThePlanIsTold,
  questionsAnsweredAreTold, decisionsAreTold, actionsAskedForAreTold, lateAnswersAreTold, timeOfTheAgentsIsTold, haltsAreTold,
] as const;
