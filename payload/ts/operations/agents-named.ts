// Which agent an argument of a tool means, and which agents a session holds or a run has.
import type { RunName, SessionId } from "../core/ids.ts";
import { agentName, agentsHeld, isOpen } from "../domain/agents/entries.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import type { Store } from "../system/store.ts";
import { otherSessionsOf, sessionOf } from "./sessions.ts";

/**
 * The agent of these that is meant, by its id or by the name it was started with. A name may have been given again after the agent that had
 * it ended, so an open entry goes before a closed one, and of several the last. Null where none of them is meant.
 */
export function agentNamed(given: string, agents: readonly AgentEntry[]): AgentEntry | null {
  const named = agents.filter((entry) => agentName(entry) === given);
  return agents.find(({ joined }) => joined?.agent === given) ?? named.findLast(isOpen) ?? named.at(-1) ?? null;
}

export interface AllSessions {
  readonly session: SessionState;
  readonly others: readonly SessionState[];
  /** Those of the others of which not every entry could be read. An agent of theirs may be missing. */
  readonly notRead: ReadonlySet<SessionId>;
}
/** A session with every other one of its project. It throws where the session's own record cannot be read. */
export async function allSessions(id: SessionId, store: Store): Promise<AllSessions> {
  const notRead = new Set<SessionId>();
  const [session, others] = await Promise.all([sessionOf(id, store), otherSessionsOf(id, store, (one) => notRead.add(one))]);
  return { session, others, notRead };
}

export interface Holding extends Pick<AllSessions, "notRead"> {
  readonly session: SessionState;
  /** Those no other session took over from it, in the order of its record. */
  readonly agents: readonly AgentEntry[];
}
/** The agents a session holds. A record of another session that cannot be read takes none of them from it, so one of those may have any of them. */
export async function agentsHeldBy(id: SessionId, store: Store): Promise<Holding> {
  const { session, others, notRead } = await allSessions(id, store);
  return { session, notRead, agents: agentsHeld([session, ...others]).filter(({ holder }) => holder === id).map(({ entry }) => entry) };
}

export interface AgentsOfRun extends Pick<AllSessions, "notRead"> {
  readonly agents: readonly AgentEntry[];
}
/** The agents that were started for a run, each once, whichever session holds it. It is asked in a session, whose own record must be whole. */
export async function agentsOfRun(run: RunName, asking: SessionId, store: Store): Promise<AgentsOfRun> {
  const { session, others, notRead } = await allSessions(asking, store);
  return { agents: agentsHeld([session, ...others]).map(({ entry }) => entry).filter((entry) => entry.run === run), notRead };
}

/** What is said of the sessions of which not every entry could be read, and nothing where each was. */
export const notReadTold = (sessions: ReadonlySet<SessionId>): readonly DeclaredMessage[] => (sessions.size === 0 ? [] : [{ message: "agents-not-read", facts: { sessions: [...sessions] } }]);
