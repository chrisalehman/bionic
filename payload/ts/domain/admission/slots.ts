// What the entries of admission control's record add up to: the slots there are, and where a request stands among them. It is asked of
// the entries alone and of their order, so every session on the machine gets the same answer.
import type { AgentId, RunName } from "../../core/ids.ts";
import { sum } from "../../core/numbers.ts";
import { secondsBetween, type Timestamp } from "../../core/time.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import { isOpen } from "../agents/entries.ts";
import { isReadOnly } from "../agents/roles.ts";
import type { AgentEntry, JoinedAgentEntry } from "../agents/types.ts";
import { entriesOfKind } from "../run/entries.ts";
import { counted, freeCores, type MachineNow, type WritingAgentsAsked } from "./capacity.ts";
import type { Slot, SlotRequest } from "./types.ts";

/**
 * The slots and reservations not yet ended, in the order of their requests. Only the first of two ends counts, and of a join and a lapse
 * the first too. A request holds its cores from its entry on, for the one that made it may not yet know whether it is let in.
 */
export function slotsOf(entries: readonly AdmissionEntry[]): readonly Slot[] {
  const asked = new Set<SlotRequest["request"]>();
  const slots = new Map<SlotRequest["request"], Slot>();
  for (const { at, entry } of entries) {
    const slot = slots.get(entry.request);
    switch (entry.kind) {
      case "slot-requested": {
        if (asked.has(entry.request)) break;
        asked.add(entry.request);
        const { request, work, harness, cores, room } = entry;
        const made: SlotRequest = { at, request, work, harness, cores, room };
        slots.set(request, work.kind === "agent-message" ? { is: "held", request: made, joined: null } : { is: "reserved", request: made, seenAt: at });
        break;
      }
      case "room-seen":
        if (slot?.is === "reserved") slots.set(entry.request, { ...slot, request: { ...slot.request, cores: coresAfterALook(entry, slot.request, [...slots.values()]), room: entry.room }, seenAt: at });
        break;
      case "reservation-joined":
        if (slot?.is === "reserved" && slot.request.work.kind === "agent-start") slots.set(entry.request, { is: "held", request: slot.request, joined: { at, request: entry.request, agent: entry.agent } });
        break;
      case "reservation-lapsed":
        if (slot?.is === "reserved") slots.delete(entry.request);
        break;
      case "slot-given-back": case "holder-dead":
        slots.delete(entry.request);
    }
  }
  return [...slots.values()];
}

/**
 * What a request is promised from a look on, among the slots as they stood when the look was kept. Between a look and its entry others are
 * let in on the promise there was. So more is given only as far as it is left beside them, and as each of them can spare in the room it
 * came in on. The record alone says who was there first, and every reader of it finds the same.
 */
function coresAfterALook(look: Pick<SlotRequest, "room"> & { readonly cores: number | null }, { request, cores: had }: SlotRequest, slots: readonly Slot[]): number {
  const asked = look.cores ?? had;
  if (asked <= had || look.room === null) return Math.min(asked, had);
  const left = counted(look.room.capacity - look.room.inUse - besideAmong(slots, request));
  const spared = behind(slots, request).flatMap((slot) => {
    const its = placeAmong(slots, slot.request.request);
    return its.answer === "let-in" && "free" in its ? [counted(had + its.free - its.cores)] : [];
  });
  return Math.max(had, Math.min(asked, left, ...spared));
}

/** The cores promised to these slots. They are counted in full beside the cores in use, for the work may not show there yet. */
export const coresHeld = (slots: readonly Slot[]): number => sum(slots.map(({ request }) => request.cores));

/** The agent that works in a slot. Null for a command, and for a start that no agent has joined. */
export function agentOf(slot: Slot): AgentId | null {
  const { work } = slot.request;
  if (work.kind === "agent-message") return work.agent;
  return slot.is === "held" ? slot.joined?.agent ?? null : null;
}

/** Whether a slot is an agent's own. The reservation of its start is, from before it is joined. */
export function isOfAgent(slot: Slot, { joined, agentCall }: JoinedAgentEntry): boolean {
  const { work } = slot.request;
  return agentOf(slot) === joined.agent || (slot.is === "reserved" && work.kind === "agent-start" && work.call === agentCall);
}

// ---- a request at its place

/** What a request was weighed against, in cores. */
export interface Weighed {
  readonly cores: number;
  /** What is left of the room once the work before it has what it was promised. Never under nothing. */
  readonly free: number;
  /** Promised to the work that stands before it. */
  readonly promised: number;
}
export type AtItsPlace =
  | (Weighed & { readonly answer: "let-in" | "no-room"; readonly room: NonNullable<SlotRequest["room"]> })
  /** The cores in use could not be read, and then work goes in only where no other stands before it. */
  | (Pick<Weighed, "cores" | "promised"> & { readonly answer: "let-in" | "not-measured"; readonly room: null })
  /** An earlier message to the same agent, or its start, holds the slot it works in. */
  | { readonly answer: "held-already" }
  /** The record does not hold the request, or holds its end. */
  | { readonly answer: "over" };

