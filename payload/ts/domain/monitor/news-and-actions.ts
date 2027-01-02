// What a session has to be told: what is news, which actions wait for the orchestrator and when each is due. One function works it all out
// from what was read, and nothing of an earlier answer is kept: what was told and what was acknowledged stand in the records.
import { chooses, type FactsShape, type Message, refuses, type Said, type Spoken, tells } from "../../core/rule.ts";
import { type Digest, digestOfValue } from "../../core/text/digest.ts";
import type { Id, TaskId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { TaskStart } from "../admission/types.ts";
import { type StartNow, takesAPlace } from "../admission/who-starts.ts";
import { agentName, isOpen } from "../agents/entries.ts";
import type { WaitingReview } from "../evidence/reviews.ts";
import { reviewWaitsOn } from "../evidence/rules.ts";
import { failedTestsAt, headState } from "../evidence/test-runs.ts";
import { stateOfTask } from "../report/work.ts";
import { sessionHasThePluginAsItIs } from "../install/health-rules.ts";
import { type FollowedBranch, fullTestRunIsTold, fullTestRunWaitsForWorkUnderWay } from "../landing/full-test-runs.ts";
import { notOfThePlan } from "../plan/drop-rules.ts";
import type { Plan } from "../plan/types.ts";
import { type ReadingOfRun, runCanBeRead } from "../run/rules.ts";
import type { EntryOf, RunState, TaskState } from "../run/types.ts";
import { entryOfAction, isDue, messageOf, pendingActionHasItsMoment, tellingsOf, type WaitingQuestion, type WeighedAction } from "./turn-and-notice.ts";
import type { News, PendingAction } from "./types.ts";
import {
  type AddedTask, addedTaskIsRegistered, type AgentOnNoList, agentOnNoListIsLookedAt, endedAgentOwesItsWork, endOfItsTime, failedTestRunIsMended, finishedAgentIsStopped, finishedTaskIsLanded, freePlacesAreTold,
  type GoalOfRun, goneAgentIsRecorded, intervalCanBeTaken, type LandingWait, landedTaskIsTold, lateAgentIsAtWork, lateAgentIsLookedAt, lateAnswerIsTold, mergedRunIsClosed, missedGoalIsPut, objectionToALandingIsAnswered,
  readyTaskIsStarted, type RefusedAction, refusedActionIsPut, restingRunGoesOn, returnedTaskIsMended, reviewIsTheOrchestrators, type SeenAgent, type SeenWorktree, startedTaskHasItsAgent, type StatedInterval,
} from "./what-stands.ts";

type AnyMessage = Message<string, FactsShape>;
type Commit = Id<"commit">;

// ---- what was read

/** What git and the plan say of a task that was started. */
export interface SeenTask {
  readonly task: TaskId;
  /** The orchestrator does it itself. */
  readonly isOwn: boolean;
  readonly saidReady: Commit | null;
  readonly worktree: SeenWorktree | null;
  /** What a task of the orchestrator's own leaves is there. */
  readonly isLeft: boolean;
  /** What the rules of landing refuse it for. */
  readonly waits: readonly LandingWait[];
}
type DueRuns = Parameters<typeof fullTestRunWaitsForWorkUnderWay.decide>[0];
/** What only a plan that could be read says. */
export interface PlannedWork {
  readonly plan: Plan;
  /** Every task not yet started, in the order they may start in. */
  readonly order: readonly TaskStart[];
  readonly startNow: readonly StartNow[];
  readonly added: readonly AddedTask[];
  /** How many more agents that write may start. Null where nothing limits them. */
  readonly free: number | null;
  readonly tasks: readonly SeenTask[];
  readonly testRuns: DueRuns & Pick<FollowedBranch, "said"> & {
    /** The tests that a task made since the last full test run mends. A dropped task mends none. */
    readonly mended: readonly string[];
  };
  /** The questions of the reviews whose turn has come. */
  readonly reviews: readonly (Parameters<typeof reviewWaitsOn.decide>[0] & WaitingReview & { /** A review task is at work or may start now. */ readonly isComing: boolean })[];
  readonly goals: readonly GoalOfRun[];
  readonly step: Omit<Parameters<typeof restingRunGoesOn.decide>[0], "step" | "isMoving" | "isHeld" | "hasActions">;
}
/** Everything that is asked about, as it was read at one moment. */
export interface Seen {
  readonly now: Timestamp;
  /** The seconds between two passes of the monitor, as the rule on it gives them. */
  readonly interval: number;
  /** The times between two passes that the project's configuration sets. */
  readonly stated: readonly StatedInterval[];
  readonly reading: ReadingOfRun;
  readonly run: RunState;
  /** When this session took up the run. What landed before is no news to it. */
  readonly takenUpAt: Timestamp;
  readonly told: readonly EntryOf<SessionEntry, "told">[];
  readonly late: readonly EntryOf<SessionEntry, "answer-was-late">[];
  readonly refused: readonly RefusedAction[];
  /** The open questions. */
  readonly questions: readonly WaitingQuestion[];
  /** Every agent of the run, in the order they were started. */
  readonly agents: readonly SeenAgent[];
  readonly onNoList: readonly AgentOnNoList[];
  /** The files of the plugin that changed since the session started, with the last change. Null where that could not be told. */
  readonly changed: { readonly files: readonly string[]; readonly at: Timestamp } | null;
  /** Null while the release is not known to be merged. */
  readonly merged: { readonly commit: Commit; readonly at: Timestamp } | null;
  /** Null where the plan could not be read. */
  readonly work: PlannedWork | null;
}

// ---- what stands, and since when

interface Moment extends Pick<PendingAction<AnyMessage>, "since"> {
  /**
   * The moment that tells this time from an earlier one that had the same facts. It is another only where the thing ended and came about
   * again, so nothing that goes on by itself may move it. Null where the facts alone tell, or where no moment of its own is known.
   */
  readonly came: Timestamp | null;
}
const cameAt = (moment: Timestamp): Moment => ({ since: moment, came: moment });
const toldByItsFacts = (since: Timestamp): Moment => ({ since, came: null });
/** Something a rule found. What it is about tells it from the same message about something else. */
type Standing<Says extends AnyMessage> = Pick<PendingAction<Says>, "message" | "about"> & Moment;
const found = <Name extends string, Facts extends FactsShape>(said: Said<Name, Spoken, Facts> | null, about: string, moment: Moment): readonly Standing<Message<Name, Facts>>[] =>
  (said === null ? [] : [{ message: messageOf(said), about, ...moment }]);

const latest = (first: Timestamp, ...others: readonly Timestamp[]): Timestamp => others.reduce((last, one) => (one > last ? one : last), first);
/** When a task came to where it stands. None for one that was never begun. */
export function changeOf(state: TaskState): readonly Timestamp[] {
  switch (state.is) {
    case "pending": return [];
    case "working": return [state.started.at];
    case "ready": return [state.ready.at];
    case "returned": return [state.returned.at];
    case "landed": return [state.landed.at];
    case "dropped": return [state.dropped.at];
  }
}
/**
 * The last change of the run that can have given the orchestrator something to do. What was told, acknowledged or sent is no such change,
 * or nothing would ever stand for longer than since it was told last.
 */
export const movedAt = (run: RunState, agents: readonly SeenAgent[]): Timestamp => latest(
  run.begunAt,
  ...[run.planChanges, run.evidence, run.reviews, run.resolutions, run.diagnoses, run.approvals].flatMap((entries) => entries.map(({ at }) => at)),
  ...[...run.decisions.values()].flatMap(({ at, ruled }) => [at, ...(ruled === null ? [] : [ruled.at])]),
  ...[...run.tasks.values()].flatMap(changeOf),
  ...agents.flatMap(({ entry: { at, state } }) => [at, ...("at" in state ? [state.at] : [])]),
);

const ofAgents = ({ agents, onNoList, refused, now }: Seen) => [
  ...refused.flatMap((one) => { const said = refusedActionIsPut.consult(one); return found(said, said?.facts.key ?? "", cameAt(one.at)); }),
  ...onNoList.flatMap((one) => found(agentOnNoListIsLookedAt.consult(one), one.agent, toldByItsFacts(one.since))),
  ...agents.flatMap((agent) => {
    const name = agentName(agent.entry);
    const { entry: { state }, lastSign } = agent;
    const late = endOfItsTime(agent)?.at ?? now;
    return [
      ...found(endedAgentOwesItsWork.consult(agent), name, cameAt("at" in state ? state.at : lastSign)), ...found(goneAgentIsRecorded.consult(agent), name, cameAt(lastSign)),
      ...found(lateAgentIsLookedAt.consult({ agent, now }), name, { since: latest(late, lastSign), came: late }), ...found(lateAgentIsAtWork.consult({ agent, now }), name, cameAt(late)),
      ...found(finishedAgentIsStopped.consult(agent), name, cameAt(lastSign)),
    ];
  }),
];

/** A task that waits for nothing but a place. */
const waitsForAPlace = ({ order, startNow }: PlannedWork): boolean => order.some(({ task, waits }) => waits.length === 0 && !startNow.some((one) => one.task === task));

function ofPlannedWork({ run, agents }: Seen, { plan, order, startNow, added, free, tasks, testRuns, reviews, goals }: PlannedWork) {
  const moved = movedAt(run, agents);
  const state = headState(testRuns.said);
  const failed = state.is === "failed" ? failedTestsAt(state.run.commit, run) : [];
  const writing = order.filter(({ task }) => { const one = plan.tasks.get(task); return one !== undefined && takesAPlace(one); });
  const places = freePlacesAreTold.consult({ free, startNow, writing });
  const waits = fullTestRunWaitsForWorkUnderWay.consult(testRuns);
  const toRun = waits === null ? fullTestRunIsTold.consult(testRuns) : null;
  // What a dropped task was to mend is open again.
  const dropped = [...run.tasks.values()].flatMap((one) => (one.is === "dropped" ? changeOf(one) : []));
  return [
    ...goals.flatMap((goal) => found(missedGoalIsPut.consult(goal), goal.goal.theme, cameAt(goal.result?.at ?? moved))),
    ...found(failedTestRunIsMended.consult({ state, failed, mended: testRuns.mended }), state.is === "failed" ? state.run.commit : "", state.is === "failed" ? { since: state.run.at, came: latest(state.run.at, ...dropped) } : cameAt(moved)),
    ...tasks.flatMap((seen) => {
      const { task } = seen;
      const now = run.tasks.get(task) ?? { is: "pending" };
      const own = agents.filter(({ entry }) => entry.task === task);
      const since = latest(run.begunAt, ...changeOf(now));
      const sinceItsAgents = latest(since, ...own.map(({ lastSign }) => lastSign));
      return [
        ...found(returnedTaskIsMended.consult({ ...seen, state: now, agents }), task, cameAt(since)),
        ...found(finishedTaskIsLanded.consult({ ...seen, state: now, agents }), task, { since: sinceItsAgents, came: since }),
        ...found(startedTaskHasItsAgent.consult({ ...seen, state: now, agents }), task, cameAt(sinceItsAgents)),
      ];
    }),
    ...found(waits, waits?.facts.commit ?? "", toldByItsFacts(moved)), ...found(toRun, toRun?.facts.commit ?? "", toldByItsFacts(moved)),
    ...added.flatMap((one) => found(addedTaskIsRegistered.consult(one), one.task, toldByItsFacts(moved))),
    // A review task may start once more each time it is owed again, and was begun in between.
    ...startNow.flatMap((start) => found(readyTaskIsStarted.consult({ start, agents }), start.task, { since: moved, came: latest(run.begunAt, ...changeOf(stateOfTask(run, start.task))) })),
    ...reviews.flatMap((review) => {
      const said = reviewWaitsOn.consult(review);
      return said !== null && reviewIsTheOrchestrators.decide({ next: said.facts.next, isComing: review.isComing }) ? found(said, review.question, { since: moved, came: latest(review.loop.newest?.at ?? run.begunAt, ...dropped) }) : [];
    }),
    // The same places and the same tasks are the same news, whatever else has moved.
    ...found(places, places === null ? "" : `${places.facts.free}: ${places.facts.waiting.join(" ")}`, toldByItsFacts(run.begunAt)),
  ];
}

/** What a run that nobody is at goes on with. It is asked last, and told what the pass found: a run that has anything else to do does not rest. */
function ofARestingRun({ run, agents, questions, work }: Seen, hasActions: boolean) {
  if (work === null || run.closed !== null) return [];
  const { due, timed } = work.testRuns;
  const isMoving = agents.some(({ entry }) => isOpen(entry)) || [...run.tasks.values()].some(({ is }) => is === "ready")
    || (due.due === false && due.why === "under-way") || timed.is === "under-way";
  const rests = restingRunGoesOn.consult({ ...work.step, step: run.step, isMoving, isHeld: run.halt !== null || questions.length > 0, hasActions });
  return found(rests, String(run.step), cameAt(movedAt(run, agents)));
}

/** Everything else a pass finds, whether or not it was told or acknowledged, in the order it is told. */
function whatIsFound(seen: Seen) {
  const { run, takenUpAt, late, agents, reading, stated, changed, merged, work } = seen;
  if (run.closed !== null) return [];
  const events = [...new Set(late.map(({ event }) => event))];
  const atWork = agents.filter(({ entry }) => isOpen(entry)).map(({ entry }) => agentName(entry));
  return [
    ...found(runCanBeRead.consult(reading), run.run, cameAt(movedAt(run, agents))),
    ...events.flatMap((event) => { const its = late.filter((one) => one.event === event); return found(lateAnswerIsTold.consult(its), event, toldByItsFacts(its.at(-1)?.at ?? run.begunAt)); }),
    ...ofAgents(seen), ...(work === null ? [] : ofPlannedWork(seen, work)),
    ...[...run.tasks].flatMap(([task, state]) => found(landedTaskIsTold.consult({ task, state, takenUpAt }), task, cameAt(latest(run.begunAt, ...changeOf(state))))),
    ...run.landingObjections.flatMap((objection) => {
      const to = objection.givenTo === null ? null : stateOfTask(run, objection.givenTo.task);
      const opinion = run.opinions.find(({ asked }) => asked.opinion === objection.opinion);
      return found(objectionToALandingIsAnswered.consult({ objection, opinion, to }), objection.task, cameAt(latest(objection.at, ...(to === null ? [] : changeOf(to)))));
    }),
    // Starting Claude Code again ends every agent, so it is told of only while none works.
    ...(changed === null || atWork.length > 0 ? [] : found(sessionHasThePluginAsItIs.consult({ changedSinceStart: changed.files }), changed.files.join(" "), cameAt(changed.at))),
    ...found(mergedRunIsClosed.consult({ ...run, merged: merged?.commit ?? null, atWork }), run.run, cameAt(merged?.at ?? run.begunAt)),
    ...stated.flatMap((one) => found(intervalCanBeTaken.consult(one), one.setting, cameAt(one.at))),
  ];
}

// ---- what is news, and what is to be done

/** Everything a session can be told of by a pass. */
export type FoundMessage = ReturnType<typeof whatIsFound | typeof ofARestingRun>[number]["message"];

const whatIsNews = chooses({
  name: "what-is-news",
  decides: "A landed task, a late agent that works, free places with nothing to start, changed files of the plugin, a test run that waits for agents at work and a finished agent are news: each is told once, with what there is to do, and no turn is started for it. A finished agent is an action while a task waits for its place, and so is a test run that waits for work an ended agent left.",
  appliesTo: "monitor",
  decide: ({ message: { message, facts }, isPlaceWaitedFor }: { readonly message: AnyMessage; readonly isPlaceWaitedFor: boolean }): boolean => {
    switch (message) {
      case landedTaskIsTold.name: case lateAgentIsAtWork.name: case freePlacesAreTold.name: case sessionHasThePluginAsItIs.name: return true;
      case finishedAgentIsStopped.name: return !isPlaceWaitedFor;
      case fullTestRunWaitsForWorkUnderWay.name: return Array.isArray(facts["ended"]) && facts["ended"].length === 0;
      default: return false;
    }
  },
});

/**
 * What an acknowledgement of it holds to: the facts it was found by, as they are now, and the moment it came about. Only the time that was
 * seen is acknowledged, and not every later one like it.
 */
export const factsOf = ({ message: { facts }, came }: Pick<Standing<AnyMessage>, "message" | "came">): Digest => digestOfValue({ facts, came });
const isAcknowledged = (one: Standing<AnyMessage>, { pendingActionsAcknowledged }: Pick<RunState, "pendingActionsAcknowledged">): boolean =>
  pendingActionsAcknowledged.some(({ action, about, facts }) => action === one.message.message && about === one.about && facts === factsOf(one));

export interface NewsAndActions {
  /** In the order it is told. What was told since it came about is left out. */
  readonly news: readonly News<FoundMessage>[];
  readonly actions: readonly WeighedAction<FoundMessage>[];
  /** All that can be acknowledged: the actions and what is news, told or not. */
  readonly standing: readonly Standing<FoundMessage>[];
}
/**
 * What is acknowledged stays down until one of its facts changes, or it comes about again. It is taken out before anything is worked out from what stands, or a
 * run would wait for ever for what nobody is going to do.
 */
export function newsAndActions(seen: Seen): NewsAndActions {
  const { run, told, questions, interval, work } = seen;
  const isPlaceWaitedFor = work !== null && waitsForAPlace(work);
  const isNews = ({ message }: Standing<FoundMessage>): boolean => whatIsNews.decide({ message, isPlaceWaitedFor });
  const stillStands = (one: Standing<FoundMessage>): boolean => !isAcknowledged(one, run);
  const before = whatIsFound(seen).filter(stillStands);
  // A setting that is not taken keeps no run from its next step.
  const hasActions = before.some((one) => !isNews(one) && one.message.message !== intervalCanBeTaken.name);
  const standing = [...before, ...ofARestingRun(seen, hasActions).filter(stillStands)];
  return {
    standing,
    news: standing.filter((one) => isNews(one) && !told.some(({ what, about, at }) => what === one.message.message && about === one.about && at >= one.since))
      .map(({ message, about, since }) => ({ message, about, at: since })),
    actions: standing.filter((one) => !isNews(one)).map(({ came: _, ...action }) => ({
      ...action, due: pendingActionHasItsMoment.decide({ action, told: run.pendingActionsTold, interval }), isHeld: questions.some(({ holds }) => holds.includes(action.about)),
    })),
  };
}

// ---- what rests on a pending action

interface Acknowledged {
  readonly action: string;
  readonly about: string;
  /** All that stands now, as a pass gives it. */
  readonly standing: readonly Pick<Standing<AnyMessage>, "message" | "about">[];
}
type StandsNot = { readonly action: string; readonly about: string; readonly others: readonly string[] };
export const actionStandsToBeAcknowledged = refuses({
  name: "action-stands-to-be-acknowledged",
  decides: "What is acknowledged stands at that moment, under that name and about that subject, and is not acknowledged as it stands.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ action, about, standing }: Acknowledged): StandsNot | null => {
    const same = standing.filter(({ message }) => message.message === action);
    return same.some((one) => one.about === about) ? null : { action, about, others: same.map((one) => one.about) };
  },
});

