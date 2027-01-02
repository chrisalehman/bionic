// The end of a turn of the session's main thread.
import { atTurnEnd } from "../operations/events/turn-end.ts";
import { type Handler, SILENT } from "./handler.ts";

export const turnEnd: Handler<"turn-end"> = async ({ session, heldBefore, stillRunning, lastMessage }, course) =>
  ({ ...SILENT, ...(await atTurnEnd({ session, heldBefore, stillRunning, lastMessage: lastMessage?.raw ?? null }, course)) });
