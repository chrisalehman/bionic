// What the tools on the machine do: how much of it bionic may keep busy, said and set, and what it has free at this moment.
import { consult } from "../../core/consult.ts";
import { coresForWork, counted, freeCores, keptBackOf, type Machine, type MachineNow, shareOf } from "../../domain/admission/capacity.ts";
import { coresKeptBackAreThere, roomOfTheMachine } from "../../domain/admission/load-rules.ts";
import { type ChangeResult, notKept, replaceValue } from "../../formats/change.ts";
import { type MachineSettings, machineSettings } from "../../formats/home-store/machine-settings.ts";
import { coresOfTheMachine, freeDiskAt, memoryOfTheMachine } from "../../system/load.ts";
import type { Store } from "../../system/store.ts";
import { costsMeasured, machineNow, settledEntries } from "../admission.ts";
import { apply, type Working } from "../apply.ts";
import { type Called, did, not, openedIn, type ToolAnswer } from "../caller.ts";
import { projectHere } from "../checkout.ts";
import { failsOnUnread, tried, valueAt } from "../kept.ts";

// ---- the settings of the machine

/** Null where none are kept. It throws where they cannot be read. */
export const settingsKept = (store: Store): Promise<MachineSettings | null> => valueAt(machineSettings, {}, store, failsOnUnread);

/**
 * The one writer of the machine's settings. What it is not given stays as it is, and where nothing was kept yet as it is by itself. So
 * settings that are there and cannot be read are not written over: it throws, for what stood in them would be lost.
 */
export async function keepSettings(change: Partial<MachineSettings>, working: Working): Promise<ChangeResult> {
  const settings = await settingsKept(working.store);
  const own: Machine = { cores: await coresOfTheMachine(), settings };
  return apply(replaceValue(machineSettings, {}, { sharePercent: shareOf(own), coresKeptBack: keptBackOf(own), notifications: settings?.notifications ?? null, ...change }), working);
}

/** What the call asks for. Null where it leaves that as it is. */
interface Share {
  readonly share: number | null;
  readonly keptBack: number | null;
}
const SHARE = [coresKeptBackAreThere] as const;
/** Both are judged before either is written, so a call that is refused changes nothing. */
export async function shareOfTheMachine({ share, keptBack }: Share, called: Called): Promise<ToolAnswer> {
  const cores = await coresOfTheMachine();
  const refusals = consult(SHARE, { keptBack, cores }, openedIn(SHARE, called), "never");
  if (refusals.length > 0) return not(...refusals);
  const isSet = share !== null || keptBack !== null;
  if (isSet) {
    const kept = await tried(keepSettings({ ...(share === null ? {} : { sharePercent: share }), ...(keptBack === null ? {} : { coresKeptBack: keptBack }) }, called));
    const fault = kept.ok ? notKept(kept.value) : kept.error;
    if (fault !== null) return not({ message: "machine-share-not-set", facts: { fault } });
  }
  const now: Machine = { cores, settings: await settingsKept(called.store) };
  return did({ message: "machine-share", facts: { isSet, share: shareOf(now), keptBack: keptBackOf(now), cores, forWork: counted(coresForWork(now)) } });
}

// ---- what is free

/** What the machine has free for work, as every start of work is decided on it. With the memory over the share there is no room at all. */
export function freeForWork(now: MachineNow): number | "memory-over" | "not-read" {
  const room = roomOfTheMachine.decide(now);
  return room === null ? "not-read" : room.capacity === 0 ? "memory-over" : asRead(freeCores(now));
}

/** It rests on the figures a start at this moment would rest on, so the cores are measured where they would be for a start: a fresh figure that leaves some free is taken. Nothing of it is kept. */
export async function freeNow(working: Called): Promise<ToolAnswer> {
  const [entries, costs, freeDiskKb] = await Promise.all([settledEntries(working.clock.now(), working.store), costsMeasured(working.store), freeDiskAt(projectHere().folder)]);
  const now = await machineNow({ entries, costs, askedAt: working.clock.now(), isShortOfCores: (last) => freeForWork(last) === 0 }, working);
  const { cores, load } = now;
  return did({
    message: "machine-free",
    facts: {
      cores, coresInUse: asRead(load.cores?.cores), coresPromised: now.promised, freeForWork: freeForWork(now),
      memoryKb: memoryOfTheMachine(), memoryUsedPercent: asRead(load.memoryUsedPercent), share: shareOf(now), freeDiskKb: asRead(freeDiskKb),
    },
  });
}
/** A figure that is not there could not be read, and is never given as none. */
export const asRead = (figure: number | null | undefined): number | "not-read" => (figure === null || figure === undefined ? "not-read" : counted(figure));
