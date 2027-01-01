// The handlers of criterion's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const criterion = {
  criterion_prove: NOT_BUILT,
  "criterion_set-test": NOT_BUILT,
  criterion_waive: NOT_BUILT,
  criterion_show: NOT_BUILT,
} as const satisfies HandlersIn<"criterion">;
