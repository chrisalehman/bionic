// Admission control, as an operation asks it for a slot and ends slots in it. Every session on the machine writes to the one record, and
// nobody waits for another: a request is added, and whether it is let in is read from its place among the entries.
import { consult } from "../core/consult.ts";
import { parseId, type ProcessIdentity } from "../core/ids.ts";
import type { Timestamp } from "../core/time.ts";
import type { MachineNow } from "../domain/admission/capacity.ts";
import { loadIsMeasuredAgain } from "../domain/admission/load-rules.ts";
import { agentWorkGivesItsRequestBack, deadHoldersNoted, holdersAskedAfter, noAgentWorkWithoutRoom, requestAtItsPlace, reservationsLapse, type slotsGivenBackAtTheEnd, startJoinsItsReservation } from "../domain/admission/slot-rules.ts";
import { coresHeld, slotsOf } from "../domain/admission/slots.ts";
import type { SlotRequest } from "../domain/admission/types.ts";
import type { Refusal } from "../domain/declared.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { addEntry, notKept } from "../formats/change.ts";
import { type AdmissionEntry, admissionRecord } from "../formats/home-store/admission-record.ts";
import { type CoresInUse, coresInUse } from "../formats/home-store/cores-in-use.ts";
import { machineSettings } from "../formats/home-store/machine-settings.ts";
import { type MeasuredCost, measuredCosts } from "../formats/home-store/measured-costs.ts";
import { coresOfTheMachine, measureCoresInUse, memoryInUse } from "../system/load.ts";
import { isRunning, ownIds, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Deadline } from "../system/start.ts";
import type { Store } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";
import type { InputOf } from "./asked.ts";
import { failsOnUnread, type OnUnread, recordAt, valueAt } from "./kept.ts";
import { SYSTEM_MS } from "./sessions.ts";

// ---- what is kept of the machine

/** For the records all sessions of the machine write to: whoever left a damaged line may be gone, so it is passed over, or nobody would be let in again. */
const passesDamage: OnUnread = (one) => { if (typeof one.found === "string") failsOnUnread(one); };
/** A record that cannot be read at all gives nothing, for then no slot is known. */
export const admissionEntries = (store: Store): Promise<readonly AdmissionEntry[]> => recordAt(admissionRecord, {}, store, passesDamage);
export const costsMeasured = (store: Store): Promise<readonly MeasuredCost[]> => recordAt(measuredCosts, {}, store, passesDamage);
/** The cores in use as they were kept last, which may be long ago. Null where none can be read, which is not an idle machine. */
export const coresInUseKept = (store: Store): Promise<CoresInUse | null> => valueAt(coresInUse, {}, store, () => {});

export interface MachineAsked {
  /** As `settledEntries` gives them. */
  readonly entries: readonly AdmissionEntry[];
  readonly costs: readonly MeasuredCost[];
  /** When the call came that room is asked for. */
  readonly askedAt: Timestamp;
  /** Whether the answer on this machine is a no for want of cores and of nothing else. */
  readonly isShortOfCores: (now: MachineNow) => boolean;
}
/** The machine with the cores in use as they were kept last, for whoever waits for no measuring. */
export async function machineAsKept({ entries, costs }: Pick<MachineAsked, "entries" | "costs">, store: Store): Promise<MachineNow> {
  const [cores, settings, memoryUsedPercent, kept] = await Promise.all([coresOfTheMachine(), valueAt(machineSettings, {}, store, failsOnUnread), memoryInUse(deadlineIn(SYSTEM_MS)), coresInUseKept(store)]);
  return { cores, settings, load: { cores: kept, memoryUsedPercent }, memoryWithoutBionic: entriesOfKind(costs, "memory-without-bionic").at(-1)?.percent ?? null, promised: coresHeld(slotsOf(entries)) };
}
/** The machine as room is decided on. The figure that was kept last counts, but where it is old, or would be a no, the cores are measured while the caller waits. */
export async function machineNow({ askedAt, isShortOfCores, ...asked }: MachineAsked, { clock, store }: Working): Promise<MachineNow> {
  const last = await machineAsKept(asked, store);
  const { load } = last;
  if (!loadIsMeasuredAgain.decide({ cores: load.cores, isShortOfCores: isShortOfCores(last), askedAt, now: clock.now() })) return last;
  const measured = await measureCoresInUse(clock);
  return { ...last, load: { ...load, cores: measured.ok ? measured.value : null } };
}

// ---- a slot

