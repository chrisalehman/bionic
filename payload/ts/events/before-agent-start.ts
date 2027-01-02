// The guardrail on an agent's start, and on a message to an agent.
import { beforeStart } from "../operations/events/before-agent-start.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeAgentStart: Handler<"before-agent-start"> = async ({ agentStart: start, ...input }, course) =>
  (start.how === "message" ? "not-built" : { ...SILENT, ...(await beforeStart({ ...input, start }, course)) });
