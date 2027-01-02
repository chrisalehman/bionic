// What is read of the machine, all of it here: its cores and how many are in use, its memory and how much is in use, and the room left on
// a disk. The system counts the time its processors worked, so the cores in use are what was added between two looks at that count, and a
// measuring takes as long as the time between them.
import { type Stats } from "node:fs";
import { lstat, readdir, statfs } from "node:fs/promises";
import { availableParallelism, cpus, totalmem } from "node:os";
import { join } from "node:path";
import { sum } from "../core/numbers.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Timestamp } from "../core/time.ts";
import type { Clock } from "./clock.ts";
import { readText } from "./files.ts";
import { type Deadline, start } from "./start.ts";

/** What the processors worked until now and how long that took, both in one unit. Only what two looks add says anything. */
export interface Worked {
  readonly used: number;
  readonly passed: number;
}
/** One look at the count. Null where the system does not give it. */
export type Look = () => Promise<Worked | null>;

export interface MeasuredCores {
  /** When the measuring ended. */
  readonly at: Timestamp;
  readonly cores: number;
  readonly overSeconds: number;
}
/** The seconds between two looks. */
const BETWEEN = 2;

/** Measures the cores in use, to a hundredth of a core. It waits by the clock it is handed, and whoever waits for it waits as long. */
export async function measureCoresInUse(clock: Clock, look: Look = processors(clock)): Promise<Result<MeasuredCores, { readonly why: "not-read" }>> {
  const began = clock.passed();
  const first = await look();
  await new Promise<void>((resolve) => { clock.after(BETWEEN, resolve); });
  const last = await look();
  if (first === null || last === null || last.passed <= first.passed || last.used < first.used) return failed({ why: "not-read" });
  const cores = Number(((last.used - first.used) / (last.passed - first.passed)).toFixed(2));
  return succeeded({ at: clock.now(), cores, overSeconds: clock.passed() - began });
}

// ---- where the count stands

/** The folders in which Linux shows it. */
export interface LinuxPlaces {
  readonly proc: string;
  readonly cgroup: string;
}
const PLACES: LinuxPlaces = { proc: "/proc", cgroup: "/sys/fs/cgroup" };

const processors = (clock: Clock): Look => (process.platform === "linux" ? onLinux(clock, PLACES, availableParallelism()) : async () => ofAll(cpus()));

type Times = ReturnType<typeof cpus>[number]["times"];
/** The time of every processor added up, over one of them. */
export function ofAll(all: readonly { readonly times: Times }[]): Worked | null {
  const spent = all.map(({ times: { user, nice, sys, idle, irq } }) => ({ used: user + nice + sys + irq, whole: user + nice + sys + irq + idle }));
  return all.length === 0 ? null : { used: sum(spent.map(({ used }) => used)), passed: sum(spent.map(({ whole }) => whole)) / all.length };
}

/** In a group that may use fewer cores than the machine has, what the group itself used counts, and else what the whole machine did. */
export const onLinux = (clock: Pick<Clock, "passed">, { proc, cgroup }: LinuxPlaces, cores: number): Look => async () => {
  const quota = await quotaOf(cgroup);
  if (quota !== null && quota < cores) {
    const used = await usedByGroup(cgroup);
    return used === null ? null : { used, passed: clock.passed() };
  }
  const [word, ...counts] = (await lineAt(`${proc}/stat`))?.split(/ +/) ?? [];
  const times = counts.slice(0, 8).map(Number);
  // Waiting for a disk is idle time.
  const [idle, waiting] = [times[3], times[4]];
  if (word !== "cpu" || idle === undefined || waiting === undefined || !times.every(Number.isFinite)) return null;
  const whole = sum(times);
  return { used: whole - idle - waiting, passed: whole / cores };
};

/** What cannot be read is a place that does not count, as one that is not there. */
async function textAt(path: string): Promise<string | null> {
  const text = await readText(path);
  return text.ok ? text.value : null;
}
/** The first line of a file. */
const lineAt = async (path: string): Promise<string | null> => (await textAt(path))?.split("\n")[0] ?? null;
const COUNT = /^\d+$/;

/** How many cores the group may use, a part of one counted whole. Null where nothing limits it. Linux has two forms of these files. */
async function quotaOf(cgroup: string): Promise<number | null> {
  const newer = await lineAt(`${cgroup}/cpu.max`);
  const [quota, period] = newer === null ? [await lineAt(`${cgroup}/cpu/cpu.cfs_quota_us`), await lineAt(`${cgroup}/cpu/cpu.cfs_period_us`)] : newer.split(" ");
  return COUNT.test(quota ?? "") && COUNT.test(period ?? "") && Number(period) > 0 ? Math.max(1, Math.ceil(Number(quota) / Number(period))) : null;
}

