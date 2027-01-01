// The handlers of a run's beginning and its course.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const runCourse = {
  run_bind: NOT_BUILT,
  run_resume: NOT_BUILT,
  run_advance: NOT_BUILT,
  run_set: NOT_BUILT,
  run_halt: NOT_BUILT,
  run_continue: NOT_BUILT,
  "run_declare-manual": NOT_BUILT,
} as const satisfies HandlersIn<"run">;
