// The pages an agent is told for its task.
import { pagesForAgent } from "../operations/events/agent-start.ts";
import { type Handler, SILENT } from "./handler.ts";

export const agentStartTaskPages: Handler<"agent-start-task-pages"> = async (input, course) => ({ ...SILENT, messages: await pagesForAgent("task", input, course) });
