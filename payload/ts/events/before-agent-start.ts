// The guardrail on an agent's start, and on a message to an agent.
import { beforeMessage, beforeStart } from "../operations/events/before-agent-start.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeAgentStart: Handler<"before-agent-start"> = async ({ agentStart: start, ...input }, course) =>
  ({ ...SILENT, ...(await (start.how === "message" ? beforeMessage({ ...input, start }, course) : beforeStart({ ...input, start }, course))) });
