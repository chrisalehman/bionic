// An agent's start, and what every agent is told.
import type { Handler } from "./handler.ts";

export const agentStart: Handler<"agent-start"> = async () => "not-built";
