// The handlers of the reports of landings, of time and of what was foretold.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const reportAccounts = {
  report_time: NOT_BUILT,
  report_landings: NOT_BUILT,
  report_scorecard: NOT_BUILT,
} as const satisfies HandlersIn<"report">;
