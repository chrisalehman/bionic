// What is asked of the agent list: whether an entry is open, whose entry an agent's is, and which agent a message reaches.
import type { AgentId, RunName, SessionId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import type { AgentEntry, JoinedAgentEntry, SessionState } from "./types.ts";

/** Nothing but a close ends an entry: an agent that has gone quiet, or whose turn has ended, still has its name and its task. */
export const isOpen = ({ state }: AgentEntry): boolean => state.is === "starting" || state.is === "working";

const isJoined = (entry: AgentEntry): entry is JoinedAgentEntry => entry.joined !== null;

/** The entry an agent is joined to. Null for one whose start is on no list, which no rule takes for an agent with a task. */
export const entryOfAgent = (agent: AgentId, entries: Iterable<AgentEntry>): JoinedAgentEntry | null => [...entries].filter(isJoined).find(({ joined }) => joined.agent === agent) ?? null;

/**
 * The agent of a run that a message reaches, for the admission of the message and for nothing else: a name grants nothing. The
 * recipient is an agent's id or a name, and the call does not say which, so an id goes first. Where several have held a name, the
 * harness hands the message to the one that took it last. Null where the recipient is no joined agent of the run.
 */
export function agentOfMessage(recipient: string, run: RunName | null, entries: Iterable<AgentEntry>): JoinedAgentEntry | null {
  const joined = [...entries].filter(isJoined).filter((entry) => entry.run === run);
  const named = joined.filter(({ name }) => name === recipient);
  // Two that joined in one second stand in the order of their starts.
  return joined.find((entry) => entry.joined.agent === recipient) ?? named.toSorted((one, other) => byBytes(one.joined.at, other.joined.at)).at(-1) ?? null;
}

/** The files an agent was given beside those of its brief, each once. */
export const filesAdded = ({ moreFiles }: AgentEntry): readonly string[] => [...new Set(moreFiles.flatMap(({ files }) => files))];

/** An agent of another session, and the session it is to be taken from. */
export interface LeftAgent {
  readonly entry: AgentEntry;
  readonly from: SessionId;
}
/** The agents other sessions have that are still wanted, each once, without those this session has already. */
export function leftByOthers(session: SessionState, others: readonly SessionState[], isWanted: (entry: AgentEntry) => boolean): readonly LeftAgent[] {
  const found = others.flatMap((other) => [...other.agents.entries.values()].map((entry): LeftAgent => ({ entry, from: other.session })))
    .filter(({ entry }) => !session.agents.entries.has(entry.agentCall));
  // Two sessions have an agent that one took from the other. It is the later's, whose record leads back to the earlier: what became of the
  // agent is asked of that one, since the earlier's entry may have been made without it.
  return [...Map.groupBy(found, ({ entry }) => entry.agentCall).values()].flatMap((same) => {
    const passedOn = new Set(same.flatMap(({ entry }) => entry.takenOver.map(({ from }) => from)));
    // Where they took it from each other in turn, either record leads to the other.
    return same.find(({ from }) => !passedOn.has(from)) ?? same[0] ?? [];
  }).filter(({ entry }) => isWanted(entry));
}
