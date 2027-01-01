// What a call to stop a background task would stop. The harness takes an id or a name and does not say which it was given, and a shell
// command in the background is stopped by the same call as an agent.
import type { AgentId, SessionId } from "../../core/ids.ts";
import { secondsIn, secondsOf, type Timestamp } from "../../core/time.ts";
import { agentsHeld, isJoined, isOpen } from "./entries.ts";
import type { AgentEntry, JoinedAgentEntry, SessionState, StopRequest } from "./types.ts";

export interface Stop {
  /** As the call gave it. */
  readonly target: string | null;
  readonly session: SessionState;
  /** Every other session of the project whose record could be read. */
  readonly others: readonly SessionState[];
  /** The ids of the background shell commands the harness reported in this session. */
  readonly shellCommands: ReadonlySet<string>;
  readonly now: Timestamp;
}

export type StopTarget =
  | { readonly is: "not-given" }
  /** The orchestrator asked for this stop, so nothing else about its target is asked. */
  | { readonly is: "asked-for"; readonly request: StopRequest }
  | { readonly is: "agent"; readonly entry: JoinedAgentEntry }
  /** Its start is on the list and its id is not. Null where not even its start is. */
  | { readonly is: "agent-without-id"; readonly entry: AgentEntry | null }
  | { readonly is: "several-agents"; readonly name: string; readonly agents: readonly AgentId[] }
  /** The part after the `@` names no session that has an agent of the name. */
  | { readonly is: "wrong-address"; readonly name: string; readonly addresses: readonly string[] }
  | { readonly is: "shell-command" }
  | { readonly is: "unknown" };

/** How long a request stands, and how far ahead of this clock the one that wrote it may have been. */
const STANDS = secondsIn(0, 30, 0);
const AHEAD = secondsIn(0, 1, 0);
function stands({ at }: StopRequest, now: Timestamp): boolean {
  const since = secondsOf(now) - secondsOf(at);
  return since <= STANDS && since >= -AHEAD;
}

const entriesIn = (session: SessionState): readonly AgentEntry[] => [...session.agents.entries.values()];
const hasName = (session: SessionState, name: string): boolean => entriesIn(session).some((entry) => entry.name === name);

/** Addresses the harness gives agents: a name at the session that started it, and two forms of an id. */
const ADDRESS = /@session-|^a[0-9a-f]+$|^a.+-[0-9a-f]{16}$/;
/** A known fault: an agent on no list whose name has this form is taken for a shell command, and its stop goes on. */
const SHELL_COMMAND = /^[bt][a-z0-9]{8}$/;
/** As many letters of a session's id as an address holds. */
const OF_SESSION = 8;
const addressOf = (name: string, session: SessionId): string => `${name}@session-${session.slice(0, OF_SESSION)}`;

export function targetOfStop({ target, session, others, shellCommands, now }: Stop): StopTarget {
  if (target === null || target === "") return { is: "not-given" };
  const split = target.lastIndexOf("@");
  const given = split > 0 ? target.slice(0, split) : target;
  // An agent another session took from this one stays an agent of this list, so that its stop is not taken for a shell command's. What
  // became of it is in the entry that says most of it.
  const own = agentsHeld([session, ...others]).map(({ entry }) => entry).filter(({ agentCall }) => session.agents.entries.has(agentCall));
  const byId = own.filter(isJoined).find(({ joined }) => joined.agent === given);
  const name = byId?.name ?? given;
  const named = own.filter((entry) => entry.name === name);
  const agent = byId ?? named.filter(isJoined).at(-1);

  const onList = byId !== undefined || named.length > 0;
  const isOnNoList = !onList && !others.some((other) => hasName(other, given));
  const ids: readonly (string | undefined)[] = [target, given, agent?.joined.agent];
  const request = session.stopRequests.find((one) => ids.includes(one.agent) && stands(one, now) && (one.listed || (one.used === null && isOnNoList)));
  if (request !== undefined) return { is: "asked-for", request };

  if (!onList && !ADDRESS.test(target)) return { is: shellCommands.has(target) || SHELL_COMMAND.test(target) ? "shell-command" : "unknown" };

  const open = [...new Set(named.filter(isOpen).filter(isJoined).map(({ joined }) => joined.agent))];
  if (byId === undefined && open.length > 1) return { is: "several-agents", name, agents: open };

  if (given !== target) {
    const startedIn = [session, ...others].filter((one) => hasName(one, name)).map((one) => one.session);
    const [, prefix] = /^session-([A-Za-z0-9-]+)$/.exec(target.slice(split + 1)) ?? [];
    if (prefix === undefined || !startedIn.some((one) => one.startsWith(prefix))) return { is: "wrong-address", name, addresses: startedIn.map((one) => addressOf(name, one)) };
  }
  return agent === undefined ? { is: "agent-without-id", entry: named.at(-1) ?? null } : { is: "agent", entry: agent };
}
