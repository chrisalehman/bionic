// The handlers of session's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const session = {
  session_activate: NOT_BUILT,
  session_cleanup: NOT_BUILT,
  session_pending: NOT_BUILT,
  session_notice: NOT_BUILT,
  session_acknowledge: NOT_BUILT,
  session_list: NOT_BUILT,
} as const satisfies HandlersIn<"session">;
