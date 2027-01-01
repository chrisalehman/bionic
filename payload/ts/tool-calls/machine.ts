// The handlers of machine's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const machine = {
  machine_share: NOT_BUILT,
  machine_probe: NOT_BUILT,
} as const satisfies HandlersIn<"machine">;
