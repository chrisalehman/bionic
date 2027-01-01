// The handlers of landing's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const landing = {
  landing_submit: NOT_BUILT,
  landing_withdraw: NOT_BUILT,
  landing_manual: NOT_BUILT,
  "landing_set-check": NOT_BUILT,
} as const satisfies HandlersIn<"landing">;
