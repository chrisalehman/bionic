// The rules on a task that a call names, and on dropping one: its work is recorded as no longer needed, and the plan stays as it is.
import { refuses } from "../../core/rule.ts";
import { STEP_OF_THE_WORK } from "./steps.ts";
import type { Plan, Step } from "./types.ts";

interface NamedTask {
  /** As the call names it. */
  readonly task: string;
}

type NotOfThePlan = { readonly task: string; readonly tasks: readonly string[] };
/** What is told of a task that a plan does not have: its name, and those the plan has. Null where it is one of them. */
export function notOfThePlan(task: string, { tasks: all }: { readonly tasks: Pick<Plan["tasks"], "keys"> }): NotOfThePlan | null {
  const tasks: readonly string[] = [...all.keys()];
  return tasks.includes(task) ? null : { task, tasks };
}
export const namedTaskIsOfThePlan = refuses({
  name: "named-task-is-of-the-plan",
  decides: "A task that a call names is one of the plan's.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, plan }: NamedTask & { readonly plan: Parameters<typeof notOfThePlan>[1] }): NotOfThePlan | null => notOfThePlan(task, plan),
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
  decide: ({ task, hasLanded }: NamedTask & { readonly hasLanded: boolean }): { readonly task: string } | null => (hasLanded ? { task } : null),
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

export const dropRules = [namedTaskIsOfThePlan, dropFollowsTheApprovedPlan, noDropOfLandedTask, noDropOfTaskAtWork] as const;
