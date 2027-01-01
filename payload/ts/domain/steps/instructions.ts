// Which instructions of the run an agent has yet to be shown.
import type { AgentId, TaskId } from "../../core/ids.ts";
import type { Instruction } from "../run/types.ts";

/**
 * The instructions that bind the agent of a task and were not shown to it, in their order. One whose work is done binds all the same. The
 * list of a run holds none that was taken back.
 */
export const unreadInstructions = (instructions: readonly Instruction[], task: TaskId, agent: AgentId): readonly Instruction[] =>
  instructions.filter((one) => (one.task === null || one.task === task) && !one.shownTo.has(agent));
