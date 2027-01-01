// What the event at a typed command page does: where the page is bionic's main skill it makes the session active, and asks the rule
// whether the page may expand. Of any other page it reads nothing.
import { consult } from "../../core/consult.ts";
import type { SessionId } from "../../core/ids.ts";
import { noPageWithoutActivation } from "../../domain/agents/rules.ts";
import { isMainSkill } from "../../domain/agents/session-state.ts";
import { activate, opening, type Opening } from "../activation.ts";
import type { Working } from "../apply.ts";

const RULES = [noPageWithoutActivation] as const;

interface AtPage {
  readonly session: SessionId;
  readonly commandPage: { readonly name: string };
}
/** The harness shows the principal the reason of a page that is refused, so nothing else is said of it. */
export async function atCommandPage({ session, commandPage: { name: page } }: AtPage, working: Working): Promise<Opening> {
  if (!isMainSkill(page)) return {};
  const activation = await activate({ session, page, toolCall: null }, working);
  const refusals = consult(RULES, { page, kept: activation.kept }, new Set(), "never");
  return refusals.length > 0 ? { refusals } : opening(session, activation, working);
}
