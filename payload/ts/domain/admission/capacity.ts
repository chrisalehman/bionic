// What the machine has room for: the cores there are for work, those in use, and how many more agents that write fit beside what bionic has
// let in. Everything measured is handed in.
import { secondsBetween, type Timestamp } from "../../core/time.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import type { Capacity, MachineLoad, Pause } from "./types.ts";

// ---- what there is for work

export interface Machine {
  readonly cores: number;
  /** Null where the principal set none. */
  readonly settings: (Pick<MachineSettings, "sharePercent"> & Pause) | null;
}

const SHARE_PERCENT = 92;
const CORES_KEPT_BACK = 1;
/** A share outside 1 to 100 counts as none. */
export const shareOf = ({ settings }: Machine): number => (settings !== null && settings.sharePercent >= 1 && settings.sharePercent <= 100 ? settings.sharePercent : SHARE_PERCENT);
export const canKeepBack = (kept: number, cores: number): boolean => kept <= cores;
/** More than the machine has counts as none: the settings may have been made on another one. */
export const keptBackOf = ({ cores, settings }: Machine): number => (settings !== null && canKeepBack(settings.coresKeptBack, cores) ? settings.coresKeptBack : CORES_KEPT_BACK);
/** The cores bionic's share holds, less those kept back, and one where that leaves less. */
export const coresForWork = (machine: Machine): number => Math.max(1, (shareOf(machine) * machine.cores) / 100 - keptBackOf(machine));

// ---- what is in use

export interface MachineNow extends Machine {
  readonly load: MachineLoad;
  /** The memory in use as last measured while bionic had let nothing in. Null where it never was. */
  readonly memoryWithoutBionic: number | null;
  /** The cores promised to every slot and reservation there is. They come on top of the cores in use, for the work may not show there yet. */
  readonly promised: number;
}

/** Cores are added up as fractions, which leaves a rest far behind the last digit anybody measures. */
export const counted = (cores: number): number => Number(cores.toFixed(6));
/** The least that is counted as a difference. */
const REST = 1e-6;

/** What bionic has let in may hold memory it does not use yet, so while there is any, what others had before it counts as a floor. */
const memoryInUse = ({ load: { memoryUsedPercent: read }, memoryWithoutBionic: before, promised }: MachineNow): number | null =>
  (read === null ? null : promised > 0 ? Math.max(read, before ?? 0) : read);
const isMemoryOver = (now: MachineNow): boolean => (memoryInUse(now) ?? 0) > shareOf(now);

/**
 * The room a request is decided on. With the memory in use over the share there is none. Null where the cores or the memory could not be
 * read: work is then let in only where nothing else is, and where every core is seen to be in use not even then.
 */
export function roomNow(now: MachineNow): Capacity | null {
  const { cores, memoryUsedPercent } = now.load;
  if (isMemoryOver(now)) return { inUse: cores?.cores ?? 0, capacity: 0 };
  if (cores === null) return null;
  const capacity = coresForWork(now);
  return memoryUsedPercent !== null || cores.cores >= capacity ? { inUse: cores.cores, capacity } : null;
}

/** The cores nobody uses and nobody was promised. Null where those in use could not be read. */
export const freeCores = (now: MachineNow): number | null =>
  (now.load.cores === null ? null : Math.max(0, counted(coresForWork(now) - now.load.cores.cores - now.promised)));

// ---- one more writing agent

export interface WritingAgentsAsked {
  readonly machine: MachineNow;
  /** What each is promised, in cores. */
  readonly needs: number;
  /** The seconds the heavy commands that wait for room have waited, all together, and those the ones at work have run. */
  readonly testsWaited: number;
  readonly testsRan: number;
}
/** Why no more writing agent fits, or how many do. */
export type WritingAgentsFit = { readonly why: "memory" | "tests-wait" | "not-measured" | "cores"; readonly count: 0 } | { readonly why: null; readonly count: number };

/**
 * How many more agents that write fit beside what was let in. While commands wait longer than commands run, one more agent only makes the
 * line longer. Where the machine could not be read one fits, and only where nothing else is let in.
 */
export function writingAgentsWithRoom({ machine: now, needs, testsWaited, testsRan }: WritingAgentsAsked): WritingAgentsFit {
  const free = freeCores(now);
  if (isMemoryOver(now)) return { why: "memory", count: 0 };
  if (testsWaited > testsRan) return { why: "tests-wait", count: 0 };
  const isRead = free !== null && now.load.memoryUsedPercent !== null;
  if (!isRead && now.promised > 0) return { why: "not-measured", count: 0 };
  const fit = free === null ? 1 : Math.floor((free + REST) / needs);
  const count = isRead ? fit : Math.min(1, fit);
  return count === 0 ? { why: "cores", count } : { why: null, count };
}

// ---- whether a figure still says it

/** How old a figure of the cores in use may be and still be used. */
export const FIGURE_SECONDS = 30;

export interface FigureAsked {
  readonly cores: MachineLoad["cores"];
  /** On this figure the answer is a no, for want of cores and of nothing else. */
  readonly isShortOfCores: boolean;
  readonly askedAt: Timestamp;
  readonly now: Timestamp;
}
/** A no for want of cores rests only on a figure whose measuring began after the question, for the work that filled the machine may be over. */
export function isFigureStale({ cores, isShortOfCores, askedAt, now }: FigureAsked): boolean {
  if (cores === null) return true;
  const age = secondsBetween(cores.at, now);
  return age < 0 || age > FIGURE_SECONDS || (isShortOfCores && secondsBetween(askedAt, cores.at) < cores.overSeconds);
}
