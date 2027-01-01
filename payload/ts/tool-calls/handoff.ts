// The handlers of handoff's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const handoff = {
  handoff_write: NOT_BUILT,
} as const satisfies HandlersIn<"handoff">;
