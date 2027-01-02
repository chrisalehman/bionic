// Who a task is started for: the role that does it, whether it takes the place of a writing agent, how many such places are free, and
// which tasks of the order start now.
import type { RunName, TaskId } from "../../core/ids.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import { agentName } from "../agents/entries.ts";
import type { AgentEntry, Role } from "../agents/types.ts";
import { writesCode } from "../plan/files.ts";
import { questionsOf, readersAt } from "../plan/readers.ts";
import { SCALE_PROFILES } from "../plan/scales.ts";
import type { Plan, Rigor, Scale, Task, TaskKind } from "../plan/types.ts";
import { writersAtWork } from "./slots.ts";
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

export interface PlacesAsked {
  readonly run: RunName | null;
  readonly agents: readonly AgentEntry[];
  /** The tasks that were begun, are not over and take a place. */
  readonly begun: readonly TaskId[];
  /** Admission control's record. */
  readonly entries: readonly AdmissionEntry[];
}
/** Who takes a place among the agents that write in a run, each by its name: those at work, and each begun task no agent was started for, since it gets its agent next. */
export const placesTaken = ({ run, agents, begun, entries }: PlacesAsked): readonly string[] =>
  [...writersAtWork(run, agents, entries).map(agentName), ...begun.filter((task) => !agents.some((one) => one.task === task))];

/** How many agents that write may work at once, and who said so. */
export type WritingAgentsAllowed = { readonly atMost: number; readonly by: "principal" | "scale" };
/** A number the principal set stands over the one of the plan's scale. Null where nobody set one. */
export function allowedWriters({ set, scale }: { readonly set: number | null; readonly scale: Scale | null }): WritingAgentsAllowed | null {
  if (set !== null) return { atMost: set, by: "principal" };
  const ofScale = scale === null ? null : SCALE_PROFILES[scale].writersAtMost;
  return ofScale === null ? null : { atMost: ofScale, by: "scale" };
}

/** How many more the allowed number leaves, with so many at work. */
export const leftOf = ({ atMost }: WritingAgentsAllowed, atWork: number): number => Math.max(0, atMost - atWork);

interface WritingAgents {
  readonly allowed: WritingAgentsAllowed | null;
  readonly atWork: number;
  /** The places the plan leaves before its next full test run, as they are counted for the rule on them. Null where none are counted. */
  readonly beforeTheTestRun: number | null;
}
/** How many more agents that write may start. Null where nothing limits them. */
export function writersFree({ allowed, atWork, beforeTheTestRun }: WritingAgents): number | null {
  const limits = [...(allowed === null ? [] : [leftOf(allowed, atWork)]), ...(beforeTheTestRun === null ? [] : [beforeTheTestRun])];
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
