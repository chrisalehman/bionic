// What the entries of admission control's record add up to: the slots there are, and where a request stands among them. It is asked of
// the entries alone and of their order, so every session on the machine gets the same answer.
import type { AgentId } from "../../core/ids.ts";
import type { AdmissionEntry } from "../../formats/home-store/admission-record.ts";
import type { JoinedAgentEntry } from "../agents/types.ts";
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
        slots.set(request, work.kind === "agent-message" ? { is: "held", request: made, joined: null } : { is: "reserved", request: made });
        break;
      }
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

/** The cores promised to these slots. They are counted in full beside the cores in use, for the work may not show there yet. */
export const coresHeld = (slots: readonly Slot[]): number => slots.reduce((sum, { request }) => sum + request.cores, 0);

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

/** Cores are added up as fractions, which leaves a rest far behind the last digit anybody measures. */
const counted = (cores: number): number => Number(cores.toFixed(6));

/**
 * Whether a request is let in, by the room it was decided on and the requests before it that have not ended, let in or not. Those after it
 * count for nothing, and those before it only grow fewer, so what was let in once stays in. The first of all needs no more than some
 * room, or work that is promised more than there is would never run.
 */
export function atItsPlace(entries: readonly AdmissionEntry[], request: SlotRequest["request"]): AtItsPlace {
  const slots = slotsOf(entries);
  const place = slots.findIndex((slot) => slot.request.request === request);
  const own = slots[place];
  if (own === undefined) return { answer: "over" };
  const before = slots.slice(0, place);
  if (own.request.work.kind === "agent-message" && before.some((slot) => agentOf(slot) === agentOf(own))) return { answer: "held-already" };
  const { cores, room } = own.request;
  const promised = counted(coresHeld(before));
  const isFirst = before.length === 0;
  if (room === null) return { answer: isFirst ? "let-in" : "not-measured", cores, promised, room };
  const free = Math.max(0, counted(room.capacity - room.inUse - promised));
  return { answer: (isFirst ? free > 0 : cores <= free) ? "let-in" : "no-room", cores, free, promised, room };
}
