// The handler of the removal tool.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const removal = {
  setup_remove: NOT_BUILT,
} as const satisfies HandlersIn<"setup">;
