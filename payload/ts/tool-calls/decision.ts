// The handlers of decision's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const decision = {
  decision_list: NOT_BUILT,
  decision_show: NOT_BUILT,
  decision_put: NOT_BUILT,
  decision_rule: NOT_BUILT,
} as const satisfies HandlersIn<"decision">;
