// The handlers of instruction's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const instruction = {
  instruction_add: NOT_BUILT,
  instruction_withdraw: NOT_BUILT,
  instruction_settle: NOT_BUILT,
  instruction_list: NOT_BUILT,
} as const satisfies HandlersIn<"instruction">;
