// The handlers of task's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const task = {
  task_start: NOT_BUILT,
  task_add: NOT_BUILT,
  task_drop: NOT_BUILT,
  task_brief: NOT_BUILT,
  task_show: NOT_BUILT,
  task_list: NOT_BUILT,
} as const satisfies HandlersIn<"task">;
