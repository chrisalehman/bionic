// The readiness probe: what is read of the machine and of the project before an agent starts, each figure beside the one the system gives
// another program, and what stands for a figure that cannot be read.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { chmodSync, linkSync, mkdtempSync, readdirSync, realpathSync, symlinkSync } from "node:fs";
import { availableParallelism, tmpdir } from "node:os";
import { join } from "node:path";
import { addToSession } from "../payload/ts/operations/sessions.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { lastProbeOf, probedNow } from "../payload/ts/operations/readiness.ts";
import { coresOfTheMachine, freeDiskAt, freeOnLinux, memoryInUse, memoryOfTheMachine, roomTakenBy } from "../payload/ts/system/load.ts";
import { ownIdentity } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf } from "./start/planted.ts";
import { headOf, worldOf } from "./support/guarded-command.ts";
import { keepLines, lineOf } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { put } from "./support/run-on-disk.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { write } from "../payload/ts/formats/format.ts";
import { valueOf } from "./support/value-of.ts";

const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "readiness-")));
const SESSION = idOf("session", "of-the-probe");

describe("MACHINE", () => {
  const folderWith = (files: Readonly<Record<string, string>>): string => {
    const top = fresh();
    for (const [name, text] of Object.entries(files)) put(join(top, name), text);
    return top;
  };
  test("the cores are the machine's, and fewer where its group may use fewer", async () => {
    expect(await coresOfTheMachine()).toBe(availableParallelism());
    const cores = (files: Readonly<Record<string, string>>) => coresOfTheMachine({ cgroup: folderWith(files) }, 8);
    expect(await cores({})).toBe(8);
    expect(await cores({ "cpu.max": "max 100000\n" })).toBe(8);
    expect(await cores({ "cpu.max": "250000 100000\n" })).toBe(3);
    expect(await cores({ "cpu.max": "900000 100000\n" })).toBe(8);
    expect(await cores({ "cpu/cpu.cfs_quota_us": "20000\n", "cpu/cpu.cfs_period_us": "100000\n" })).toBe(1);
  });
  test("the memory in use is what the system could not give now, and there is no figure where it says nothing", async () => {
    const used = await memoryInUse(deadlineIn(20_000));
    expect(used).toBeWithin(0, 101);
    if (process.platform === "darwin") {
      const said = Number(/percentage: (\d+)%/.exec(spawnSync("/usr/bin/memory_pressure", [], { encoding: "utf8" }).stdout)?.[1]);
      // Other programs take and give back memory between the two readings.
      expect(Math.abs(100 - said - (used ?? NaN))).toBeLessThanOrEqual(3);
      expect(await memoryInUse(deadlineIn(0))).toBeNull();
    }
    const free = (text: string) => freeOnLinux({ proc: folderWith({ meminfo: text }) });
    expect(await free("MemTotal:       16000000 kB\nMemFree:          100000 kB\nMemAvailable:    3999999 kB\n")).toBe(24);
    expect(await free("MemTotal:       16000000 kB\nMemFree:          100000 kB\n")).toBeNull();
    expect(await free("MemTotal:       0 kB\nMemAvailable:    3999999 kB\n")).toBeNull();
    expect(await freeOnLinux({ proc: fresh() })).toBeNull();
  });
  test("the memory and the free disk are what the system tells another program, in kilobytes", async () => {
    const folder = fresh();
    expect(memoryOfTheMachine()).toBeGreaterThan(1_000_000);
    const said = Number(spawnSync("df", ["-Pk", folder], { encoding: "utf8" }).stdout.trimEnd().split("\n").at(-1)?.split(/ +/)[3]);
    const free = await freeDiskAt(folder);
    expect(said).toBeGreaterThan(0);
    expect(Math.abs((free ?? NaN) - said)).toBeLessThan(10_000_000);
    expect(await freeDiskAt(join(folder, "none"))).toBeNull();
  });
  test("the room a folder takes is what the system tells another program, with no link followed and one file of two names counted once", async () => {
    const [folder, elsewhere] = [fresh(), fresh()];
    put(join(elsewhere, "large"), "x".repeat(3_000_000));
    for (const [name, size] of [["a", 1], ["deep/b", 200_000], ["deep/er/c", 1_000_000]] as const) put(join(folder, name), "x".repeat(size));
    linkSync(join(folder, "deep/er/c"), join(folder, "deep/again"));
    symlinkSync(elsewhere, join(folder, "deep/led"));
    symlinkSync(join(elsewhere, "large"), join(folder, "large"));
    const said = Number(spawnSync("du", ["-sk", folder], { encoding: "utf8" }).stdout.split("\t")[0]);
    expect(said).toBeGreaterThan(1000);
    expect(await roomTakenBy(folder, deadlineIn(20_000))).toEqual({ kilobytes: said, isAll: true });
  });
  test("what nobody may look into and what comes after the time has run out is not counted, and the figure says that it is the least", async () => {
    const folder = fresh();
    for (const [name, size] of [["b", 200_000], ["deep/c", 1_000_000]] as const) put(join(folder, name), "x".repeat(size));
    chmodSync(join(folder, "deep"), 0);
    try {
      const least = await roomTakenBy(folder, deadlineIn(20_000));
      expect([least?.isAll, (least?.kilobytes ?? 0) > 190, (least?.kilobytes ?? 0) < 900]).toEqual([false, true, true]);
    } finally {
      chmodSync(join(folder, "deep"), 0o700);
    }
    const stopped = await roomTakenBy(folder, { ...deadlineIn(0), isPast: () => true });
    expect([stopped?.isAll, (stopped?.kilobytes ?? 900) < 190]).toEqual([false, true]);
    expect(await roomTakenBy(join(folder, "none"), deadlineIn(20_000))).toBeNull();
  });
});

