// The handlers of test's tools.
import { measureAgain, regressionStatus } from "../operations/tools/test.ts";
import type { HandlersIn } from "./handler.ts";

export const test = {
  "test_regression-status": regressionStatus,
  "test_measure-again": measureAgain,
} as const satisfies HandlersIn<"test">;
