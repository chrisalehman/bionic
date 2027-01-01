// The pages an agent is told for a review.
import { pagesForAgent } from "../operations/events/agent-start.ts";
import { type Handler, SILENT } from "./handler.ts";

export const agentStartReviewPages: Handler<"agent-start-review-pages"> = async (input, course) => ({ ...SILENT, messages: await pagesForAgent("review", input, course) });
