// The open questions of a run, each with what it waits on and what it holds, as the record, the plan and the reviews say it now. There is
// no second place that says so: whoever lists, reports or repeats them asks here.
import type { SessionId } from "../core/ids.ts";
import type { TaskStart } from "../domain/admission/types.ts";
import { agentsHeld } from "../domain/agents/entries.ts";
import { type NextForAReview, nextForAReview, passesAreSpent, type QuestionAsRead, type Reading, type RecordedCause, resultNow, reviewLoop, standingCauses, standingRefutations, type WaitingReview } from "../domain/evidence/reviews.ts";
import { questionsOf } from "../domain/plan/readers.ts";
import { USUAL_FULL_TEST_RUNS } from "../domain/plan/scales.ts";
import type { Plan } from "../domain/plan/types.ts";
import { type AskedFor, type AskedQuestion, heldQuestions } from "../domain/report/held.ts";
import type { HeldQuestion } from "../domain/report/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { RunQuestion, RunState } from "../domain/run/types.ts";
import { limitNow, RELEASE } from "../domain/steps/approvals.ts";
import { whatAnOpenQuestionWaitsOn } from "../domain/steps/question-rules.ts";
import { isOver, type QuestionAbout } from "../domain/steps/questions.ts";
import type { QuestionWait } from "../domain/steps/types.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Store } from "../system/store.ts";
import { type BranchFollowed, followedBranchOf, runUnderWay } from "./run-read.ts";
import { otherSessionsOf } from "./sessions.ts";
import { planUnderWay } from "./step-facts.ts";

/** An open run, and what was read of its plan, its reviews and the order of its tasks. */
export interface RunWithQuestions extends Pick<BranchFollowed, "order" | "reviewed"> {
  readonly run: RunState;
  readonly plan: Plan;
  /** The names of the approvals that hold. */
  readonly approved: ReadonlySet<string>;
}

// ---- where a review stands that did not pass

/** What is under way for a question of the reviews. Whether a page of it waits to be recorded is not read, and none is taken to. */
export function waitingReviewOf(reviewed: QuestionAsRead, { run, plan, order }: Omit<RunWithQuestions, "approved" | "reviewed">): WaitingReview {
  const { question } = reviewed;
  const loop = reviewLoop(reviewed, run.diagnoses.flatMap((one) => (one.question === question ? [{ question, at: one.at }] : [])), passesGranted(plan, run));
  const causes = standingCauses(reviewed).filter(({ reading }) => resultNow(reading) !== "pass").map((one) => ({
    ...one, tasks: tasksOf(one.cause, one.reading, run).map((task) => ({ task, landed: stateOfTask(run, task).is === "landed" })),
  }));
  const readings = new Set([...plan.tasks.values()].flatMap((task) => (task.kind === "review" && questionsOf(task).includes(question) ? [task.id] : [])));
  return { question, loop, unrecorded: null, causes, heldBy: decisionBefore(order.filter(({ task }) => readings.has(task))), fullTestRuns: (plan.header.fullTestRuns ?? USUAL_FULL_TEST_RUNS).when !== "never" };
}
const passesGranted = ({ header: { allowances } }: Plan, run: RunState): number => limitNow({ allowance: "review-passes", approved: allowances, raised: run.allowances }) ?? 0;
function decisionBefore(starts: readonly TaskStart[]): WaitingReview["heldBy"] {
  const wait = starts.flatMap(({ waits }) => waits).find((one) => one.for === "decision");
  return wait?.decision ?? null;
}
/** The tasks that mend a cause, those nobody does any more left out. */
function tasksOf(cause: Pick<RecordedCause, "cause" | "resolution">, { file }: Pick<Reading, "file">, run: RunState): readonly NonNullable<RunState["causeLinks"][number]["task"]>[] {
  const ofPage = new Set(run.reviews.flatMap((one) => (one.file === file ? [one.digest] : [])));
  const linked = run.causeLinks.filter((one) => one.cause === cause.cause && ofPage.has(one.review)).map(({ task }) => task);
  return [...new Set([...cause.resolution?.task == null ? [] : [cause.resolution.task], ...linked])].filter((task) => stateOfTask(run, task).is !== "dropped");
}

// ---- what a question waits on

type Kind = RunEntry["entry"]["kind"];
/** The entry that may make a waiver needless. A landed fix and a test run show nothing of the review itself: another reading of it does. */
const ENDS_THE_NEED = {
  "ask-the-principal": null, "record-the-reading": "review-recorded", "decide-the-causes": "cause-resolved", "diagnose": "diagnosis-recorded", "make-fix-tasks": "plan-changed",
  "wait-for-the-tasks": "landed", "wait-for-a-full-test-run": "review-recorded", "wait-for-a-ruling": "decision-ruled", "have-it-read-again": "review-recorded", "have-it-read": "review-recorded",
} as const satisfies Readonly<Record<NextForAReview["next"], Kind | null>>;

/** The question of the reviews that a waiver is asked for, or whose reading refutes the criterion it is asked for. */
function reviewOf(of: string, reviewed: readonly QuestionAsRead[]): QuestionAsRead | undefined {
  const readings = reviewed.flatMap(({ links }) => links.flatMap((link) => (link.is === "reading" ? [link.reading] : [])));
  const refuting = standingRefutations(readings, reviewed[0]?.branch ?? []).findLast(({ criterion }) => criterion === of)?.by.question;
  return reviewed.find(({ question }) => question === of || question === refuting);
}

