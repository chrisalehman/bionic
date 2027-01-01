// What the event before a shell command does: it gathers what the session's record says, and asks the rules on a command in their order.
import { consult } from "../../core/consult.ts";
import type { SessionId } from "../../core/ids.ts";
import { noCommandWithAgentsNotToldApart } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { Refusal } from "../../domain/declared.ts";
import type { Store } from "../../system/store.ts";
import { sessionOf } from "../sessions.ts";

const RULES = [noCommandWithAgentsNotToldApart] as const;

/** Nothing reads yet what a command does, so each one counts as one that may write. */
export async function beforeCommand({ session }: { readonly session: SessionId }, { store }: { readonly store: Store }): Promise<readonly Refusal[]> {
  const state = await sessionOf(session, store);
  return isActive(state) ? consult(RULES, { agents: state.agents, guarded: true }, new Set(), "never") : [];
}
