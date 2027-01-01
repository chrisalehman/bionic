// What the event before a call of one of bionic's own tools does: it keeps who calls, under the call's id, for the tool to take up.
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import type { Refusal } from "../../domain/declared.ts";
import type { Working } from "../apply.ts";
import { keepCaller } from "../caller.ts";

interface BeforeTool {
  readonly session: SessionId;
  /** Null for the main thread of the session. */
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  readonly toolCall: ToolCallId;
  readonly bionicTool: { readonly tool: string };
}
/** Every tool there is only reads and belongs to no run, so any caller may call it and no run is looked for. */
export function beforeTool({ session, agent, agentType, toolCall, bionicTool: { tool } }: BeforeTool, working: Working): Promise<readonly Refusal[]> {
  return keepCaller(toolCall, { session, agent: agent === null ? null : { id: agent, type: agentType ?? "" }, run: null, tool, answer: { is: "no-objection" } }, working);
}