/** The first of all needs no more than some room, or work that is promised more than there is would never run. */
const fits = (cores: number, { free, isFirst }: { readonly free: number; readonly isFirst: boolean }): boolean => (isFirst ? free > 0 : cores <= free);
/** Whether work that asks now for so many cores would not be let in for want of cores. */
export const isShortFor = (cores: number, now: MachineNow): boolean => !fits(cores, { free: freeCores(now) ?? 0, isFirst: now.promised === 0 });

/**
 * Whether a request is let in, by the room it was decided on and the requests before it that have not ended, let in or not. Those after it
 * count for nothing. Those before it only grow fewer, and one that waits is promised more only out of what those let in behind it can spare,
 * so what was let in once stays in.
 */
export const atItsPlace = (entries: readonly AdmissionEntry[], request: SlotRequest["request"]): AtItsPlace => placeAmong(slotsOf(entries), request);
function placeAmong(slots: readonly Slot[], request: SlotRequest["request"]): AtItsPlace {
  const place = placeOf(slots, request);
  const own = slots[place];
  if (own === undefined) return { answer: "over" };
  const before = slots.slice(0, place);
  if (own.request.work.kind === "agent-message" && before.some((slot) => agentOf(slot) === agentOf(own))) return { answer: "held-already" };
  const { cores, room } = own.request;
  const promised = counted(coresHeld(before));
  const isFirst = before.length === 0;
  if (room === null) return { answer: isFirst ? "let-in" : "not-measured", cores, promised, room };
  const free = Math.max(0, counted(room.capacity - room.inUse - promised));
  return { answer: fits(cores, { free, isFirst }) ? "let-in" : "no-room", cores, free, promised, room };
}

/**
 * What a request that waits leaves to other work, in cores: to the requests before it, and to those after it that went to work meanwhile.
 * One that waits behind it is let in only on what this one leaves.
 */
export const promisedBeside = (entries: readonly AdmissionEntry[], request: SlotRequest["request"]): number => besideAmong(slotsOf(entries), request);
const placeOf = (slots: readonly Slot[], request: SlotRequest["request"]): number => slots.findIndex((slot) => slot.request.request === request);
const behind = (slots: readonly Slot[], request: SlotRequest["request"]): readonly Slot[] => slots.slice(placeOf(slots, request) + 1);
/** The one agent that writes in its run is set to work without room too. Its slot is held then, though its place lets it in on nothing. */
const isAtWork = (slots: readonly Slot[], slot: Slot): boolean => slot.is === "held" || placeAmong(slots, slot.request.request).answer === "let-in";
const besideAmong = (slots: readonly Slot[], request: SlotRequest["request"]): number =>
  coresHeld([...slots.slice(0, Math.max(0, placeOf(slots, request))), ...behind(slots, request).filter((slot) => isAtWork(slots, slot))]);

// ---- what is at work

/**
 * The agents of a run that may write and are at work. An open entry alone does not say so: an agent that has ended keeps its entry until
 * it is closed, and only its slot is given back. One that joined after its reservation had lapsed holds no slot and works all the same,
 * and where no request was made for an agent nothing says that it has ended.
 */
export function writersAtWork(run: RunName | null, agents: readonly AgentEntry[], entries: readonly AdmissionEntry[]): readonly AgentEntry[] {
  const standing = new Set(slotsOf(entries).map(({ request }) => request.request));
  const lapsed = new Set(entriesOfKind(entries, "reservation-lapsed").map(({ request }) => request));
  const requests = entriesOfKind(entries, "slot-requested");
  const isAtWork = ({ agentCall, joined }: AgentEntry): boolean => {
    const own = requests.filter(({ work }) => (work.kind === "agent-start" ? work.call === agentCall : work.kind === "agent-message" && work.agent === joined?.agent)).map(({ request }) => request);
    return own.length === 0 || own.some((request) => standing.has(request)) || (joined !== null && own.every((request) => lapsed.has(request)));
  };
  return agents.filter((one) => one.run === run && !isReadOnly(one.role) && isOpen(one) && isAtWork(one));
}

/** How long the heavy commands that wait for room have waited, all together, and how long those that were let in have run. */
export function timesOfCommands(entries: readonly AdmissionEntry[], now: Timestamp): Pick<WritingAgentsAsked, "testsWaited" | "testsRan"> {
  const commands = slotsOf(entries).filter(({ request }) => request.work.kind === "heavy-command");
  const secondsOfThose = (isLetIn: boolean): number =>
    sum(commands.filter(({ request }) => (atItsPlace(entries, request.request).answer === "let-in") === isLetIn).map(({ request }) => secondsBetween(request.at, now)));
  return { testsWaited: secondsOfThose(false), testsRan: secondsOfThose(true) };
}
