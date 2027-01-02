// The handlers of landing's tools.
import { setCheck, withdraw } from "../operations/tools/landing.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const landing = {
  landing_submit: NOT_BUILT,
  landing_withdraw: withdraw,
  landing_manual: NOT_BUILT,
  "landing_set-check": setCheck,
} as const satisfies HandlersIn<"landing">;
