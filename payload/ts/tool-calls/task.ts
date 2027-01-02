// The handlers of task's tools.
import { dropTask, listTasks } from "../operations/tools/task.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const task = {
  task_start: NOT_BUILT,
  task_add: NOT_BUILT,
  task_drop: dropTask,
  task_brief: NOT_BUILT,
  task_show: NOT_BUILT,
  task_list: listTasks,
} as const satisfies HandlersIn<"task">;
