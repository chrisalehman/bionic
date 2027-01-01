// What the event before a skill starts does: where the skill is bionic's main one it makes the session active, and asks the rule whether
// the skill may load. Of any other skill it reads nothing.
import { consult } from "../../core/consult.ts";
import type { SessionId, ToolCallId } from "../../core/ids.ts";
import { noSkillWithoutActivation } from "../../domain/agents/rules.ts";
import { isMainSkill } from "../../domain/agents/session-state.ts";
import { activate, opening, type Opening } from "../activation.ts";
import type { Working } from "../apply.ts";

const RULES = [noSkillWithoutActivation] as const;

interface BeforeSkill {
  readonly session: SessionId;
  readonly toolCall: ToolCallId;
  readonly skillStart: { readonly skill: string };
}
export async function beforeSkillStart({ session, toolCall, skillStart: { skill: page } }: BeforeSkill, working: Working): Promise<Opening> {
  if (!isMainSkill(page)) return {};
  const activation = await activate({ session, page, toolCall }, working);
  const refusals = consult(RULES, { page, kept: activation.kept }, new Set(), "never");
  const [refusal] = refusals;
  return refusal === undefined ? opening(session, activation, working) : { refusals, notice: { message: "skill-not-loaded", facts: refusal.facts } };
}
