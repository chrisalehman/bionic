// The rules on stopping an agent: the stop itself, a request for one, and that an agent is gone. The harness does the stopping, so a stop is
// asked for, then made by the harness, and then confirmed.
import { chooses, refuses } from "../../core/rule.ts";
import type { ChangeResult } from "../../formats/change.ts";
import { agentsHeld, isJoined, isOpen } from "./entries.ts";
import { notKept } from "./not-kept.ts";
import { isReadOnly } from "./roles.ts";
import type { StopTarget } from "./stop-target.ts";
import type { AgentEntry, Delivery, Liveness, SessionState } from "./types.ts";

// ---- the stop

interface ToStop {
  /** As the call gave it. */
  readonly target: string | null;
  readonly found: StopTarget;
}
type Given = { readonly target: string };

export const noStopWithoutTarget = refuses({
  name: "no-stop-without-target",
  decides: "A stop names what is to be stopped.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ target, found }: ToStop): Given | null => (found.is === "not-given" ? { target: target ?? "" } : null),
});
export const noStopOfUnknownTarget = refuses({
  name: "no-stop-of-unknown-target",
  decides: "What is on no agent list of the session, is no shell command in the background and was not asked to stop is not stopped, since nobody knows what it is.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ target, found }: ToStop): Given | null => (found.is === "unknown" ? { target: target ?? "" } : null),
});
type Several = { readonly name: string; readonly agents: readonly string[] };
export const noStopOfSeveralAgents = refuses({
  name: "no-stop-of-several-agents",
  decides: "A name that more than one agent at work has stops none of them; an id names one.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ found }: ToStop): Several | null => (found.is === "several-agents" ? { name: found.name, agents: found.agents } : null),
});
type Address = { readonly target: string; readonly name: string; readonly addresses: readonly string[] };
export const noStopAtWrongAddress = refuses({
  name: "no-stop-at-wrong-address",
  decides: "An agent named with a session is stopped only where that session has an agent of the name.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ target, found }: ToStop): Address | null => (found.is === "wrong-address" ? { target: target ?? "", name: found.name, addresses: found.addresses } : null),
});
export const noStopOfAgentWithoutId = refuses({
  name: "no-stop-of-agent-without-id",
  decides: "An agent whose id is not known is not stopped, since nobody can see what it did, unless its entry is closed or its work is done.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ target, found, delivery }: ToStop & { readonly delivery: Delivery | null }): Given | null => {
    if (found.is !== "agent-without-id") return null;
    const isClosed = found.entry !== null && !isOpen(found.entry);
    // A brief with no artifact leaves nothing that would show the work is done.
    const isDone = delivery?.is === "waived" || (delivery?.is === "delivered" && delivery.artifact !== null);
    return isClosed || isDone ? null : { target: target ?? "" };
  },
});
type NotRecorded = { readonly target: string; readonly why: string };
export const noStopWithoutUseOfItsRequest = refuses({
  name: "no-stop-without-use-of-its-request",
  decides: "An agent on no list is stopped only once the request for it is recorded as used: one request lets one stop go on.",
  appliesTo: "task-stop", override: "never", measuredAfresh: [],
  decide: ({ target, kept }: { readonly target: string; readonly kept: ChangeResult }): NotRecorded | null => {
    const why = notKept(kept);
    return why === null ? null : { target, why };
  },
});

// ---- what is seen of an agent, and the request

interface OfList {
  /** The agent as the call gave it. */
  readonly given: string;
  readonly entry: AgentEntry | null;
}
type OfAgent = { readonly agent: string };
export const noObservationWithoutId = refuses({
  name: "no-observation-without-id",
  decides: "What an agent does is looked up by its id, so nothing is said of one whose id is not known.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, entry }: OfList): OfAgent | null => (entry !== null && isJoined(entry) ? null : { agent: given }),
});