/** The seconds of processor time the group used. */
async function usedByGroup(cgroup: string): Promise<number | null> {
  const newer = await textAt(`${cgroup}/cpu.stat`);
  const [text, inASecond] = newer === null ? [(await lineAt(`${cgroup}/cpuacct/cpuacct.usage`)) ?? "", 1e9] : [/^usage_usec (\d+)$/m.exec(newer)?.[1] ?? "", 1e6];
  return COUNT.test(text) ? Number(text) / inASecond : null;
}

// ---- what the machine has

/** The cores work may use: those of the machine, or the fewer its group may. */
export async function coresOfTheMachine({ cgroup }: Pick<LinuxPlaces, "cgroup"> = PLACES, cores = availableParallelism()): Promise<number> {
  return Math.min(cores, await quotaOf(cgroup) ?? cores);
}

/** In kilobytes. */
export const memoryOfTheMachine = (): number => Math.floor(totalmem() / 1024);

/**
 * How much of the memory is in use, in percent. It is what the system says it could not give to a program that asks now, so what it only
 * keeps for speed is none. Null where it did not say, which is not taken for memory nobody uses.
 */
export async function memoryInUse(deadline: Deadline): Promise<number | null> {
  const free = process.platform === "linux" ? await freeOnLinux(PLACES) : await freeOnMac(deadline);
  return free === null ? null : 100 - free;
}
async function freeOnMac(deadline: Deadline): Promise<number | null> {
  const ran = await start("memory_pressure", [], { folder: "/", deadline });
  return ran.ok && ran.value.code === 0 ? percentIn(/^System-wide memory free percentage: +(\d+)%$/m.exec(ran.value.out.raw)?.[1] ?? "") : null;
}
/** A part of a percent counts as in use. */
export async function freeOnLinux({ proc }: Pick<LinuxPlaces, "proc">): Promise<number | null> {
  const text = await textAt(`${proc}/meminfo`) ?? "";
  const [total, available] = ["MemTotal", "MemAvailable"].map((name) => Number(new RegExp(`^${name}: +(\\d+) kB$`, "m").exec(text)?.[1] ?? NaN));
  return total === undefined || available === undefined || !(total > 0) ? null : percentIn(String(Math.floor((available * 100) / total)));
}
const percentIn = (said: string): number | null => (COUNT.test(said) && Number(said) <= 100 ? Number(said) : null);

/** The room the disk under a folder has for whoever asks, in kilobytes. Null where the system does not say. */
export async function freeDiskAt(folder: string): Promise<number | null> {
  try {
    const { bavail, bsize } = await statfs(folder);
    return Math.floor((bavail * bsize) / 1024);
  } catch {
    return null;
  }
}

export interface RoomTaken {
  readonly kilobytes: number;
  /** Whether all of it was counted. Otherwise it takes at least this much. */
  readonly isAll: boolean;
}
/** How much of a disk a folder takes, with all that is in it. No link is followed. Null where nothing can be told of it. */
export async function roomTakenBy(folder: string, { isPast }: Pick<Deadline, "isPast">): Promise<RoomTaken | null> {
  const top = await lstat(folder).catch(() => null);
  if (top === null) return null;
  let { blocks } = top;
  let isAll = true;
  // A file of several names takes its room once.
  const named = new Set<string>();
  const wasCounted = ({ nlink, dev, ino }: Stats): boolean => {
    if (nlink < 2) return false;
    const before = named.size;
    return named.add(`${dev}:${ino}`).size === before;
  };
  for (const left = [folder]; left.length > 0;) {
    if (isPast()) return { kilobytes: kilobytesOf(blocks), isAll: false };
    const at = left.pop() ?? "";
    const inside = (await readdir(at).catch(() => null))?.map((name) => join(at, name)) ?? null;
    if (inside === null) { isAll = false; continue; }
    for (const [path, is] of await Promise.all(inside.map(async (path) => [path, await lstat(path).catch(() => null)] as const))) {
      if (is === null) isAll = false;
      else if (is.isDirectory()) left.push(path);
      if (is !== null && !wasCounted(is)) blocks += is.blocks;
    }
  }
  return { kilobytes: kilobytesOf(blocks), isAll };
}
/** The system counts what a file takes in blocks of 512 bytes, whatever the blocks of its disk are. */
const kilobytesOf = (blocks: number): number => Math.ceil(blocks / 2);
