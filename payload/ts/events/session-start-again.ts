// A session that starts again after a clear or a compaction.
import type { Handler } from "./handler.ts";

export const sessionStartAgain: Handler<"session-start-again"> = async () => "not-built";
