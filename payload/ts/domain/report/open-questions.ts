// What the open questions of a run are about: what the record, the plan and the reviews then say of each, and what it asks for.
import type { TaskId } from "../../core/ids.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { TaskStart } from "../admission/types.ts";
import { DECIDED, type NextForAReview, nextForAReview, passesAreSpent, type QuestionAsRead, type Reading, readingsIn, type RecordedCause, resultNow, reviewLoop, saidOfACause, standingCauses, standingRefutations, type WaitingReview } from "../evidence/reviews.ts";
import { questionsOf } from "../plan/readers.ts";
import { USUAL_FULL_TEST_RUNS } from "../plan/scales.ts";
import type { Plan } from "../plan/types.ts";
import { approvalsNamedBy } from "../plan/waits.ts";
import type { GivenApproval, RunQuestion, RunState } from "../run/types.ts";
import { latestApproval, limitNow, RELEASE } from "../steps/approvals.ts";
import { whatAnOpenQuestionWaitsOn } from "../steps/question-rules.ts";
import { isOver, type QuestionAbout } from "../steps/questions.ts";
import type { QuestionWait } from "../steps/types.ts";
import type { AskedFor, AskedQuestion } from "./held.ts";
import { stateOfTask } from "./work.ts";

/** An open run, and what was read of its plan, its reviews and the order of its tasks. */
export interface RunWithQuestions {
  readonly run: RunState;
  readonly plan: Plan;
  /** The tasks that did not start, and what each waits for. */
  readonly order: readonly TaskStart[];
  /** Each question the plan has reviewed, with all that bears on it. */
  readonly reviewed: readonly QuestionAsRead[];
  /** The names of the approvals that hold. */
  readonly approved: ReadonlySet<string>;
}

// ---- where a review stands that did not pass

/** What is under way for a question of the reviews. Whether a page of it waits to be recorded is not read, and none is taken to. */
export function waitingReviewOf(reviewed: QuestionAsRead, { run, plan, order }: Omit<RunWithQuestions, "approved" | "reviewed">): WaitingReview {
  const { question } = reviewed;
  const loop = reviewLoop(reviewed, run.diagnoses.flatMap((one) => (one.question === question ? [{ question, at: one.at }] : [])), passesGranted(plan, run));
  const causes = standingCauses(reviewed).filter(({ reading }) => resultNow(reading) !== "pass").map((one) => ({
    ...one, tasks: tasksOf(one.cause, one.reading.file, run).map((task) => ({ task, landed: stateOfTask(run, task).is === "landed" })),
  }));
  const readings = new Set([...plan.tasks.values()].flatMap((task) => (task.kind === "review" && questionsOf(task).includes(question) ? [task.id] : [])));
  return { question, loop, unrecorded: null, causes, heldBy: decisionBefore(order.filter(({ task }) => readings.has(task))), fullTestRuns: (plan.header.fullTestRuns ?? USUAL_FULL_TEST_RUNS).when !== "never" };
}
const passesGranted = ({ header: { allowances } }: Plan, run: RunState): number => limitNow({ allowance: "review-passes", approved: allowances, raised: run.allowances }) ?? 0;
function decisionBefore(starts: readonly TaskStart[]): WaitingReview["heldBy"] {
  const wait = starts.flatMap(({ waits }) => waits).find((one) => one.for === "decision");
  return wait?.decision ?? null;
}
/** A page as it was at each of its readings: what is recorded of a cause names one of them. */
const digestsOf = (page: Reading["file"], { reviews }: RunState): ReadonlySet<Reading["digest"]> => new Set(reviews.flatMap((one) => (one.file === page ? [one.digest] : [])));
/** The tasks that mend a cause of a page, those nobody does any more left out. */
export function tasksOf(cause: Pick<RecordedCause, "cause" | "resolution">, page: Reading["file"], run: RunState): readonly TaskId[] {
  const linked = saidOfACause(run.causeLinks, cause.cause, digestsOf(page, run)).map(({ task }) => task);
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
  const refuting = standingRefutations(reviewed.flatMap(({ links }) => readingsIn(links)), reviewed[0]?.branch ?? []).findLast(({ criterion }) => criterion === of)?.by.question;
  return reviewed.find(({ question }) => question === of || question === refuting);
}


function causeAsked({ review, cause: number }: { readonly review: RunState["reviews"][number]["digest"]; readonly cause: number }, { run, reviewed }: RunWithQuestions): QuestionAbout {
  const settled = (settledBy: Extract<QuestionAbout, { readonly about: "cause" }>["settledBy"]): QuestionAbout => ({ about: "cause", settledBy, isDeferred: false });
  const file = run.reviews.findLast(({ digest }) => digest === review)?.file;
  if (file === undefined) return settled(null);
  const one = reviewed.flatMap(standingCauses).findLast(({ reading, cause }) => reading.file === file && cause.cause === number);
  if (one?.waived === true || one?.cause.waived === true) return settled("waiver-given");
  // A later reading says no more of a cause that no longer stands, and its question is still about it: what was decided of it last is then asked.
  const last = saidOfACause(run.resolutions, number, digestsOf(file, run)).at(-1) ?? null;
  const resolution = one === undefined ? last : one.cause.resolution;
  const state = one?.state ?? (last === null ? "undecided" : DECIDED[last.resolution]);
  if (state === "deferred") return { about: "cause", settledBy: null, isDeferred: true };
  // One that is to be fixed and has no task yet is still a question of what becomes of it.
  const [task] = tasksOf({ cause: number, resolution }, file, run);
  if (task !== undefined) return settled(resolution?.task === task ? "cause-resolved" : "cause-linked");
  return settled(state === "fixed" || state === "refuted" ? "cause-resolved" : null);
}

/** The approval a question may be settled by: itself as it was given last, or an early one that counts for it now. */
const givenFor = (of: string, { run, approved }: RunWithQuestions): GivenApproval | null =>
  latestApproval(run.approvals, of) ?? (approved.has(of) ? run.approvals.findLast((one) => one.of === of) ?? null : null);

/** What the question is about, with what is known of it now. The waivers a held merge waits for are judged before it. */
function aboutOf({ about }: RunQuestion, at: RunWithQuestions, waivers: readonly QuestionWait[]): QuestionAbout {
  const { run, plan, reviewed, approved } = at;
  const waiting = (name: string): readonly ReturnType<typeof stateOfTask>["is"][] =>
    [...plan.tasks.values()].filter((task) => approvalsNamedBy(task).includes(name)).map(({ id }) => stateOfTask(run, id).is);
  switch (about?.is) {
    case "carried-forward": case "delivery": return { about: about.is };
    case "decision": return { about: "decision", ruled: run.decisions.get(about.decision)?.ruled ?? null, isWaitedFor: !approved.has(about.decision) && waiting(about.decision).some((is) => !isOver(is)) };
    case "approval": return { about: "approval", given: givenFor(about.approval, at), tasks: waiting(about.approval) };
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
