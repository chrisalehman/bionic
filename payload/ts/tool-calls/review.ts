// The handlers of review's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const review = {
  review_add: NOT_BUILT,
  review_waive: NOT_BUILT,
  review_diagnose: NOT_BUILT,
  review_list: NOT_BUILT,
} as const satisfies HandlersIn<"review">;
