// The handler of the status report.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const report = {
  report_status: NOT_BUILT,
} as const satisfies HandlersIn<"report">;