interface NotListed {
  readonly given: string;
  readonly session: SessionState;
  /** Every other session of the project whose record could be read. */
  readonly others: readonly SessionState[];
}
type Listed = { readonly agent: string; readonly sessions: readonly string[]; readonly ofThisSession: boolean };
export const noUnlistedStopOfListedAgent = refuses({
  name: "no-unlisted-stop-of-listed-agent",
  decides: "An agent on the agent list of any session of the project is stopped as one that is listed, by the session that holds it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, session, others }: NotListed): Listed | null => {
    const holders = agentsHeld([session, ...others]).filter(({ entry }) => entry.name === given || entry.joined?.agent === given).map(({ holder }) => holder);
    if (holders.includes(session.session)) return { agent: given, sessions: [session.session], ofThisSession: true };
    const sessions = [...new Set(holders)];
    return sessions.length === 0 ? null : { agent: given, sessions, ofThisSession: false };
  },
});
interface Seen {
  readonly given: string;
  /** Whether it runs, by what the harness last said of the agents that do. */
  readonly running: Liveness;
}
export const noUnlistedStopUnseen = refuses({
  name: "no-unlisted-stop-unseen",
  decides: "The stop of an agent on no list is recorded only where it can be seen whether the agent runs.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, running }: Seen): OfAgent | null => (running === "unknown" ? { agent: given } : null),
});
export const noUnlistedStopOfAbsentAgent = refuses({
  name: "no-unlisted-stop-of-absent-agent",
  decides: "The stop of an agent on no list is recorded only where the agent runs.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, running }: Seen): OfAgent | null => (running === "dead" ? { agent: given } : null),
});

// ---- that the agent is gone

interface Gone extends Seen {
  /** Its task's work has landed, so nothing it may still do counts. */
  readonly hasLanded: boolean;
  /** The harness reported that it was stopped. */
  readonly wasStopped: boolean;
}
export const noStopConfirmedUnseen = refuses({
  name: "no-stop-confirmed-unseen",
  decides: "An agent is recorded as stopped only where its stop was reported, its work has landed or it can be seen that it runs no more.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, hasLanded, wasStopped, running }: Gone): OfAgent | null => (!hasLanded && !wasStopped && running === "unknown" ? { agent: given } : null),
});
export const noStopConfirmedWhileRunning = refuses({
  name: "no-stop-confirmed-while-running",
  decides: "An agent that runs is not recorded as stopped.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, hasLanded, wasStopped, running }: Gone): OfAgent | null => (!hasLanded && !wasStopped && running === "alive" ? { agent: given } : null),
});
interface ItsProcess extends Pick<Gone, "given" | "hasLanded"> {
  readonly delivery: Delivery;
  /** The process its brief says it waits for, by the words of its command, and whether it lives. Null where the brief names none. */
  readonly process: { readonly words: string; readonly is: Liveness } | null;
}
type WithProcess = { readonly agent: string; readonly process: string };
export const noStopConfirmedWithItsProcess = refuses({
  name: "no-stop-confirmed-with-its-process",
  decides: "An agent with work outstanding is not recorded as stopped while the process it waited for lives.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, hasLanded, delivery, process }: ItsProcess): WithProcess | null =>
    (hasLanded || delivery.is !== "at-work" || process?.is !== "alive" ? null : { agent: given, process: process.words }),
});

interface Done {
  readonly entry: AgentEntry;
  readonly delivery: Delivery;
  readonly hasLanded: boolean;
}
type StandDown =
  | { readonly may: "stop"; readonly because: "closed" | "landed" | "waived" | "read" }
  | { readonly may: "stay"; readonly because: "waits-for-answer" | "at-work" | "owed" | "not-landed" | "no-artifact" };
/** The artifact of a writing agent is not its work: the work is on its branch until that lands. */
function standDown({ entry, delivery, hasLanded }: Done): StandDown {
  if (delivery.is === "waits-for-answer") return { may: "stay", because: delivery.is };
  if (!isOpen(entry)) return { may: "stop", because: "closed" };
  if (hasLanded) return { may: "stop", because: "landed" };
  if (delivery.is === "waived") return { may: "stop", because: "waived" };
  if (delivery.is !== "delivered") return { may: "stay", because: delivery.is };
  if (delivery.artifact === null) return { may: "stay", because: "no-artifact" };
  return isReadOnly(entry.role) ? { may: "stop", because: "read" } : { may: "stay", because: "not-landed" };
}
export const doneAgentsStandDown = chooses({
  name: "done-agents-stand-down",
  decides: "An agent may be stopped once its entry is closed, its task has landed, its brief asked for no artifact, or it is read-only and has delivered; never while a message waits for its answer.",
  appliesTo: "tool", decide: standDown,
});

export const stopRules = [
  noStopWithoutTarget, noStopOfUnknownTarget, noStopOfSeveralAgents, noStopAtWrongAddress, noStopOfAgentWithoutId, noStopWithoutUseOfItsRequest,
  noObservationWithoutId, noUnlistedStopOfListedAgent, noUnlistedStopUnseen, noUnlistedStopOfAbsentAgent,
  noStopConfirmedUnseen, noStopConfirmedWhileRunning, noStopConfirmedWithItsProcess, doneAgentsStandDown,
] as const;
