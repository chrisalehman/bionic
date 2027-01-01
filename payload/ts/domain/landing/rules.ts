// The rules on how work reaches a run's working branch and whether the branch still passes.
import { changeRules } from "./change.ts";
import { checkRules } from "./check.ts";
import { queueRules } from "./queue.ts";
import { recordTaskRules } from "./record-tasks.ts";
import { taskRules } from "./task-rules.ts";

export const rules = [...queueRules, ...taskRules, ...changeRules, ...checkRules, ...recordTaskRules] as const;