function causeAsked({ review, cause: number }: { readonly review: RunState["reviews"][number]["digest"]; readonly cause: number }, { run, reviewed }: RunWithQuestions): QuestionAbout {
  const file = run.reviews.findLast(({ digest }) => digest === review)?.file;
  const one = reviewed.flatMap(standingCauses).findLast(({ reading, cause }) => reading.file === file && cause.cause === number);
  const settled = (settledBy: Extract<QuestionAbout, { readonly about: "cause" }>["settledBy"]): QuestionAbout => ({ about: "cause", settledBy, isDeferred: false });
  // A cause that no longer stands was answered by a later reading, and that one's words on it are in its resolution.
  if (one === undefined) return settled(run.resolutions.some((by) => by.review === review && by.cause === number) ? "cause-resolved" : null);
  if (one.waived || one.cause.waived) return settled("waiver-given");
  if (one.state === "deferred") return { about: "cause", settledBy: null, isDeferred: true };
  if (one.state === "fixed" || one.state === "refuted") return settled("cause-resolved");
  // One that is to be fixed and has no task yet is still a question of what becomes of it.
  const tasks = tasksOf(one.cause, one.reading, run);
  return settled(tasks.length === 0 ? null : one.cause.resolution?.task === tasks[0] ? "cause-resolved" : "cause-linked");
}

/** What the question is about, with what is known of it now. The waivers a held merge waits for are judged before it. */
function aboutOf({ about }: RunQuestion, at: RunWithQuestions, waivers: readonly QuestionWait[]): QuestionAbout {
  const { run, plan, reviewed, approved } = at;
  const waiting = (name: string): readonly ReturnType<typeof stateOfTask>["is"][] =>
    [...plan.tasks.values()].filter(({ needs }) => needs.some((need) => need.on === "approval" && need.name === name)).map(({ id }) => stateOfTask(run, id).is);
  switch (about?.is) {
    case "carried-forward": case "delivery": return { about: about.is };
    case "decision": return { about: "decision", ruled: run.decisions.get(about.decision)?.ruled ?? null, isWaitedFor: !approved.has(about.decision) && waiting(about.decision).some((is) => !isOver(is)) };
    case "approval": return { about: "approval", given: run.approvals.findLast(({ of, early }) => of === about.approval && !early) ?? null, tasks: waiting(about.approval) };
    case "limit": return { about: "limit", task: stateOfTask(run, about.task).is };
    case "review-passes": return { about: "review-passes", areInside: reviewed.map((one) => waitingReviewOf(one, at)).every(({ loop }) => loop.waived || !passesAreSpent(loop)) };
    case "cause": return causeAsked(about, at);
    case "waiver": {
      const review = reviewOf(about.of, reviewed);
      // The principal says no to a waiver where they are asked, and then the question is closed.
      return { about: "waiver", isDeclined: false, underWay: review === undefined ? null : ENDS_THE_NEED[nextForAReview(waitingReviewOf(review, at)).next] };
    }
    case "held-merge": return { about: "held-merge", waivers };
    case "task": case "criterion": case undefined: return { about: "anything-else" };
  }
}

// ---- what it asks for

/** Whether a text names a decision, and not one whose number only begins with its own. */
const namesOne = (words: string, decision: string): boolean => new RegExp(`(?:^|[^A-Za-z0-9])${decision}(?![0-9])`).test(words);

function askedFor({ about }: RunQuestion, { questions }: RunState): AskedFor {
  switch (about?.is) {
    case "approval": return { is: "approval", of: about.approval, changes: about.changes };
    case "decision": {
      const isNamedWhere = (is: (one: RunQuestion["about"]) => boolean): boolean => questions.some((one) => is(one.about) && namesOne(one.words, about.decision));
      const ends = [
        ...(isNamedWhere((one) => one?.is === "approval" && one.approval === RELEASE) ? ["release"] as const : []),
        ...(isNamedWhere((one) => one?.is === "held-merge") ? ["merge"] as const : []),
      ];
      return { is: "ruling", of: about.decision, ends };
    }
    case "waiver": case "cause": case "criterion": case "held-merge": return { is: "way-to-the-merge" };
    case "task": return { is: "word-on-a-task", task: about.task };
    case "limit": case "review-passes": case "carried-forward": case "delivery": case undefined: return { is: "anything-else" };
  }
}

/** Every open question of the run, in the order they were asked. */
export function askedQuestions(at: RunWithQuestions): readonly AskedQuestion[] {
  const { questions } = at.run;
  const waitOf = (question: RunQuestion, waivers: readonly QuestionWait[]): QuestionWait => whatAnOpenQuestionWaitsOn.decide({ question, on: aboutOf(question, at, waivers) });
  const waivers = questions.filter(({ about }) => about?.is === "waiver").map((question) => waitOf(question, []));
  return questions.map((question) => ({ wait: waitOf(question, waivers), asksFor: askedFor(question, at.run) }));
}

/**
 * Every open question of an open run with what it waits on and what it holds, as a session asks that may direct another run. A plan with a
 * fault is read as far as it is sound, and one that is gone holds no task back.
 */
export async function questionsNow(run: RunState, asking: SessionId, store: Store): Promise<readonly HeldQuestion[]> {
  if (run.questions.length === 0) return [];
  const under = await runUnderWay(run, asking, store);
  const [{ plan }, others] = await Promise.all([planUnderWay(under), otherSessionsOf(asking, store)]);
  const agents = agentsHeld([under.session, ...others]).map(({ entry }) => entry).filter((entry) => entry.run === run.run);
  const { atStart: { approved }, order, reviewed } = await followedBranchOf(under, plan, agents);
  return heldQuestions(askedQuestions({ run, plan, approved, order, reviewed }), { plan, run, next: order });
}
