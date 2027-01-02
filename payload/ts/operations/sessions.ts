// What the store holds of sessions, gathered for whoever handles an event or a tool call, and the one way an entry is added to it. It
// reads the files; what the entries add up to is the domain's to say.
import type { SessionId, ToolCallId } from "../core/ids.ts";
import { agentCallsOf, type KeptOfSessions, recordsToRead, sessionState, stopRequestsOf } from "../domain/agents/session-state.ts";
import type { Liveness, SessionState } from "../domain/agents/types.ts";
import { agentJoin } from "../formats/claims/agent-join.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { stopRequestUse } from "../formats/claims/stop-request-use.ts";
import { type SessionEntry, sessionRecord } from "../formats/records/session-record.ts";
import { isRunning, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Store } from "../system/store.ts";
import type { Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { failsOnUnread, idsKept, type OnUnread, recordAt, valueAt, valuesOf } from "./kept.ts";

/** The state of a session, for a rule to rest on. A damaged line may be the very one the rule would rest on, so with one there is none. */
export const sessionOf = (session: SessionId, store: Store): Promise<SessionState> =>
  stateOf(session, store, failsOnUnread);

/**
 * The state of every other session of the project, in the order of their ids. Of one that could not be read whole it holds what could
 * be: a session that left a damaged record behind would otherwise hold up every other one for good. Whoever asks may be told which it is.
 */
export async function otherSessionsOf(session: SessionId, store: Store, unread: (session: SessionId) => void = () => {}): Promise<readonly SessionState[]> {
  const ids = await idsKept(sessionRecord.place, store);
  return Promise.all(ids.filter((id) => id !== session).map((id) => stateOf(id, store, () => unread(id))));
}

/** The longest the system is waited for when it is asked which processes run, or how much of its memory is in use. */
export const SYSTEM_MS = 3000;
/**
 * Whether these sessions live, each by the core that wrote the last entry of its record. One without an entry is not among them. It is
 * not known of one that is not seen to run, where the processes or the whole of its record could not be read.
 */
export async function livenessOfSessions(sessions: readonly SessionId[], store: Store, deadline = deadlineIn(SYSTEM_MS)): Promise<ReadonlyMap<SessionId, Liveness>> {
  const last = await Promise.all(sessions.map(async (session) => {
    let isWhole = true;
    const entries = await recordAt(sessionRecord, { session }, store, () => { isWhole = false; });
    return { session, core: entries.at(-1)?.core ?? null, isWhole };
  }));
  const running = await readProcesses(last.flatMap(({ core }) => (core === null ? [] : [core.pid])), deadline);
  const livenessOf = ({ core, isWhole }: (typeof last)[number]): Liveness =>
    running.ok && core !== null && isRunning(core, running.value) ? "alive" : running.ok && isWhole ? "dead" : "unknown";
  return new Map(last.filter(({ core, isWhole }) => core !== null || !isWhole).map((one) => [one.session, livenessOf(one)]));
}
/** Those of these sessions that are taken to live: also each of which it is not known, for what a living session holds is not anybody's to take. */
export const livingAmong = async (sessions: readonly SessionId[], store: Store): Promise<ReadonlySet<SessionId>> =>
  new Set([...await livenessOfSessions(sessions, store)].flatMap(([session, is]) => (is === "dead" ? [] : [session])));

const stateOf = async (session: SessionId, store: Store, unread: OnUnread): Promise<SessionState> => sessionState(session, await keptOf([session], store, unread));
/** All that is kept of these sessions, with the records of those their agents were taken over from. The state of each is worked out from this and nothing else. */
export async function keptOf(sessions: readonly SessionId[], store: Store, unread: OnUnread): Promise<KeptOfSessions> {
  const own = [...new Set(sessions)];
  const records = new Map<SessionId, readonly SessionEntry[]>();
  const missing = (): readonly SessionId[] => [...new Set(own.flatMap((session) => recordsToRead(session, records)))];
  for (let next = missing(); next.length > 0; next = missing()) {
    const found = await Promise.all(next.map(async (one) => [one, await recordAt(sessionRecord, { session: one }, store, unread)] as const));
    for (const [one, entries] of found) records.set(one, entries);
  }
  const recordOf = (session: SessionId): readonly SessionEntry[] => records.get(session) ?? [];
  const [joins, used] = await Promise.all([
    valuesOf(own.flatMap((session) => agentCallsOf(recordOf(session))), (call) => valueAt(agentJoin, { "tool-call": call }, store, unread)),
    Promise.all(own.map((session) => valuesOf(stopRequestsOf(recordOf(session)).map(({ request }) => request), (request) => valueAt(stopRequestUse, { session, "stop-request": request }, store, unread)))),
  ]);
  return { records, joins, used: new Map(used.flatMap((one) => [...one])) };
}

/** Adds an entry to the session's record, by the tool call that led to it where there is one. */
export const addToSession = (session: SessionId, entry: SessionEntry["entry"], working: Working, call: ToolCallId | null = null): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call, override: null, entry }));
