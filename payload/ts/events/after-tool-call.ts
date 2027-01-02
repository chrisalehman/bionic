// What a tool call that did not fail showed.
import { afterCall } from "../operations/events/after-tool-call.ts";
import { type Handler, SILENT } from "./handler.ts";

export const afterToolCall: Handler<"after-tool-call"> = async (input, course) => ({ ...SILENT, context: await afterCall(input, course) });
