// The rules on the start of a task: the order of starts, which of them are now, who does a task, and what keeps one start from being
// made. Each refusal is a rule of its own, so that what is missing is said by name.
import type { TaskId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { PLAN } from "../plan/steps.ts";
import type { ReviewQuestion, Rigor, Task } from "../plan/types.ts";
import type { Halt } from "../run/types.ts";
import { type FullTestRunNow, questionsOf, type RunAtAStart, startOrderOf } from "./start-order.ts";
import type { TaskStart } from "./types.ts";
import { allowedWriters, type Batch, placesInBatch, rolesOf, tasksToStartNow, type WritersAllowed } from "./who-starts.ts";

// ---- what is chosen

export const orderOfTaskStarts = chooses({
  name: "order-of-task-starts",
  decides: "Of the tasks that wait for nothing, the one that begins the longest line of work starts first, and of two with as long a line the one with the lower number.",
  appliesTo: "tool",
  decide: (run: RunAtAStart) => startOrderOf(run),
});
export const tasksThatStartNow = chooses({
  name: "tasks-that-start-now",
  decides: "Every task that waits for nothing starts now, but of those that write no more than have a place.",
  appliesTo: "tool",
  decide: (asked: Parameters<typeof tasksToStartNow>[0]) => tasksToStartNow(asked),
});
export const writersAllowed = chooses({
  name: "writers-allowed",
  decides: "As many agents that write work at once as the principal set, and where they set no number, as the plan's scale sets.",
  appliesTo: "tool",
  decide: (asked: Parameters<typeof allowedWriters>[0]) => allowedWriters(asked),
});
/** A task as its plan has it, and the rigor its reviews are dealt by. */
export interface TaskOfPlan {
  readonly task: Task;
  readonly rigor: Rigor | null;
}
export const roleOfATask = chooses({
  name: "role-of-a-task",
  decides: "A task is done by the role its kind, its complexity or its questions give it. Where they give none, or more than one, no role is guessed.",
  appliesTo: "tool",
  decide: ({ task, rigor }: TaskOfPlan) => {
    const [role = null, ...others] = rolesOf(task, rigor);
    return others.length > 0 ? null : role;
  },
});

// ---- what one start waits for

/** What no task, approval or file is the name of. */
type Also = "approved-plan" | "code" | "merge" | "full-test-run" | "reviews" | "earlier-steps";
type Unmet = {
  readonly task: string;
  /** The tasks that are to be over first. */
  readonly tasks: readonly string[];
  readonly outside: readonly string[];
  readonly decisions: readonly string[];
  /** Each with the task that may write it. */
  readonly files: readonly string[];
  readonly also: readonly Also[];
};
export const noStartBeforeItsWaitsAreMet = refuses({
  name: "no-start-before-its-waits-are-met",
  decides: "A task is started only once all that it waits for is there: the tasks before it, the code, the reviews, the full test run, what is outside the run, a ruling, and a file no other task may write meanwhile.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  // An approval the plan names by name, a halt and a full test run each have a rule that speaks for every start, of this task or of none.
  decide: ({ task, waits }: TaskStart): Unmet | null => {
    const tasks = new Set<TaskId>();
    const also = new Set<Also>();
    const [outside, decisions, files]: [string[], string[], string[]] = [[], [], []];
    for (const wait of waits) {
      if (wait.for === "file") files.push(`${wait.path} (${wait.task})`);
      if (wait.for === "decision") decisions.push(wait.decision);
      if (wait.for !== "dependency") continue;
      const { dependency: on } = wait;
      for (const one of wait.tasks) tasks.add(one);
      if (on.on === "outside") outside.push(on.name);
      if (on.on === "approval" && on.name === PLAN) also.add("approved-plan");
      if (on.on !== "outside" && on.on !== "approval" && on.on !== "task" && wait.tasks.length === 0) also.add(on.on);
    }
    const found = tasks.size + also.size + outside.length + decisions.length + files.length;
    return found === 0 ? null : { task, tasks: [...tasks], outside, decisions, files, also: [...also] };
  },
});

type Halted = { readonly words: string; readonly at: string };
export const noStartUnderAHalt = refuses({
  name: "no-start-under-a-halt",
  decides: "While a halt of the principal's stands, no agent is started.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ halt }: { readonly halt: Halt | null }): Halted | null => (halt === null ? null : { words: halt.words, at: halt.at }),
});

type DuringARun = { readonly is: Exclude<FullTestRunNow, "none">; readonly atWork: readonly string[] };
export const noStartDuringAFullTestRun = refuses({
  name: "no-start-during-a-full-test-run",
  decides: "While the project's full tests are due or running no agent is started, whatever it does, for that run shares the machine with nobody.",
  appliesTo: "agent-start", override: "allowed", measuredAfresh: ["atWork"],
  /** `atWork` are the agents that write, by their names: a run that is due starts once they are done. */
  decide: ({ fullTestRun, atWork }: { readonly fullTestRun: FullTestRunNow; readonly atWork: readonly string[] }): DuringARun | null => (fullTestRun === "none" ? null : { is: fullTestRun, atWork }),
});

type PastTheBatch = { readonly task: string; readonly count: number; readonly unproven: number; readonly open: readonly string[] };
export const noStartPastTheBatch = refuses({
  name: "no-start-past-the-batch",
  decides: "A task that writes is started only where its landing still fits among those the plan lets stand before the full tests are run.",
  appliesTo: "agent-start", override: "allowed", measuredAfresh: ["unproven", "open"],
  decide: ({ task, writes, batch }: { readonly task: TaskId; readonly writes: boolean; readonly batch: Batch | null }): PastTheBatch | null =>
    (!writes || batch === null || batch.open.includes(task) || placesInBatch(batch) > 0 ? null : { task, count: batch.count, unproven: batch.unproven, open: batch.open }),
});

type TooMany = WritersAllowed & { readonly atWork: readonly string[] };
export const noMoreWritersThanAllowed = refuses({
  name: "no-more-writers-than-allowed",
  decides: "No more agents that write work at once than the principal or the plan's scale allows. One that only reads is not counted.",
  appliesTo: "agent-start", override: "allowed", measuredAfresh: ["atWork"],
  /** `atWork` are the other agents that write, by their names. */
  decide: ({ writes, allowed, atWork }: { readonly writes: boolean; readonly allowed: WritersAllowed | null; readonly atWork: readonly string[] }): TooMany | null =>
    (!writes || allowed === null || atWork.length < allowed.atMost ? null : { atMost: allowed.atMost, by: allowed.by, atWork }),
});

/** A review that was written and that nobody recorded. */
export interface UnrecordedReview {
  readonly question: ReviewQuestion;
  readonly file: string;
}
type Unrecorded = { readonly task: string; readonly questions: readonly string[]; readonly files: readonly string[] };
export const noSecondReaderOfAnUnrecordedReview = refuses({
  name: "no-second-reader-of-an-unrecorded-review",
  decides: "No agent is started to read for a question whose last review is written and not recorded: what the question waits for is that record.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, unrecorded }: { readonly task: Task; readonly unrecorded: readonly UnrecordedReview[] }): Unrecorded | null => {
    const own = task.kind === "review" ? unrecorded.filter(({ question }) => questionsOf(task).includes(question)) : [];
    return own.length === 0 ? null : { task: task.id, questions: own.map(({ question }) => question), files: own.map(({ file }) => file) };
  },
});

