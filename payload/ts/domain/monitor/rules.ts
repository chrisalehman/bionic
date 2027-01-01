// The rules on what an idle session must be told, and when.
import { turnAndNoticeRules } from "./turn-and-notice.ts";

export const rules = [...turnAndNoticeRules] as const;
