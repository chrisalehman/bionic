// The rules on slots: whether a request is let in, what ends a slot or a reservation, and which holders are asked after. What ends one
// is given as the entries to add to the record. An end that stands twice in it changes nothing, so two readers may add the same.
import type { AgentId, ProcessIdentity, ToolCallId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { secondsBetween, type Timestamp } from "../../core/time.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import { entryOfAgent } from "../agents/entries.ts";
import type { AgentEntry, JoinedAgentEntry } from "../agents/types.ts";
import { FIGURE_SECONDS } from "./capacity.ts";
import { agentOf, atItsPlace, isOfAgent, slotsOf } from "./slots.ts";
import type { Slot, SlotHolder, SlotRequest } from "./types.ts";

/** What is asked of the record. */
interface OfRecord {
  /** In the record's own order. */
  readonly entries: readonly AdmissionEntry[];
}
type SlotEnd = Extract<AdmissionEntry["entry"], { readonly kind: "slot-given-back" | "reservation-lapsed" | "holder-dead" }>;
const ended = <Kind extends SlotEnd["kind"]>(kind: Kind, slots: readonly Slot[]) => slots.map(({ request: { request } }) => ({ kind, request }));

// ---- a request

interface OfRequest extends OfRecord {
  readonly request: SlotRequest["request"];
}
export const requestAtItsPlace = chooses({
  name: "request-let-in-at-its-place",
  decides: "A request is let in where the cores it is promised fit into the room it was decided on, less what is promised to every request before it that has not ended; the first of all needs only some room.",
  appliesTo: "tool",
  decide: ({ entries, request }: OfRequest) => atItsPlace(entries, request),
});

interface AgentWork extends OfRequest {
  /** No other agent that writes is at work in its run. Then it is not held back, or a busy machine would stop the run. */
  readonly lone: boolean;
}
type NoRoom = { readonly why: "no-room" | "not-measured" | "over"; readonly cores: number; readonly free: number; readonly inUse: number; readonly capacity: number; readonly promised: number };
function noRoom({ entries, request, lone }: AgentWork): NoRoom | null {
  const place = atItsPlace(entries, request);
  switch (place.answer) {
    case "let-in": case "held-already": return null;
    case "over": return { why: "over", cores: 0, free: 0, inUse: 0, capacity: 0, promised: 0 };
    case "not-measured": return lone ? null : { why: "not-measured", cores: place.cores, free: 0, inUse: 0, capacity: 0, promised: place.promised };
    case "no-room": return lone ? null : { why: "no-room", cores: place.cores, free: place.free, ...place.room, promised: place.promised };
  }
}
export const noAgentWorkWithoutRoom = refuses({
  name: "no-agent-work-without-room",
  decides: "No agent is set to work, by its start or by a message after it ended, where its request is not let in at its place; the one writing agent of a run always is.",
  // What is missing is room and no one's leave, and it comes back by itself.
  appliesTo: "agent-start", override: "never", measuredAfresh: ["why", "cores", "free", "inUse", "capacity", "promised"],
  decide: noRoom,
});
export const agentWorkGivesItsRequestBack = chooses({
  name: "agent-work-gives-its-request-back",
  decides: "The request of an agent that is not set to work is given back at once, and so is that of a message to an agent that holds its slot already.",
  appliesTo: "agent-start",
  decide: (work: AgentWork): readonly SlotEnd[] => {
    const { answer } = atItsPlace(work.entries, work.request);
    const isBack = answer === "held-already" || (answer !== "over" && noRoom(work) !== null);
    return isBack ? [{ kind: "slot-given-back", request: work.request }] : [];
  },
});

interface MessageToAgent extends OfRecord {
  /** The agent of the run the message reaches. Null where it reaches none that the run has joined. */
  readonly recipient: JoinedAgentEntry | null;
}
export const messageTakesASlot = chooses({
  name: "message-takes-a-slot",
  decides: "A message to an agent of the run that holds no slot asks for one under that agent's id; one to an agent that holds its slot, or to nobody the run knows, takes nothing.",
  appliesTo: "agent-start",
  decide: ({ entries, recipient }: MessageToAgent): AgentId | null => (recipient === null || slotsOf(entries).some((slot) => isOfAgent(slot, recipient)) ? null : recipient.joined.agent),
});

// ---- an agent that started

interface StartOfAgent extends OfRecord {
  readonly call: ToolCallId;
  readonly agent: AgentId;
  /** An agent that is waited for has ended by the time its call is reported, so nobody would give back a slot it took then. */
  readonly inBackground: boolean;
}
export const startJoinsItsReservation = chooses({
  name: "start-joins-its-reservation",
  decides: "The reservation of an agent's start becomes that agent's slot once it is known which agent the call started, unless it has ended; an agent that was waited for takes none.",
  appliesTo: "tool-call-ended",
  decide({ entries, call, agent, inBackground }: StartOfAgent): Extract<AdmissionEntry["entry"], { readonly kind: "reservation-joined" }> | null {
    const own = slotsOf(entries).find(({ is, request: { work } }) => is === "reserved" && work.kind === "agent-start" && work.call === call);
    return own === undefined || !inBackground ? null : { kind: "reservation-joined", request: own.request.request, agent };
  },
});

// ---- the end of a slot

interface EndOfWork extends OfRecord {
  readonly ended: { readonly agent: AgentId } | { readonly command: ToolCallId };
}
export const slotsGivenBackAtTheEnd = chooses({
  name: "slots-given-back-at-the-end-of-their-work",
  decides: "A slot is given back when its agent has ended, and the reservation of a heavy command when the command has.",
  appliesTo: "tool",
  decide: ({ entries, ended: over }: EndOfWork): readonly SlotEnd[] =>
    ended("slot-given-back", slotsOf(entries).filter((slot) => ("agent" in over ? agentOf(slot) === over.agent : slot.request.work.kind === "heavy-command" && slot.request.work.call === over.command))),
});

interface ClosedAgents extends OfRecord {
  /** Every agent of the sessions that were read, each by the entry that says most of it. */
  readonly agents: readonly AgentEntry[];
}
/** A message opens a closed entry again, but only once it was let in, so a close before the message is not the end of its slot. */
function isClosedSince({ request }: Slot, { state }: AgentEntry): boolean {
  return "at" in state && (request.work.kind === "agent-start" || state.at > request.at);
}
export const slotsOfClosedAgentsGivenBack = chooses({
  name: "slots-of-closed-agents-given-back",
  decides: "A slot whose agent's entry on the agent list is closed is given back, though the agent's end was never reported; one whose entry is open stays, however quiet the agent is.",
  appliesTo: "monitor",
  decide: ({ entries, agents }: ClosedAgents): readonly SlotEnd[] => ended("slot-given-back", slotsOf(entries).filter((slot) => {
    const agent = agentOf(slot);
    const entry = agent === null ? null : entryOfAgent(agent, agents);
    return entry !== null && isClosedSince(slot, entry);
  })),
});

/**
 * How long a reservation stands. Room is given on a figure that may be so old, a measuring takes 2 seconds, and a program shows in it
 * whole once it has run for 3: so after this time the cores in use tell of the work, and it is counted there.
 */
export const RESERVATION_SECONDS = FIGURE_SECONDS + 2 + 3;
export const reservationsLapse = chooses({
  name: "reservations-lapse",
  decides: "A reservation that no agent joined within its life has lapsed, and so has one of a heavy command after the same time from when it last saw the room: from then on the cores in use tell of it.",
  appliesTo: "tool",
  decide: ({ entries, now }: OfRecord & { readonly now: Timestamp }): readonly SlotEnd[] =>
    ended("reservation-lapsed", slotsOf(entries).filter((slot) => slot.is === "reserved" && secondsBetween(slot.seenAt, now) > RESERVATION_SECONDS)),
});

// ---- the processes that hold slots

const isSame = (one: ProcessIdentity, other: ProcessIdentity): boolean => one.pid === other.pid && one.startedAt === other.startedAt;
export const holdersAskedAfter = chooses({
  name: "holders-asked-after",
  decides: "The system is asked only about the processes that hold a slot or a reservation now, each once, and never again about one that is noted as dead.",
  appliesTo: "tool",
  decide: ({ entries }: OfRecord): readonly ProcessIdentity[] => {
    const holders = slotsOf(entries).map(({ request }) => request.harness);
    return holders.filter((holder, place) => holders.findIndex((one) => isSame(one, holder)) === place);
  },
});
export const deadHoldersNoted = chooses({
  name: "dead-holders-noted",
  decides: "Each slot and each reservation of a process that is dead is noted so, once, and holds nothing from then on; a process nobody could ask about counts as alive.",
  appliesTo: "tool",
  decide: ({ entries, holders }: OfRecord & { readonly holders: readonly SlotHolder[] }): readonly SlotEnd[] =>
    ended("holder-dead", slotsOf(entries).filter(({ request }) => holders.some(({ harness, alive }) => alive === "dead" && isSame(harness, request.harness)))),
});

export const slotRules = [
  requestAtItsPlace, noAgentWorkWithoutRoom, agentWorkGivesItsRequestBack, messageTakesASlot,
  startJoinsItsReservation,
  slotsGivenBackAtTheEnd, slotsOfClosedAgentsGivenBack, reservationsLapse, holdersAskedAfter, deadHoldersNoted,
] as const;
