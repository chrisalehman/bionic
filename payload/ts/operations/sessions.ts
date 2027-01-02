// What the store holds of sessions, gathered for whoever handles an event or a tool call, and the one way an entry is added to it. It
// reads the files; what the entries add up to is the domain's to say.
import type { SessionId, ToolCallId } from "../core/ids.ts";
import { agentCallsOf, recordsToRead, sessionState, stopRequestsOf } from "../domain/agents/session-state.ts";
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

/**
 * The state of a session, for a rule to rest on. A damaged line may be the very one the rule would rest on, so with one in what the session
 * itself kept there is none. The record of a session it took an agent from tells of that agent alone, so of one that is damaged what can be
 * read holds, and an agent whose start cannot be read is on no list. Whoever has to say so is told of it by `otherSessionsOf`.
 */
export const sessionOf = (session: SessionId, store: Store): Promise<SessionState> =>
  stateOf(session, store, failsOnUnread, () => {});

/**
 * The state of every other session of the project, in the order of their ids. Of one that could not be read whole it holds what could
 * be: a session that left a damaged record behind would otherwise hold up every other one for good. Whoever asks may be told which it is.
 */
export async function otherSessionsOf(session: SessionId, store: Store, unread: (session: SessionId) => void = () => {}): Promise<readonly SessionState[]> {
  const ids = await idsKept(sessionRecord.place, store);
  return Promise.all(ids.filter((id) => id !== session).map((id) => stateOf(id, store, () => unread(id), () => unread(id))));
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

/** `unread` is told of what the session itself kept, and `ofAnother` of each record of a session that one of its agents was taken from. */
async function stateOf(session: SessionId, store: Store, unread: OnUnread, ofAnother: OnUnread): Promise<SessionState> {
  const own = await recordAt(sessionRecord, { session }, store, unread);
  const records = new Map([[session, own]]);
  for (let next = recordsToRead(session, records); next.length > 0; next = recordsToRead(session, records)) {
    const found = await Promise.all(next.map(async (one) => [one, await recordAt(sessionRecord, { session: one }, store, ofAnother)] as const));
    for (const [one, entries] of found) records.set(one, entries);
  }
  const [joins, used] = await Promise.all([
    valuesOf(agentCallsOf(own), (call) => valueAt(agentJoin, { "tool-call": call }, store, unread)),
    valuesOf(stopRequestsOf(own).map(({ request }) => request), (request) => valueAt(stopRequestUse, { session, "stop-request": request }, store, unread)),
  ]);
  return sessionState(session, { records, joins, used });
}

/** Adds an entry to the session's record, by the tool call that led to it where there is one. */
export const addToSession = (session: SessionId, entry: SessionEntry["entry"], working: Working, call: ToolCallId | null = null): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call, override: null, entry }));