interface RecordNow {
  readonly entries: readonly AdmissionEntry[];
  /** What has ended in the record without anybody's saying so, for whoever adds to it to note there. */
  readonly ends: Parameters<typeof endSlots>[0];
  /** The process that hosts this one, which holds the slots of the work it runs. Null where the system did not tell it. */
  readonly host: ProcessIdentity | null;
}
async function recordNow(now: Timestamp, store: Store, deadline = deadlineIn(SYSTEM_MS)): Promise<RecordNow> {
  const entries = await admissionEntries(store);
  const holders = holdersAskedAfter.decide({ entries });
  const { host } = ownIds();
  const running = await readProcesses([host, ...holders.map(({ pid }) => pid)], deadline);
  return {
    entries, host: running.ok ? running.value.get(host)?.who ?? null : null,
    ends: [
      ...reservationsLapse.decide({ entries, now }),
      ...deadHoldersNoted.decide({ entries, holders: holders.map((harness) => ({ harness, alive: !running.ok ? "unknown" : isRunning(harness, running.value) ? "alive" : "dead" })) }),
    ],
  };
}
/** The record as it stands once what has lapsed in it and whose holder is dead is noted there. It writes nothing: the next request notes it. Where the system does not tell what runs, no holder is taken for dead. */
export async function settledEntries(now: Timestamp, store: Store, deadline?: Deadline): Promise<readonly AdmissionEntry[]> {
  const { entries, ends } = await recordNow(now, store, deadline);
  return [...entries, ...ends.map((entry) => ({ at: now, entry }))];
}

/** Work that asks for a slot: what it is, the cores it is to be promised, and the room that is decided on. */
export type WorkAsking = Pick<SlotRequest, "work" | "cores" | "room">;
/** Adds a request and gives its id, which is that of the call the work comes with: one call asks for one slot. It holds its cores from here on until it is given back, also where it is not let in. */
export async function requestSlot(asked: WorkAsking, working: Working): Promise<SlotRequest["request"]> {
  const request = parseId("slot-request", asked.work.call);
  if (!request.ok) throw new Error(`the call ${asked.work.call} gives no id for a slot`);
  const { host, ends } = await recordNow(working.clock.now(), working.store);
  if (host === null) throw new Error("the system did not tell which process the work would run in, so nothing could hold its slot");
  await endSlots(ends, working);
  const fault = await added({ kind: "slot-requested", request: request.value, ...asked, harness: host }, working);
  if (fault !== null) throw new Error(`no slot was asked for: ${fault}`);
  return request.value;
}

/** Adds the room as it is seen now to a request that waits to be let in, which keeps its place, and the cores it is promised in it. */
export async function addRoomSeen(seen: Pick<SlotRequest, "request" | "cores" | "room">, working: Working): Promise<void> {
  const fault = await added({ kind: "room-seen", ...seen }, working);
  if (fault !== null) throw new Error(`the room that was seen for ${seen.request} was not kept: ${fault}`);
}
/** Whether a request is let in at its place as the record stands now. */
export const isLetIn = async (request: SlotRequest["request"], { clock, store }: Working): Promise<boolean> =>
  requestAtItsPlace.decide({ entries: await settledEntries(clock.now(), store), request }).answer === "let-in";

/**
 * Asks for a slot for an agent that is to be set to work, and gives why it is not let in. What is not let in is given back at once.
 * `lone` says that no other agent that writes is at work in its run.
 */
export async function requestForAgent({ lone, ...asked }: WorkAsking & { readonly lone: boolean }, working: Working): Promise<{ readonly request: SlotRequest["request"]; readonly refusals: readonly Refusal[] }> {
  const request = await requestSlot(asked, working);
  const atItsPlace = { entries: await admissionEntries(working.store), request, lone };
  await endSlots(agentWorkGivesItsRequestBack.decide(atItsPlace), working);
  return { request, refusals: consult([noAgentWorkWithoutRoom] as const, atItsPlace, [], "never") };
}

/** Makes the reservation of an agent's start that agent's slot, where a rule of admission control says it is. One that is not joined lapses by itself. */
export async function joinSlot(started: Omit<InputOf<typeof startJoinsItsReservation>, "entries">, working: Working): Promise<void> {
  const entry = startJoinsItsReservation.decide({ ...started, entries: await admissionEntries(working.store) });
  const fault = entry === null ? null : await added(entry, working);
  if (fault !== null) throw new Error(`the agent ${started.agent} was not joined to its slot: ${fault}`);
}

/** Ends these slots, as a rule of admission control chose them. Of two ends of one slot the first counts, so nobody is waited for. */
export async function endSlots(ends: ReturnType<typeof slotsGivenBackAtTheEnd.decide>, working: Working): Promise<void> {
  for (const entry of ends) {
    const fault = await added(entry, working);
    if (fault !== null) throw new Error(`the slot ${entry.request} was not given back: ${fault}`);
  }
}
/** Gives why an entry was not added, or null where it was. */
const added = async (entry: AdmissionEntry["entry"], working: Working): Promise<string | null> =>
  notKept(await apply(addEntry(admissionRecord, {}, { at: working.clock.now(), entry }), working));
