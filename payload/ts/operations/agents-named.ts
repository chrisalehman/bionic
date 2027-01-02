// Which agent an argument of a tool means, and which agents a session holds.
import type { SessionId } from "../core/ids.ts";
import { agentName, agentsHeld, isOpen } from "../domain/agents/entries.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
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

export interface Holding {
  readonly session: SessionState;
  /** Those no other session took over from it, in the order of its record. */
  readonly agents: readonly AgentEntry[];
}
/** The agents a session holds. A record of another session that cannot be read takes none of them from it. */
export async function agentsHeldBy(id: SessionId, store: Store): Promise<Holding> {
  const [session, others] = await Promise.all([sessionOf(id, store), otherSessionsOf(id, store)]);
  return { session, agents: agentsHeld([session, ...others]).filter(({ holder }) => holder === id).map(({ entry }) => entry) };
}
