// The handlers of landing's tools.
import { manual, setCheck, submit, withdraw } from "../operations/tools/landing.ts";
import type { HandlersIn } from "./handler.ts";

export const landing = {
  landing_submit: submit,
  landing_withdraw: withdraw,
  landing_manual: manual,
  "landing_set-check": setCheck,
} as const satisfies HandlersIn<"landing">;
