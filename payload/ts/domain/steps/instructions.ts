// Which instructions of the run an agent has yet to be shown.
import type { AgentId, TaskId } from "../../core/ids.ts";
import { binds } from "../agents/instructions.ts";
import type { Instruction } from "../run/types.ts";

/**
 * The instructions that bind an agent and were not shown to it, in their order. One whose work is done binds all the same. The list of a run
 * holds none that was taken back.
 */
export const unreadInstructions = (instructions: readonly Instruction[], task: TaskId | null, agent: AgentId): readonly Instruction[] =>
  instructions.filter((one) => binds(one, { task, agent }) && !one.shownTo.has(agent));
