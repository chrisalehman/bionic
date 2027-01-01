// What a tool call that did not fail showed.
import type { Handler } from "./handler.ts";

export const afterToolCall: Handler<"after-tool-call"> = async () => "not-built";