describe("PROBE", () => {
  test("it finds the project's branch, commit and changed files, and leaves nothing behind", async () => {
    const one = worldOf({});
    put(join(one.project, "new.ts"), "a\n");
    const store = await storeOf(one);
    const before = [readdirSync(one.project), readdirSync(store.state.path)];
    const found = await probedNow({ session: SESSION, project: one.project }, store);
    expect(found).toMatchObject({ kind: "readiness-probed", canWrite: { project: true, stateFolder: true }, branch: "work", commit: headOf(one.project), uncommitted: 1, cores: availableParallelism() });
    expect(found.freeDiskKb).toBeGreaterThan(0);
    expect([readdirSync(one.project), readdirSync(store.state.path)]).toEqual(before);
  });
  test("a folder that takes no file is found, each by itself", async () => {
    const one = worldOf({});
    const store = await storeOf(one);
    const canWrite = async (folder: string) => {
      chmodSync(folder, 0o500);
      try { return (await probedNow({ session: SESSION, project: one.project }, store)).canWrite; } finally { chmodSync(folder, 0o700); }
    };
    expect(await canWrite(one.project)).toEqual({ project: false, stateFolder: true });
    expect(await canWrite(store.state.path)).toEqual({ project: true, stateFolder: false });
  });
  test("outside a repository nothing is known of git, and that is no figure", async () => {
    const one = worldOf({ noRun: true });
    const found = await probedNow({ session: SESSION, project: fresh() }, await storeOf(one));
    expect(found).toMatchObject({ canWrite: { project: true }, branch: null, commit: null, uncommitted: null });
  });
  test("another session counts while its core runs, and the one that asks does not", async () => {
    const one = worldOf({});
    const store = await storeOf(one);
    const count = async () => (await probedNow({ session: SESSION, project: one.project }, store)).otherSessions;
    // The world's own session was written by a core that runs no more.
    expect(await count()).toBe(0);
    const core = valueOf(await ownIdentity(deadlineIn(20_000)));
    const living = (session: string) => keepLines(one, [write(sessionRecord, { at: at(3), core, session: idOf("session", session), call: null, override: null, entry: { kind: "turn-started", turn: 1 } })], session);
    living(SESSION);
    expect(await count()).toBe(0);
    living("another");
    expect(await count()).toBe(1);
    // One of which it cannot be told counts too.
    keepLines(one, [lineOf(at(3), { kind: "turn-started", turn: 1 }, "gone")], "gone");
    expect(await count()).toBe(1);
    keepLines(one, ["{}"], "gone");
    expect(await count()).toBe(2);
  });
  test("the last one of the session's own record counts", async () => {
    const one = worldOf({});
    const store = await storeOf(one);
    expect(await lastProbeOf(SESSION, store)).toBeNull();
    const working = { clock, store, over: new AbortController().signal };
    const found = await probedNow({ session: SESSION, project: one.project }, store);
    for (const uncommitted of [3, 4]) expect(await addToSession(SESSION, { ...found, uncommitted }, working)).toEqual({ gave: "done" });
    expect(await lastProbeOf(SESSION, store)).toMatchObject({ uncommitted: 4, commit: headOf(one.project) });
    expect(await lastProbeOf(idOf("session", "another"), store)).toBeNull();
  });
});
