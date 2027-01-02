// The handlers of task's tools.
import { briefTask, dropTask, listTasks, showTask, startTask } from "../operations/tools/task.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";
import { TOOL_NAMES } from "./table.ts";

export const task = {
  task_start: (course) => startTask(course, TOOL_NAMES),
  task_add: NOT_BUILT,
  task_drop: dropTask,
  task_brief: (course) => briefTask(course, TOOL_NAMES),
  task_show: showTask,
  task_list: listTasks,
} as const satisfies HandlersIn<"task">;
