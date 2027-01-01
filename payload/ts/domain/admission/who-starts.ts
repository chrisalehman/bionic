// Who a task is started for: the role that does it, whether it takes the place of a writing agent, how many such places are free, and
// which tasks of the order start now.
import type { TaskId } from "../../core/ids.ts";
import type { Role } from "../agents/types.ts";
import { writesCode } from "../plan/files.ts";
import { readersAt } from "../plan/readers.ts";
import { SCALE_PROFILES } from "../plan/scales.ts";
import type { Plan, Rigor, Scale, Task, TaskKind } from "../plan/types.ts";
import { questionsOf } from "./start-order.ts";
import type { TaskStart } from "./types.ts";

/** The roles that may do a task. With one it is that one; with more, what the plan says of the task does not choose between them. */
export function rolesOf(task: Task, rigor: Rigor | null): readonly Role[] {
  switch (task.kind) {
    case "build": case "test": case "prototype": case "correction":
      return task.complexity === null ? ["implementor", "senior-implementor"] : [task.complexity === "complex" ? "senior-implementor" : "implementor"];
    case "verify": case "walk": case "integrate": case "close-out": return ["implementor"];
    case "document": return ["senior-implementor"];
    case "review": return rigor === null ? [] : [...new Set(questionsOf(task).map((question) => readersAt(rigor)[question]))];
  }
}

// ---- the places of writing agents

const LEAVE_A_RECORD: ReadonlySet<TaskKind> = new Set<TaskKind>(["verify", "walk", "review"]);
/** Whether its agent takes a place among those that write. One that only looks and leaves a record takes none. */
export const takesAPlace = (task: Task): boolean => !LEAVE_A_RECORD.has(task.kind) || writesCode(task);

/** How many agents that write may work at once, and who said so. */
export type WritersAllowed = { readonly atMost: number; readonly by: "principal" | "scale" };
/** A number the principal set stands over the one of the plan's scale. Null where nobody set one. */
export function allowedWriters({ set, scale }: { readonly set: number | null; readonly scale: Scale | null }): WritersAllowed | null {
  if (set !== null) return { atMost: set, by: "principal" };
  const ofScale = scale === null ? null : SCALE_PROFILES[scale].writersAtMost;
  return ofScale === null ? null : { atMost: ofScale, by: "scale" };
}

/**
 * The landings a plan lets stand before the full tests are run. Every open task that writes brings one more, so it has its place from its
 * start, and no more start than can land before that run.
 */
export interface Batch {
  readonly count: number;
  /** The landings no full test run was made of. None where they changed nothing it tests. */
  readonly unproven: number;
  readonly open: readonly TaskId[];
}
export const placesInBatch = ({ count, unproven, open }: Batch): number => Math.max(0, count - unproven - open.length);

/** How many more agents that write may start. Null where nothing limits them. */
export function writersFree({ allowed, atWork, batch }: { readonly allowed: WritersAllowed | null; readonly atWork: number; readonly batch: Batch | null }): number | null {
  const limits = [...(allowed === null ? [] : [Math.max(0, allowed.atMost - atWork)]), ...(batch === null ? [] : [placesInBatch(batch)])];
  return limits.length === 0 ? null : Math.min(...limits);
}

// ---- who starts now

export interface StartNow {
  readonly task: TaskId;
  /** The orchestrator does the merge itself, and no agent is started for it. */
  readonly by: "orchestrator" | "writing-agent" | "read-only-agent";
}
/** Each task that waits for nothing, in the order, and of those that write no more than there are places for. */
export function tasksToStartNow({ plan, order, places }: { readonly plan: Plan; readonly order: readonly TaskStart[]; readonly places: number | null }): readonly StartNow[] {
  let free = places ?? Infinity;
  return order.flatMap(({ task: id, waits }): readonly StartNow[] => {
    const task = plan.tasks.get(id);
    if (task === undefined || waits.length > 0) return [];
    if (task.kind === "integrate") return [{ task: id, by: "orchestrator" }];
    if (!takesAPlace(task)) return [{ task: id, by: "read-only-agent" }];
    if (free < 1) return [];
    free -= 1;
    return [{ task: id, by: "writing-agent" }];
  });
}
