// The handlers of test's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const test = {
  "test_regression-status": NOT_BUILT,
  "test_measure-again": NOT_BUILT,
} as const satisfies HandlersIn<"test">;
