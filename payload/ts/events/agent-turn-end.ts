// The end of an agent's turn.
import type { Handler } from "./handler.ts";

export const agentTurnEnd: Handler<"agent-turn-end"> = async () => "not-built";