interface GivenToATask {
  readonly action: string;
  /** The task whose change landed. */
  readonly about: string;
  readonly task: TaskId;
  /** Null where it could not be read. */
  readonly plan: Pick<Plan, "tasks"> | null;
  /** How that task stands. */
  readonly to: TaskState;
  readonly objections: RunState["landingObjections"];
}
type CannotAnswer = { readonly action: string; readonly about: string; readonly task: string; readonly why: "no-objection" | "itself" | "plan-not-read" | "not-in-the-plan" | "dropped" | "landed-before" };
export const objectionGoesToATaskThatCanAnswerIt = refuses({
  name: "objection-goes-to-a-task-that-can-answer-it",
  decides: "An objection to a change that landed is given to another task of the plan, whose work is still to come or landed after that change. No other action is given to a task.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ action, about, task, plan, to, objections }: GivenToATask): CannotAnswer | null => {
    const cannot = (why: CannotAnswer["why"]): CannotAnswer => ({ action, about, task, why });
    const objection = objections.find((one) => one.task === about);
    if (action !== objectionToALandingIsAnswered.name || objection === undefined) return cannot("no-objection");
    if (task === about) return cannot("itself");
    if (plan === null) return cannot("plan-not-read");
    if (notOfThePlan(task, plan) !== null) return cannot("not-in-the-plan");
    if (to.is === "dropped") return cannot("dropped");
    // Two entries of one second do not tell which came first.
    return to.is === "landed" && to.landed.at <= objection.at ? cannot("landed-before") : null;
  },
});

