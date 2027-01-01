// The handlers of override's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const override = {
  override_request: NOT_BUILT,
} as const satisfies HandlersIn<"override">;
