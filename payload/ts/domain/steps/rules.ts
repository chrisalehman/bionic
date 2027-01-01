// The rules on what a step asks before it is taken and what the principal has ruled.
import { approvalRules } from "./approval-rules.ts";
import { stepRules } from "./condition-rules.ts";

export const rules = [...stepRules, ...approvalRules] as const;
