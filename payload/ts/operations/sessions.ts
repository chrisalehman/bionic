// What the store holds of sessions, gathered for whoever handles an event or a tool call. It reads the files; what the entries
// add up to is the domain's to say.
import { parseId, type SessionId, type ToolCallId } from "../core/ids.ts";
import { recordsToRead, sessionState } from "../domain/agents/session-state.ts";
import type { SessionState } from "../domain/agents/types.ts";
import { agentJoin } from "../formats/claims/agent-join.ts";
import { stopRequestUse } from "../formats/claims/stop-request-use.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { namesKept, type Store } from "../system/store.ts";
import { type OnUnread, recordAt, valueAt, valuesOf, why } from "./kept.ts";

/** The state of a session, for a rule to rest on. A damaged line may be the very one the rule would rest on, so with one there is none. */
export const sessionOf = (session: SessionId, store: Store): Promise<SessionState> =>
  stateOf(session, store, (what) => { throw new Error(what); });

/**
 * The state of every other session of the project, in the order of their ids. Of one that could not be read whole it holds what could
 * be: a session that left a damaged record behind would otherwise hold up every other one for good.
 */
export async function otherSessionsOf(session: SessionId, store: Store): Promise<readonly SessionState[]> {
  const names = await namesKept({ owner: store.protected, names: SESSIONS });
  if (!names.ok) throw new Error(`the sessions of the project could not be listed: ${why(names.error)}`);
  const ids = names.value.flatMap((name) => {
    const id = parseId("session", name);
    return id.ok && id.value !== session ? [id.value] : [];
  });
  return Promise.all(ids.map((id) => stateOf(id, store, () => {})));
}
/** The folder in which each session has one: the names before the session's own in the place of its record. */
const SESSIONS = sessionRecord.place.names.slice(0, sessionRecord.place.names.findIndex((name) => typeof name !== "string")).filter((name) => typeof name === "string");

async function stateOf(session: SessionId, store: Store, unread: OnUnread): Promise<SessionState> {
  const own = await recordAt(sessionRecord, { session }, "the session's record", store, unread);
  const records = new Map([[session, own]]);
  for (let next = recordsToRead(session, records); next.length > 0; next = recordsToRead(session, records)) {
    const found = await Promise.all(next.map(async (one) => [one, await recordAt(sessionRecord, { session: one }, `the record of session ${one}, whose agent it took,`, store, unread)] as const));
    for (const [one, entries] of found) records.set(one, entries);
  }
  const calls = own.flatMap(({ entry }) => (entry.kind === "agent-started" || entry.kind === "agent-adopted" ? [entry.agentCall] : []));
  const requests = own.flatMap(({ entry }) => (entry.kind === "stop-requested" ? [entry.request] : []));
  const [joins, used] = await Promise.all([
    valuesOf(calls, (call: ToolCallId) => valueAt(agentJoin, { "tool-call": call }, `the file that joins the agent of call ${call}`, store, unread)),
    valuesOf(requests, (request) => valueAt(stopRequestUse, { session, "stop-request": request }, `the use of stop request ${request}`, store, unread)),
  ]);
  return sessionState(session, { records, joins, used });
}
