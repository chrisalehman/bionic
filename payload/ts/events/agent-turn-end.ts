// The end of an agent's turn.
import { atAgentTurnEnd } from "../operations/events/agent-turn-end.ts";
import { type Handler, SILENT } from "./handler.ts";

export const agentTurnEnd: Handler<"agent-turn-end"> = async (input, course) => ({ ...SILENT, refusals: await atAgentTurnEnd(input, course) });
