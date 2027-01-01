// The handlers of standing's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const standing = {
  standing_list: NOT_BUILT,
  standing_rule: NOT_BUILT,
  standing_permit: NOT_BUILT,
  "standing_approve-early": NOT_BUILT,
  standing_withdraw: NOT_BUILT,
} as const satisfies HandlersIn<"standing">;
