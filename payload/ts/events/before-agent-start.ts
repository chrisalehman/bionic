// The guardrail on an agent's start, and on a message to an agent.
import type { Handler } from "./handler.ts";

export const beforeAgentStart: Handler<"before-agent-start"> = async () => "not-built";
