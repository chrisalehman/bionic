// The handlers of a run's beginning and its course.
import { bind, declareManual, goOn, halt, resume, set } from "../operations/tools/run-course.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const runCourse = {
  run_bind: ({ given: { plan, beginAgain }, ...called }) => bind({ plan, beginAgain: beginAgain === true }, called),
  run_resume: ({ given: { handoff }, ...called }) => resume(handoff, called),
  run_advance: NOT_BUILT,
  run_set: ({ given, ...called }) => set({ setting: given.setting, value: "value" in given ? given.value : null }, called),
  run_halt: ({ given: { text }, ...called }) => halt(text, called),
  run_continue: ({ given: _, ...called }) => goOn(called),
  "run_declare-manual": ({ given: { text, why }, ...called }) => declareManual({ action: text, reason: why }, called),
} as const satisfies HandlersIn<"run">;
