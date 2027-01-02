// What an operation does with the instructions of a run.
import type { RunName, SessionId, ToolCallId } from "../core/ids.ts";
import { unreadInstructions } from "../domain/steps/instructions.ts";
import type { InstructedAgent } from "../domain/steps/question-rules.ts";
import type { Working } from "./apply.ts";
import { addToRun } from "./runs.ts";

/**
 * Records that the agent is shown each instruction it has yet to be shown, for an answer that holds them. One that cannot be recorded
 * is told once more, which loses nothing.
 */
export async function markShown({ instructions, task, agent }: InstructedAgent, { run, session, call }: { readonly run: RunName; readonly session: SessionId; readonly call: ToolCallId }, working: Working): Promise<void> {
  for (const { instruction } of unreadInstructions(instructions, task, agent)) await addToRun(run, session, { kind: "instruction-shown", instruction, agent }, working, call);
}
