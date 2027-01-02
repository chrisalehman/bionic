// Which instructions of the run an agent has yet to be shown.
import type { AgentId, Id, TaskId, ToolCallId } from "../../core/ids.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { binds } from "../agents/instructions.ts";
import type { Instruction } from "../run/types.ts";

/**
 * The instructions that bind an agent and were not shown to it, in their order. One whose work is done binds all the same. The list of a run
 * holds none that was taken back.
 */
export const unreadInstructions = (instructions: readonly Instruction[], task: TaskId | null, agent: AgentId): readonly Instruction[] =>
  instructions.filter((one) => binds(one, { task, agent }) && !one.shownTo.has(agent));

/**
 * The instructions another call tells an agent, of those the record of the run says it was shown. Calls of one agent may end at one moment,
 * and each has then recorded the same instruction: the call whose entry stands first tells it.
 */
export function toldByAnother(entries: readonly RunEntry[], { agent, call }: { readonly agent: AgentId; readonly call: ToolCallId }): ReadonlySet<Id<"instruction">> {
  const first = new Map<Id<"instruction">, ToolCallId | null>();
  for (const { entry, call: by } of entries) if (entry.kind === "instruction-shown" && entry.agent === agent && !first.has(entry.instruction)) first.set(entry.instruction, by);
  return new Set([...first].filter(([, by]) => by !== call).map(([instruction]) => instruction));
}
