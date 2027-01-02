// The handlers of the reports of landings, of time and of the scorecard.
import { reportLandings, reportScorecard, reportTime } from "../operations/tools/report-accounts.ts";
import type { HandlersIn } from "./handler.ts";

export const reportAccounts = {
  report_time: (called) => reportTime(called),
  report_landings: ({ given, ...called }) => reportLandings({
    tasks: given.tasks === true, byHand: "manualActions" in given ? { since: given.since ?? null, until: given.until ?? null } : null,
  }, called),
  report_scorecard: (called) => reportScorecard(called),
} as const satisfies HandlersIn<"report">;
