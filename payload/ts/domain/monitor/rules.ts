// The rules on what an idle session must be told, and when.
import { newsAndActionsRules } from "./news-and-actions.ts";
import { turnAndNoticeRules } from "./turn-and-notice.ts";
import { whatStandsRules } from "./what-stands.ts";

export const rules = [...whatStandsRules, ...newsAndActionsRules, ...turnAndNoticeRules] as const;
