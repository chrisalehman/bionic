// What the store holds of sessions, gathered for whoever handles an event or a tool call. It reads the files; what the entries
// add up to is the domain's to say.
import { parseId, type SessionId, type ToolCallId } from "../core/ids.ts";
import { recordsToRead, sessionState } from "../domain/agents/session-state.ts";
import type { SessionState } from "../domain/agents/types.ts";
import { agentJoin } from "../formats/claims/agent-join.ts";
import { stopRequestUse } from "../formats/claims/stop-request-use.ts";
import { type IdsOf, type NotRead, type OneUseFormat, pathOf, read } from "../formats/format.ts";
import { type SessionEntry, sessionRecord } from "../formats/records/session-record.ts";
import type { NotOwned } from "../system/owned.ts";
import type { Unread } from "../system/paths.ts";
import { namesKept, readKept, type Store } from "../system/store.ts";

/** Told of each thing that could not be read whole. Where it throws, no state is given; where it does not, the rest is read on. */
type OnUnread = (what: string) => void;
const why = (fault: NotRead | NotOwned | Unread): string => ("why" in fault ? fault.why : fault.code);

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
  const own = await recordOf(session, "the session's record", store, unread);
  const records = new Map([[session, own]]);
  for (let next = recordsToRead(session, records); next.length > 0; next = recordsToRead(session, records)) {
    const found = await Promise.all(next.map(async (one) => [one, await recordOf(one, `the record of session ${one}, whose agent it took,`, store, unread)] as const));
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

/** What could not be read of it is told of; what is sound of it is given. */
async function recordOf(session: SessionId, what: string, store: Store, unread: OnUnread): Promise<readonly SessionEntry[]> {
  const record = read(sessionRecord, await readKept(pathOf(store.protected, sessionRecord.place, { session })));
  if (!record.ok) {
    unread(`${what} was not read: ${why(record.error)}`);
    return [];
  }
  const [damaged] = record.value.damaged;
  if (damaged !== undefined) unread(`${what} is damaged at line ${damaged.line}`);
  return record.value.entries;
}

/** What a one-use file holds, and null where there is none. */
async function valueAt<T, Kind extends string>(format: OneUseFormat<T, Kind>, ids: IdsOf<NoInfer<Kind>>, what: string, store: Store, unread: OnUnread): Promise<T | null> {
  const file = read(format, await readKept(pathOf(store.protected, format.place, ids)));
  if (file.ok) return file.value.found ? file.value.value : null;
  unread(`${what} was not read: ${why(file.error)}`);
  return null;
}
/** What was found under each id, without those under which nothing was. */
async function valuesOf<Key, T>(ids: readonly Key[], at: (id: Key) => Promise<T | null>): Promise<ReadonlyMap<Key, T>> {
  const found = await Promise.all([...new Set(ids)].map(async (id) => [id, await at(id)] as const));
  return new Map(found.flatMap(([id, value]) => (value === null ? [] : [[id, value] as const])));
}
