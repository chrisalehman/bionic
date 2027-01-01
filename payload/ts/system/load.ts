// How many of the machine's cores are in use. The system counts the time its processors worked, so the figure is what was added between
// two looks at that count, and a measuring takes as long as the time between them.
import { availableParallelism, cpus } from "node:os";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Timestamp } from "../core/time.ts";
import type { Clock } from "./clock.ts";
import { readText } from "./files.ts";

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
  const add = (what: "used" | "whole"): number => spent.reduce((sum, one) => sum + one[what], 0);
  return all.length === 0 ? null : { used: add("used"), passed: add("whole") / all.length };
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
  const whole = times.reduce((sum, one) => sum + one, 0);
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
