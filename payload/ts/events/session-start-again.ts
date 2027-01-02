// A session that starts again after a clear or a compaction. What it heard as it opened is gone from what the model reads, so it is told again.
import { openingText } from "../operations/opening-text.ts";
import { type Handler, SILENT } from "./handler.ts";

export const sessionStartAgain: Handler<"session-start-again"> = async ({ session }, course) => ({ ...SILENT, ...(await openingText(session, course)) });