interface TurnEnd {
  readonly now: Timestamp;
  readonly actions: readonly WeighedAction<AnyMessage>[];
  /** Whether this turn was held once already. */
  readonly heldBefore: boolean;
}
/**
 * A turn is held once, and the hold tells of each action, which puts its next moment off. So no turn is held for ever, and none again for
 * what it was just told. An open entry of a finished agent holds no turn: whether it is closed is the orchestrator's to choose.
 */
export const turnEndsWithNothingDue = refuses({
  name: "turn-ends-with-nothing-due",
  decides: "The orchestrator's turn does not end while an action is due. It is held once for all of them and no more, and never for an agent that could be stopped or for what an open question holds.",
  appliesTo: "turn-end", override: "never", measuredAfresh: [],
  decide: ({ now, actions, heldBefore }: TurnEnd): { readonly actions: readonly string[] } | null => {
    const due = actions.filter((action) => isDue(action, now) && action.message.message !== finishedAgentIsStopped.name);
    return heldBefore || due.length === 0 ? null : { actions: due.map(entryOfAction) };
  },
});

export const actionIsToldAtAPrompt = chooses({
  name: "action-is-told-at-a-prompt",
  decides: "A prompt that starts a turn brings the orchestrator each action no turn was told of, and one that a turn was told of once its next moment has come. One that an open question holds is brought once, for the question itself is put again.",
  appliesTo: "prompt",
  decide: ({ now, action, told }: { readonly now: Timestamp; readonly action: WeighedAction<AnyMessage>; readonly told: RunState["pendingActionsTold"] }): boolean =>
    tellingsOf(action, told).length === 0 || isDue(action, now),
});

/** How many things a prompt brings of each sort, and how many more stand that the harness would cut off. */
type Brought = { readonly actions: number; readonly news: number; readonly left: number };
/** The turn the prompt starts was asked for by somebody else, or by bionic itself, so the orchestrator has to know whose words these are. */
export const promptIsToldWhatStands = tells({
  name: "prompt-is-told-what-stands",
  decides: "What a prompt brings of the run is told as bionic's own word and not the principal's, who does not see it, and it says how much of it is to be done and how much more there is.",
  appliesTo: "prompt",
  decide: ({ actions, news, left }: Brought): Brought | null => (actions + news + left === 0 ? null : { actions, news, left }),
});

export const newsAndActionsRules = [whatIsNews, actionStandsToBeAcknowledged, objectionGoesToATaskThatCanAnswerIt, turnEndsWithNothingDue, actionIsToldAtAPrompt, promptIsToldWhatStands] as const;
