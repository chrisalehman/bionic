// What is asked of the agent list: whether an entry is open, whose entry an agent's is, and which agent a message reaches.
import type { AgentId, RunName, SessionId, ToolCallId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import type { AgentEntry, JoinedAgentEntry, SessionState } from "./types.ts";

/** Nothing but a close ends an entry: an agent that has gone quiet, or whose turn has ended, still has its name and its task. */
export const isOpen = ({ state }: AgentEntry): boolean => state.is === "starting" || state.is === "working";
/** The name it was started with. One that was given none is known by the call that started it. */
export const agentName = ({ name, agentCall }: Pick<AgentEntry, "name" | "agentCall">): string => name ?? agentCall;

export const isJoined = (entry: AgentEntry): entry is JoinedAgentEntry => entry.joined !== null;

/** The entry an agent is joined to. Null for one whose start is on no list, which no rule takes for an agent with a task. */
export const entryOfAgent = (agent: AgentId, entries: Iterable<AgentEntry>): JoinedAgentEntry | null => [...entries].filter(isJoined).find(({ joined }) => joined.agent === agent) ?? null;

/**
 * The agent of a run that a message reaches, for the admission of the message and for nothing else: a name grants nothing. The
 * recipient is an agent's id or a name, and the call does not say which, so an id goes first. Where several have held a name, the
 * harness hands the message to the one that took it last. Either may have the harness's own reference after it, as `digger [3fa9c1]`
 * has. Null where the recipient is no joined agent of the run.
 */
export function agentOfMessage(recipient: string, run: RunName | null, entries: Iterable<AgentEntry>): JoinedAgentEntry | null {
  const joined = [...entries].filter(isJoined).filter((entry) => entry.run === run);
  const reached = (as: string): JoinedAgentEntry | undefined =>
    joined.find((entry) => entry.joined.agent === as)
    // Two that joined in one second stand in the order of their starts.
    ?? joined.filter(({ name }) => name === as).toSorted((one, other) => byBytes(one.joined.at, other.joined.at)).at(-1);
  return reached(recipient) ?? reached(recipient.replace(/ \[.*$/s, "")) ?? null;
}

/** The files an agent was given beside those of its brief, each once. */
export const filesAdded = ({ moreFiles }: AgentEntry): readonly string[] => [...new Set(moreFiles.flatMap(({ files }) => files))];
/** Every file an agent may write, each once: those of its brief and those it was given beside them. */
export const filesHeld = (entry: AgentEntry, briefed: readonly string[]): readonly string[] => [...new Set([...briefed, ...filesAdded(entry)])];

/** An agent, by the entry that says most of it, and the one session that holds it. */
export interface HeldAgent {
  readonly entry: AgentEntry;
  readonly holder: SessionId;
}
/**
 * Orders two entries of one agent, the one of the session that took it over last behind the other. A takeover names the session it was
 * from, so the record of the one that took the agent last leads to every takeover before, and no other entry holds more of them. Two
 * sessions that took it before either read the other's record hold as many, and then the time of the last takeover decides, and in one
 * second the session's id, so that each of them names the same holder.
 */
function inOrderOfTakeover(one: HeldAgent, other: HeldAgent): number {
  const [takeovers, others] = [one.entry.takenOver, other.entry.takenOver];
  if (takeovers.length !== others.length) return takeovers.length - others.length;
  const byTime = byBytes(takeovers.at(-1)?.at ?? "", others.at(-1)?.at ?? "");
  return byTime === 0 ? byBytes(one.holder, other.holder) : byTime;
}
/**
 * Each agent of the sessions once, and who holds it: the session that took it over last, or the one that started it. To have an entry of
 * an agent is not to hold it, for every session that ever had the agent keeps one. A session that no longer holds an agent may not know
 * it, since its own record leads to no session that took the agent from it.
 */
export function agentsHeld(sessions: readonly SessionState[]): readonly HeldAgent[] {
  const all = sessions.flatMap(({ session, agents }) => [...agents.entries.values()].map((entry): HeldAgent => ({ entry, holder: entry.takenOver.at(-1)?.by ?? session })));
  return [...Map.groupBy(all, ({ entry }) => entry.agentCall).values()]
    .map((same) => same.reduce((latest, one) => (inOrderOfTakeover(one, latest) > 0 ? one : latest)));
}

/** The agents other sessions hold that are still wanted, also one they took from this session. */
export const leftByOthers = (session: SessionState, others: readonly SessionState[], isWanted: (entry: AgentEntry) => boolean): readonly HeldAgent[] =>
  agentsHeld([session, ...others]).filter(({ entry, holder }) => holder !== session.session && isWanted(entry));

/**
 * A session as its record had it before one start was added. Two starts that were asked about at one moment see each other's entries, and
 * by the order of the record alone both say which of them came first.
 */
export function beforeTheStart(agentCall: ToolCallId, session: SessionState): SessionState {
  const entries = [...session.agents.entries];
  const place = entries.findIndex(([call]) => call === agentCall);
  if (place < 0) throw new Error(`the record of the session holds no start under ${agentCall}`);
  return { ...session, agents: { ...session.agents, entries: new Map(entries.slice(0, place)) } };
}
