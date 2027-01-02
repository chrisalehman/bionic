// The handler of the status report.
import { reportStatus } from "../operations/tools/report.ts";
import type { HandlersIn } from "./handler.ts";

export const report = {
  report_status: ({ given: { line }, ...called }) => reportStatus({ line: line === true }, called),
} as const satisfies HandlersIn<"report">;
