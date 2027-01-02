// The handlers of the tools on a session.
import { acknowledge, activateByHand, cleanUp, lastNoticeIn, pendingIn, sessionsOfRun } from "../operations/tools/session.ts";
import type { HandlersIn } from "./handler.ts";

export const session = {
  session_activate: ({ given: { root }, ...called }) => activateByHand(root ?? null, called),
  session_cleanup: ({ given: { dryRun }, ...called }) => cleanUp(dryRun === true, called),
  session_pending: pendingIn,
  session_notice: lastNoticeIn,
  session_acknowledge: ({ given: { action, subjects, why }, ...called }) => acknowledge({ action, subjects: subjects ?? [], why }, called),
  session_list: ({ caller, store }) => sessionsOfRun(caller.run, store),
} as const satisfies HandlersIn<"session">;