type NoRole = { readonly task: string; readonly kind: string; readonly roles: readonly string[] };
export const taskTellsItsRole = refuses({
  name: "task-tells-its-role",
  decides: "An agent is started in the role its task gives, or in the one the call names. Where the task gives none and the call names none, nothing is started.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ named, ...of }: TaskOfPlan & { readonly named: string | null }): NoRole | null =>
    (named !== null || roleOfATask.decide(of) !== null ? null : { task: of.task.id, kind: of.task.kind, roles: rolesOf(of.task, of.rigor) }),
});

/** Whether the branch the release goes to shows the merge. */
type Merge = "seen" | "not-seen" | "not-known" | "no-branch";
type BeforeTheMerge = { readonly task: string; readonly merge: Exclude<Merge, "seen"> };
export const noCorrectionBeforeTheMerge = refuses({
  name: "no-correction-before-the-merge",
  decides: "A correction is started only once the merge of the release was seen on the branch it went to, for its worktree begins at that merge.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, merge }: { readonly task: Task; readonly merge: Merge }): BeforeTheMerge | null => (task.kind !== "correction" || merge === "seen" ? null : { task: task.id, merge }),
});

export const startRules = [
  orderOfTaskStarts, tasksThatStartNow, writersAllowed, roleOfATask, noStartBeforeItsWaitsAreMet, noStartUnderAHalt, noStartDuringAFullTestRun, noStartPastTheBatch, noMoreWritersThanAllowed,
  noSecondReaderOfAnUnrecordedReview, taskTellsItsRole, noCorrectionBeforeTheMerge,
] as const;
