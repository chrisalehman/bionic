// What the event before a shell command does: it gathers what the session's record says, and asks the rules on a command in their order.
import { consult } from "../../core/consult.ts";
import type { SessionId } from "../../core/ids.ts";
import { noCommandWithAgentsNotToldApart } from "../../domain/agents/rules.ts";
import { isActive, sessionState } from "../../domain/agents/session-state.ts";
import type { SessionState } from "../../domain/agents/types.ts";
import type { Refusal } from "../../domain/declared.ts";
import { pathOf, read } from "../../formats/format.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { type Store, readKept } from "../../system/store.ts";

const RULES = [noCommandWithAgentsNotToldApart] as const;

/** A damaged line may be the very one a rule would rest on, so a record that has one is no ground to let a command through. */
async function gathered(session: SessionId, store: Store): Promise<SessionState> {
  const record = read(sessionRecord, await readKept(pathOf(store.protected, sessionRecord.place, { session })));
  if (!record.ok) throw new Error(`the session's record was not read: ${"why" in record.error ? record.error.why : record.error.code}`);
  const [damaged] = record.value.damaged;
  if (damaged !== undefined) throw new Error(`the session's record is damaged at line ${damaged.line}`);
  return sessionState(session, { records: new Map([[session, record.value.entries]]), joins: new Map(), used: new Map() });
}

/** Nothing reads yet what a command does, so each one counts as one that may write. */
export async function beforeCommand({ session }: { readonly session: SessionId }, { store }: { readonly store: Store }): Promise<readonly Refusal[]> {
  const state = await gathered(session, store);
  return isActive(state) ? consult(RULES, { agents: state.agents, guarded: true }, new Set(), "never") : [];
}
