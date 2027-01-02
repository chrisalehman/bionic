// What a session's entries add up to. It is worked out again each time it is asked for and kept nowhere.
import type { Id, SessionId, ToolCallId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import type { AgentJoin } from "../../formats/claims/agent-join.ts";
import type { StopRequestUse } from "../../formats/claims/stop-request-use.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import { entriesOfKind } from "../run/entries.ts";
import type { EntryOf } from "../run/types.ts";
import type { ActiveSession, AgentEntry, SessionState } from "./types.ts";

/** What was read of the store for it. A record that could not be read is not among them: that is said by whoever read it. */
export interface KeptOfSessions {
  /** Each session's entries, in the order of its record. */
  readonly records: ReadonlyMap<SessionId, readonly SessionEntry[]>;
  /** By the call that started the agent. */
  readonly joins: ReadonlyMap<ToolCallId, AgentJoin>;
  readonly used: ReadonlyMap<Id<"stop-request">, StopRequestUse>;
}

/** The sessions whose records are needed for this session's state and are not there yet. An agent that was taken over has its entry in the record of the session that started it. */
export function recordsToRead(session: SessionId, records: KeptOfSessions["records"]): readonly SessionId[] {
  const met = new Set([session]);
  // A set gives out what is added to it while it is gone through, and holds each once, so a round of sessions ends.
  for (const one of met) for (const { from } of entriesOfKind(records.get(one) ?? [], "agent-adopted")) met.add(from);
  return [...met].filter((one) => !records.has(one));
}

/** The calls that started the agents the session started or took over, in the order of its record. Each agent's join is kept under its call. */
export const agentCallsOf = (record: readonly SessionEntry[]): readonly ToolCallId[] =>
  record.flatMap(({ entry }) => (entry.kind === "agent-started" || entry.kind === "agent-adopted" ? [entry.agentCall] : []));

/** The stops the session's orchestrator asked for, in the order of its record. The use of each is kept under its request. */
export const stopRequestsOf = (record: readonly SessionEntry[]): readonly EntryOf<SessionEntry, "stop-requested">[] => entriesOfKind(record, "stop-requested");

/**
 * The entries of all records in the order of time. Within a record its own order holds, also where the clock went back. In one second
 * the record of the session that is asked about comes last: what it says of an agent it took over follows what was said before.
 */
function inOrder(session: SessionId, records: KeptOfSessions["records"]): readonly SessionEntry[] {
  const others = [...records].filter(([one]) => one !== session);
  const timed = [...others, [session, records.get(session) ?? []] as const].flatMap(([, record]) => {
    let latest = "";
    return record.map((entry) => {
      latest = entry.at > latest ? entry.at : latest;
      return { entry, latest };
    });
  });
  return timed.toSorted((one, other) => byBytes(one.latest, other.latest)).map(({ entry }) => entry);
}

/** An agent's entry after one more entry about it. Only a message opens it again once it is closed. */
function after(one: AgentEntry, { at, session, entry }: SessionEntry): AgentEntry {
  switch (entry.kind) {
    case "agent-entry-closed": return entry.how === "not-started" ? one : { ...one, state: { is: entry.how, at } };
    case "agent-entry-opened-again": return { ...one, state: { is: one.joined === null ? "starting" : "working" } };
    case "agent-time-extended": return { ...one, moreTime: [...one.moreTime, { at, agentCall: entry.agentCall, minutes: entry.minutes, reason: entry.reason }] };
    case "agent-files-added": return { ...one, moreFiles: [...one.moreFiles, { at, agentCall: entry.agentCall, files: entry.files, reason: entry.reason }] };
    case "agent-adopted": return { ...one, takenOver: [...one.takenOver, { at, by: session, agentCall: entry.agentCall, from: entry.from, reason: entry.reason }] };
    default: return one;
  }
}

/**
 * The agents the session started or took over, in the order of its record. One whose start is in no record that was read has no entry, so
 * it is given nothing. An entry whose start was refused after it was made is no agent's, and nothing that is asked of the agents meets it.
 */
function entriesOf(session: SessionId, { records, joins }: KeptOfSessions): ReadonlyMap<ToolCallId, AgentEntry> {
  const all = inOrder(session, records);
  const entries = new Map<ToolCallId, AgentEntry>();
  const notStarted = new Set(entriesOfKind(all, "agent-entry-closed").filter(({ how }) => how === "not-started").map(({ agentCall }) => agentCall));
  for (const start of entriesOfKind(all, "agent-started")) {
    const join = joins.get(start.agentCall);
    // A second start under one call is the same start, reported again.
    if (!entries.has(start.agentCall) && !notStarted.has(start.agentCall)) {
      entries.set(start.agentCall, {
        ...start, joined: join === undefined ? null : { agent: join.agent, at: join.at }, state: { is: join === undefined ? "starting" : "working" },
        moreTime: [], moreFiles: [], takenOver: [],
      });
    }
  }
  for (const told of all) {
    const one = "agentCall" in told.entry ? entries.get(told.entry.agentCall) : undefined;
    if (one !== undefined) entries.set(one.agentCall, after(one, told));
  }
  return new Map(agentCallsOf(records.get(session) ?? []).flatMap((call) => {
    const one = entries.get(call);
    return one === undefined ? [] : [[call, one] as const];
  }));
}

/**
 * The state of a session. An agent has one entry, whichever session works with it: so what another session's record says of it counts,
 * as far as that record was read.
 */
export function sessionState(session: SessionId, kept: KeptOfSessions): SessionState {
  const record = kept.records.get(session) ?? [];
  const [activated] = entriesOfKind(record, "session-activated");
  const closedQuestions = new Set(entriesOfKind(record, "open-question-closed").map(({ question }) => question));
  const reportedFailing = entriesOfKind(record, "failing-command-reported");
  const started = entriesOfKind(record, "turn-started").at(-1)?.turn ?? null;
  const isOver = entriesOfKind(record, "turn-ended").some(({ turn }) => turn === started);
  // Another core knows its own agents' starts, so what an earlier one could not tell apart ends with it.
  const sinceCore = record.slice(record.findLastIndex(({ entry }) => entry.kind === "core-started") + 1);
  return {
    session,
    activated: activated ?? null,
    plan: entriesOfKind(record, "session-plan-set").at(-1) ?? null,
    turn: isOver ? null : started,
    endedTurn: isOver ? started : null,
    agents: {
      entries: entriesOf(session, kept),
      notToldApart: entriesOfKind(record, "agents-not-told-apart"),
      startedWithoutId: entriesOfKind(sinceCore, "agent-started-without-id").at(0) ?? null,
    },
    stopRequests: stopRequestsOf(record).map((one) => ({ ...one, used: kept.used.get(one.request) ?? null })),
    questions: entriesOfKind(record, "open-question-asked").filter(({ question }) => !closedQuestions.has(question)),
    failureShown: entriesOfKind(record, "failure-shown").at(-1) ?? null,
    failingCommandReported: reportedFailing.at(-1) ?? null,
    failingCommandsUnreported: entriesOfKind(record, "failing-command-intended").map(({ shellCall }) => shellCall).filter((call) => !reportedFailing.some(({ shellCall }) => shellCall === call)),
  };
}

/** Whether bionic's rules hold in the session. In any other it decides nothing. */
export const isActive = (session: SessionState): session is ActiveSession => session.activated !== null;

export const MAIN_SKILL = "canonical-sdlc";
/** What a person types to call it: by its plugin's name and its own, or by its own alone. */
export const MAIN_SKILL_TYPED: readonly string[] = [`/bionic:${MAIN_SKILL}`, `/${MAIN_SKILL}`];
/** Whether a page is bionic's main skill, whose use makes a session active. Its name alone says so, whichever way it was called: what is read for the main skill is never read for another page. */
export const isMainSkill = (page: string): boolean => MAIN_SKILL_TYPED.includes(page.startsWith("/") ? page : `/${page}`);
