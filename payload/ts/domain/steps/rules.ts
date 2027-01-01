// The rules on what a step asks before it is taken and what the principal has ruled.
import { amendmentRules } from "./amendment-rules.ts";
import { approvalRules } from "./approval-rules.ts";
import { stepRules } from "./condition-rules.ts";
import { decisionRules } from "./decision-rules.ts";
import { questionRules } from "./question-rules.ts";

export const rules = [...stepRules, ...approvalRules, ...decisionRules, ...questionRules, ...amendmentRules] as const;
