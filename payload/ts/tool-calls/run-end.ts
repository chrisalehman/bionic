// The handlers of a run's end and of what it shows.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const runEnd = {
  run_end: NOT_BUILT,
  run_reopen: NOT_BUILT,
  "run_close-out": NOT_BUILT,
  run_promote: NOT_BUILT,
  run_show: NOT_BUILT,
  run_log: NOT_BUILT,
} as const satisfies HandlersIn<"run">;
