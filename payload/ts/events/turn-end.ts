// The end of a turn of the session's main thread.
import type { Handler } from "./handler.ts";

export const turnEnd: Handler<"turn-end"> = async () => "not-built";
