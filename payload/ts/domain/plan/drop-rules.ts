// The rules on a task that a call names: what is asked of it before it is started, and on dropping one, which records its work as no longer
// needed and leaves the plan as it is.
import { refuses } from "../../core/rule.ts";
import { STEP_OF_THE_WORK } from "./steps.ts";
import type { PlanFault, Step } from "./types.ts";

interface NamedTask {
  /** As the call names it. */
  readonly task: string;
}

/** The tasks a text of the plan has, by their ids: a row that is not understood has the one that is written. */
interface TasksOfAPlan {
  readonly tasks: { readonly keys: () => Iterable<string> };
}

type NotOfThePlan = { readonly task: string; readonly tasks: readonly string[] };
/** What is told of a task that a plan does not have: its name, and those the plan has. Null where it is one of them. */
export function notOfThePlan(task: string, { tasks: all }: TasksOfAPlan): NotOfThePlan | null {
  const tasks: readonly string[] = [...all.keys()];
  return tasks.includes(task) ? null : { task, tasks };
}
export const namedTaskIsOfThePlan = refuses({
  name: "named-task-is-of-the-plan",
  decides: "A task that a call names is one of the plan's.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, plan }: NamedTask & { readonly plan: TasksOfAPlan }): NotOfThePlan | null => notOfThePlan(task, plan),
});

type NotRead = { readonly task: string; readonly columns: readonly string[]; readonly why: readonly string[]; readonly found: readonly string[] };
export const namedTaskCanBeRead = refuses({
  name: "named-task-can-be-read",
  decides: "A task whose row in the plan is not understood is neither shown nor started, for what it is would be a guess.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  /** A column is empty where the whole row is meant. */
  decide: ({ task, faults }: NamedTask & { readonly faults: readonly PlanFault[] }): NotRead | null => {
    const own = faults.flatMap(({ in: at, why, found }) => (at.part === "task" && at.task === task ? [{ column: at.column ?? "", why, found: found ?? "" }] : []));
    return own.length === 0 ? null : { task, columns: own.map(({ column }) => column), why: own.map(({ why }) => why), found: own.map(({ found }) => found) };
  },
});

export const noStartOutsideTheApprovedPlan = refuses({
  name: "no-start-outside-the-approved-plan",
  decides: "A task is started only where the plan the principal approved has it, or where it was registered after that.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  /** `approved` are the texts of the plan that count: the one the principal approved last, and each that a task was registered with since. */
  decide: ({ task, approved }: NamedTask & { readonly approved: readonly TasksOfAPlan[] }): { readonly task: string; readonly isApproved: boolean } | null =>
    (approved.some((text) => notOfThePlan(task, text) === null) ? null : { task, isApproved: approved.length > 0 }),
});

interface MaybeLanded extends NamedTask {
  readonly hasLanded: boolean;
}
const landed = ({ task, hasLanded }: MaybeLanded): { readonly task: string } | null => (hasLanded ? { task } : null);
export const noStartOfLandedTask = refuses({
  name: "no-start-of-landed-task",
  decides: "A task that has landed is done for good, and nobody starts it again: work that is owed again is another task.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: landed,
});

export const dropFollowsTheApprovedPlan = refuses({
  name: "drop-follows-the-approved-plan",
  decides: "Until the principal has approved the plan a task is taken out of it by an edit, and only after that is one dropped.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, step }: NamedTask & { /** Where the run stands. */ readonly step: Step }): { readonly task: string; readonly step: number } | null =>
    (step >= STEP_OF_THE_WORK ? null : { task, step }),
});

export const noDropOfLandedTask = refuses({
  name: "no-drop-of-landed-task",
  decides: "The work of a task that has landed is done, so it is not dropped.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: landed,
});

interface HeldTask extends NamedTask {
  /** The agents that have it and have not ended, by their names. */
  readonly agents: readonly string[];
  readonly waitsToLand: boolean;
}
/** A task that was started and whose agent is gone is nobody's, so it may be dropped. */
export const noDropOfTaskAtWork = refuses({
  name: "no-drop-of-task-at-work",
  decides: "A task is not dropped while an agent works on it or while it waits to land.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, agents, waitsToLand }: HeldTask): { readonly task: string; readonly agents: readonly string[]; readonly waitsToLand: boolean } | null =>
    (agents.length > 0 || waitsToLand ? { task, agents, waitsToLand } : null),
});

export const dropRules = [namedTaskIsOfThePlan, namedTaskCanBeRead, noStartOutsideTheApprovedPlan, noStartOfLandedTask, dropFollowsTheApprovedPlan, noDropOfLandedTask, noDropOfTaskAtWork] as const;
