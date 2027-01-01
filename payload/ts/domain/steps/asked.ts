// The step a commit is held to, and the facts the conditions of a step are read from that need more than one look: which criteria are
// due by now, and the environments a plan says it was tried in.
import type { TaskId } from "../../core/ids.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { listed } from "../../formats/documents/settings.ts";
import type { CriterionState } from "../evidence/types.ts";
import type { Step, Task } from "../plan/types.ts";
import type { TaskState } from "../run/types.ts";
import type { StepCondition } from "./types.ts";

/** A step, and what is asked for it: that the run takes it, or that a commit is made in it. */
export interface AskedStep extends Pick<StepCondition, "step" | "before"> {}

// ---- the step of a commit

/** The task whose worktree a commit is made in. */
export interface CommittingTask extends Pick<Task, "id" | "step" | "kind"> {
  /** What its state is. */
  readonly is: TaskState["is"];
}
/** A commit of a run, by where it is made. */
export interface PlacedCommit {
  /** Where the run stands. */
  readonly step: Step;
  /** The tasks whose worktree it is. None for the main checkout, and for a worktree no task has. */
  readonly tasks: readonly CommittingTask[];
}
export type HeldCommit =
  | { readonly heldTo: Step; readonly by: "run" | "task"; readonly task: TaskId | null }
  /** Its task is of a step the run has not come to, and nobody is at work on it. */
  | { readonly heldTo: null; readonly by: "task"; readonly task: TaskId };

/** From this step on the work is done by tasks, and a commit of one is held to what this step asks. */
export const STEP_OF_THE_WORK = 4;
const isAtWork = (is: TaskState["is"]): boolean => is === "working" || is === "ready" || is === "returned";

/**
 * Work that began late or goes on is not held to what the run has come to since: a task of an earlier step is held to its own step, and
 * one at work to the step of the work. A worktree that several tasks have says nothing of any of them.
 */
export function stepOfCommit({ step, tasks: [task, another] }: PlacedCommit): HeldCommit {
  if (task === undefined || another !== undefined) return { heldTo: step, by: "run", task: null };
  if (task.step < step) return { heldTo: task.step, by: "task", task: task.id };
  const worksAhead = step >= STEP_OF_THE_WORK && task.kind !== "integrate" && task.kind !== "close-out";
  if (isAtWork(task.is) && (task.step === step ? step >= STEP_OF_THE_WORK : worksAhead)) return { heldTo: STEP_OF_THE_WORK, by: "task", task: task.id };
  return task.step > step ? { heldTo: null, by: "task", task: task.id } : { heldTo: step, by: "run", task: task.id };
}

// ---- criteria

/** A criterion that is not shown, and the task that is to show it. */
export interface AwaitedCriterion {
  readonly step: Step;
  readonly state: CriterionState["is"];
  /** Null where the plan names no task of its own for it. */
  readonly task: { readonly step: Step; readonly isDone: boolean } | null;
  /** Whether the release was delivered. */
  readonly isDelivered: boolean;
}
const LAST_STEP = 9;
/** Whether a criterion is to be shown by now. One whose task is still to come is not, and one of the last step only once the release is delivered. */
export function isDue({ step, state, task, isDelivered }: AwaitedCriterion): boolean {
  if (task === null || (state !== "not-shown" && state !== "failed")) return true;
  if (task.step !== step) return task.step < step;
  return step === LAST_STEP ? isDelivered : task.isDone;
}

// ---- environments

/** One place the work is tried in, or one that is known not to have been. */
export interface Environment {
  readonly name: string;
  /** Null where it is to be tried. Otherwise how it will come to be, which is empty where the plan does not say. */
  readonly untried: { readonly until: string } | null;
}
/** The environments a plan's header names: each a name, and in brackets what is to be said of it. `fog` says that it is not tried. */
export function environmentsIn(words: string): readonly Environment[] {
  return listed(words, "·").flatMap((entry) => {
    const [name = "", ...rest] = entry.split("(");
    // What stands without brackets is its name and what is said of it at once.
    const said = rest.length === 0 ? entry : rest.join("(").replace(/\)[ \t]*$/, "");
    const until = said.lastIndexOf("cure:");
    const environment = { name: trimmed(name), untried: said.startsWith("fog") ? { until: until < 0 ? "" : trimmed(said.slice(until + "cure:".length)) } : null };
    return environment.name === "" ? [] : [environment];
  });
}
