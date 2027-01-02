// The handlers of override's tools.
import { requestOverride } from "../operations/tools/override.ts";
import type { HandlersIn } from "./handler.ts";

export const override = {
  override_request: ({ given: { key }, ...called }) => requestOverride(key, called),
} as const satisfies HandlersIn<"override">;
