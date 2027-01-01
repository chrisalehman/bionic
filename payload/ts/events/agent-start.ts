// An agent's start, and what every agent is told.
import { atAgentStart } from "../operations/events/agent-start.ts";
import { type Handler, SILENT } from "./handler.ts";

export const agentStart: Handler<"agent-start"> = async (input, course) => ({ ...SILENT, messages: await atAgentStart(input, course) });
