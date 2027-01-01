// The rules on how work reaches a run's working branch and whether the branch still passes.
import { byHandRules } from "./by-hand.ts";
import { changeRules } from "./change.ts";
import { checkRules } from "./check.ts";
import { codeHostRules } from "./code-host.ts";
import { fullTestRunRules } from "./full-test-runs.ts";
import { generatedFileRules } from "./generated-files.ts";
import { mergeRules } from "./merge.ts";
import { queueRules } from "./queue.ts";
import { recordTaskRules } from "./record-tasks.ts";
import { taskRules } from "./task-rules.ts";
import { timedTestRules } from "./timed-tests.ts";

export const rules = [
  ...queueRules, ...taskRules, ...changeRules, ...checkRules, ...recordTaskRules, ...mergeRules, ...generatedFileRules, ...byHandRules, ...codeHostRules, ...fullTestRunRules, ...timedTestRules,
] as const;
