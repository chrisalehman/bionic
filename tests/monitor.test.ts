// The monitor's pass and what it stands on: the readings of the machine and of the files it goes by, the one reading of what a session's
// run is at, and the pass itself with a clock that the test hands in. git is real here, and each world is made for its test alone.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawn } from "node:child_process";
import { chmodSync, mkdirSync, mkdtempSync, realpathSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { commitsSinceOf, isOfTheRelease, isProse, writesProseAlone } from "../payload/ts/domain/landing/changed-paths.ts";
import { clearValue, replaceValue } from "../payload/ts/formats/change.ts";
import { turnRequest } from "../payload/ts/formats/home-store/turn-request.ts";
import { apply, type Working } from "../payload/ts/operations/apply.ts";
import { failsOnUnread, valueAt } from "../payload/ts/operations/kept.ts";
import type { Clock } from "../payload/ts/system/clock.ts";
import { type Look, measureCoresInUse, ofAll, onLinux, type Worked } from "../payload/ts/system/load.ts";
import { changedAt, filesUnder, standing } from "../payload/ts/system/paths.ts";
import { runsWith } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import type { Store } from "../payload/ts/system/store.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, world } from "./start/planted.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { valueOf } from "./support/value-of.ts";

const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "monitor-")));
/** A clock that stands at a moment until it is moved. What waits by it is done once it was moved as far. */
function handed(seconds: number): Clock & { readonly move: (by: number) => void } {
  let now = seconds;
  const waiting: { readonly until: number; readonly work: () => void }[] = [];
  const take = (one: (typeof waiting)[number]): void => { waiting.splice(waiting.indexOf(one), 1); };
  return {
    now: () => at(now), passed: () => now,
    after: (wait, work) => { const one = { until: now + wait, work }; waiting.push(one); return () => take(one); },
    move: (by) => {
      now += by;
      for (const one of waiting.filter(({ until }) => until <= now)) { take(one); one.work(); }
    },
  };
}
/** Puts a file there as it stood at a moment. */
function put(path: string, text: string, seconds: number): void {
  const moment = new Date(1000 * (1_800_000_000 + seconds));
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
  utimesSync(path, moment, moment);
}

// ---- the readings of the system

describe("CORES", () => {
  const looks = (...all: readonly (Worked | null)[]): Look => { const left = [...all]; return async () => left.shift() ?? null; };
  const measured = async (look: Look): Promise<unknown> => {
    const clock = handed(10);
    const found = measureCoresInUse(clock, look);
    for (let turn = 0; turn < 5; turn += 1) await Promise.resolve();
    clock.move(2);
    return await found;
  };
  test("the figure is what two looks two seconds apart add, over the time between them, and is dated by the second", async () => {
    expect(await measured(looks({ used: 100, passed: 50 }, { used: 107, passed: 52 }))).toEqual(succeeded({ at: at(12), cores: 3.5, overSeconds: 2 }));
    expect(await measured(looks({ used: 1, passed: 0 }, { used: 2, passed: 3 }))).toEqual(succeeded({ at: at(12), cores: 0.33, overSeconds: 2 }));
  });
  test.each<readonly [string, readonly (Worked | null)[]]>([
    ["the first look gives nothing", [null, { used: 1, passed: 1 }]], ["the second gives nothing", [{ used: 1, passed: 1 }, null]],
    ["no time was counted between them", [{ used: 1, passed: 1 }, { used: 2, passed: 1 }]], ["the count went back", [{ used: 5, passed: 1 }, { used: 2, passed: 3 }]],
  ])("where %s there is no figure, which is not an idle machine", async (_, all) => expect(await measured(looks(...all))).toEqual(failed({ why: "not-read" })));

  const times = (used: number, idle: number) => ({ times: { user: used, nice: 0, sys: 0, irq: 0, idle } });
  test("the time of all processors is added up, over the time of one", () => {
    expect(ofAll([times(30, 70), times(50, 50)])).toEqual({ used: 80, passed: 100 });
    expect(ofAll([])).toBeNull();
  });
  const linux = (files: Readonly<Record<string, string>>, cores = 8): Promise<Worked | null> => {
    const top = fresh();
    for (const [name, text] of Object.entries(files)) put(join(top, name), text, 0);
    return onLinux(handed(40), { proc: join(top, "proc"), cgroup: join(top, "cgroup") }, cores)();
  };
  const STAT = { "proc/stat": "cpu  100 10 50 700 100 20 20 0 0 0\ncpu0 1 1 1 1\n" };
  test("Linux: the whole machine's count, where nothing limits the group or it may use as many cores", async () => {
    const whole = { used: 200, passed: 125 };
    expect(await linux(STAT)).toEqual(whole);
    expect(await linux({ ...STAT, "cgroup/cpu.max": "max 100000\n", "cgroup/cpu.stat": "usage_usec 9000000\n" })).toEqual(whole);
    expect(await linux({ ...STAT, "cgroup/cpu.max": "800000 100000\n", "cgroup/cpu.stat": "usage_usec 9000000\n" })).toEqual(whole);
  });
  test("Linux: what the group itself used, where it may use fewer, in either form of its files", async () => {
    expect(await linux({ ...STAT, "cgroup/cpu.max": "150000 100000\n", "cgroup/cpu.stat": "usage_usec 9000000\nuser_usec 1\n" })).toEqual({ used: 9, passed: 40 });
    expect(await linux({ ...STAT, "cgroup/cpu/cpu.cfs_quota_us": "200000\n", "cgroup/cpu/cpu.cfs_period_us": "100000\n", "cgroup/cpuacct/cpuacct.usage": "3000000000\n" })).toEqual({ used: 3, passed: 40 });
  });
  test("Linux: a file that is not there or says something else gives no figure", async () => {
    expect(await linux({})).toBeNull();
    expect(await linux({ "proc/stat": "intr 1 2 3\n" })).toBeNull();
    expect(await linux({ ...STAT, "cgroup/cpu.max": "150000 100000\n" })).toBeNull();
  });
  test("the machine this runs on gives a figure", async () => {
    const clock: Clock = { now: () => at(0), passed: () => performance.now() / 1000, after: (_, work) => { const timer = setTimeout(work, 300); return () => clearTimeout(timer); } };
    const found = valueOf(await measureCoresInUse(clock));
    expect(found.cores).toBeGreaterThanOrEqual(0);
    expect(found.overSeconds).toBeGreaterThan(0.2);
  });
});

describe("FILES", () => {
  test("a folder is dated by the newest file under it, and a folder with none has no date", () => {
    const top = fresh();
    expect(filesUnder(top)).toEqual(succeeded({ files: 0, newest: null }));
    put(join(top, "a"), "", 30);
    put(join(top, "b/c"), "", 50);
    put(join(top, "d"), "", 40);
    expect(filesUnder(top)).toEqual(succeeded({ files: 3, newest: at(50) }));
    expect(filesUnder(join(top, "none"))).toMatchObject(failed({ code: "ENOENT" }));
  });
  test("it is looked through eight folders deep and no deeper", () => {
    const top = fresh();
    put(join(top, "1/2/3/4/5/6/7/eighth"), "", 50);
    put(join(top, "1/2/3/4/5/6/7/8/ninth"), "", 90);
    expect(filesUnder(top)).toEqual(succeeded({ files: 1, newest: at(50) }));
  });
  test("of 199 files the newest is known, and from 200 on it is not, however many there are", () => {
    const top = fresh();
    for (let one = 0; one < 199; one += 1) put(join(top, `f${one}`), "", one);
    expect(filesUnder(top)).toEqual(succeeded({ files: 199, newest: at(198) }));
    put(join(top, "g"), "", 500);
    expect(filesUnder(top)).toEqual(succeeded({ files: 200, newest: null }));
    put(join(top, "h"), "", 600);
    expect(filesUnder(top)).toEqual(succeeded({ files: 200, newest: null }));
  });
  test("no link is followed, and a folder that cannot be read is passed over", () => {
    const [top, other] = [fresh(), fresh()];
    put(join(other, "theirs"), "", 90);
    put(join(top, "own"), "", 10);
    put(join(top, "shut/inside"), "", 70);
    symlinkSync(other, join(top, "to-folder"));
    symlinkSync(join(other, "theirs"), join(top, "to-file"));
    chmodSync(join(top, "shut"), 0);
    expect(filesUnder(top)).toEqual(succeeded({ files: 1, newest: at(10) }));
    chmodSync(join(top, "shut"), 0o700);
    expect(filesUnder(top)).toEqual(succeeded({ files: 2, newest: at(70) }));
  });
  test("a file's own change is a moment of the one form", () => {
    const file = join(fresh(), "one");
    put(file, "", 77);
    const there = valueOf(standing(file));
    expect(there === null ? null : changedAt(there)).toBe(at(77));
  });
});

describe("PROCESS", () => {
  const isThere = async (words: string): Promise<boolean> => valueOf(await runsWith(words, deadlineIn(20_000)));
  test("a process is known by words of its command, or by a pattern of them, as long as it runs", async () => {
    const mark = `mark-${process.pid}-of-a-wait`;
    expect(await isThere(mark)).toBe(false);
    const child = spawn(process.execPath, ["-e", "setTimeout(() => {}, 60000)", `${mark}[1]`], { stdio: "ignore" });
    const ended = new Promise((resolve) => child.on("exit", resolve));
    await new Promise((resolve) => child.on("spawn", resolve));
    expect(await isThere(mark)).toBe(true);
    expect(await isThere(`mark-${process.pid}-of-a-(wait|walk)`)).toBe(true);
    expect(await isThere(`${mark}-not`)).toBe(false);
    // What is no pattern is looked for as it stands.
    expect(await isThere(`${mark}[1`)).toBe(true);
    child.kill("SIGKILL");
    await ended;
    expect(await isThere(mark)).toBe(false);
  });
  test("yes or no is all that is given, and where the list was not had neither", async () => {
    expect(await runsWith("bun", deadlineIn(20_000))).toEqual(succeeded(true));
    expect(await runsWith("bun", deadlineIn(0))).toEqual(failed({ why: "deadline", ended: true }));
  });
});

// ---- what a commit changes

describe("PROSE", () => {
  const plain = { documents: null, stated: [] };
  test.each([
    ["CHANGELOG.md", true], ["README.md", true], ["CLAUDE.md", true], [".bionic/docs/plans/a.md", true], [".claude/rules/a/b.md", true], ["tests/timing.tsv", true], ["docs/a/b.md", true],
    ["docs", false], ["docs.ts", false], ["other/README.md", false], ["payload/a.md", false], [".claude/settings.json", false], ["README.mdx", false],
  ])("%s is prose in any project: %p", (path, is) => expect(isProse(path, plain)).toBe(is));
  test("a project names its folder of documents, and paths of its own", () => {
    const own = { documents: "./pages/", stated: ["notes/", "*.txt", "a?.md", "one.rst"] };
    const prose = ["pages/a.ts", "notes/deep/a.sh", "deep/er/b.txt", "ab.md", "one.rst"];
    expect([...prose, "docs/a.md", "abc.md", "one.rst.ts", "x/notes/a.sh"].filter((path) => isProse(path, own))).toEqual(prose);
    expect(isProse("elsewhere/a", { documents: "/elsewhere", stated: [] })).toBe(false);
  });
  test("a release writes these documents, and no other", () => {
    const own = ["CHANGELOG.md", "payload/.claude-plugin/plugin.json", "payload/integrity/rendered.sha256", "payload/commands/a.md", "docs/adrs/001.md"];
    expect([...own, "payload/commands/deep/a.md", "payload/a.ts", "adrs/1.md"].filter(isOfTheRelease)).toEqual(own);
  });
  test("a commit is prose, the release's documents, or code as soon as one path of it is", () => {
    const commit = idOf("commit", "a".repeat(40));
    const all = [["README.md"], [], ["README.md", "payload/commands/a.md"], ["payload/commands/a.md", "a.ts"], ["a.ts"]].map((paths) => ({ commit, paths }));
    expect(commitsSinceOf(all, plain)).toEqual((["prose", "prose", "release-documents", "code", "code"] as const).map((changes) => ({ commit, changes })));
  });
  test("a task writes prose alone where it names files and each is prose", () => {
    const task = (...paths: readonly string[]) => ({ files: paths.map((path) => ({ path, mergeable: false })) });
    expect([task("README.md", "docs/a.md"), task("README.md", "a.ts"), task()].map((one) => writesProseAlone(one, plain))).toEqual([true, false, false]);
  });
});

// ---- the two changes of a file of one value

describe("CHANGES", () => {
  const working = (store: Store): Working => ({ clock: handed(0), store, over: new AbortController().signal });
  const ids = { session: idOf("session", SESSION) };
  const standsAs = (store: Store) => valueAt(turnRequest, ids, store, failsOnUnread);
  test("a value is put in the place of another, whole, and is gone once it was cleared, also a second time", async () => {
    const store = await storeOf(world());
    for (const seconds of [1, 2]) {
      expect(await apply(replaceValue(turnRequest, ids, { at: at(seconds) }), working(store))).toEqual({ gave: "done" });
      expect(await standsAs(store)).toEqual({ at: at(seconds) });
    }
    for (const _ of [1, 2]) {
      expect(await apply(clearValue(turnRequest, ids), working(store))).toEqual({ gave: "done" });
      expect(await standsAs(store)).toBeNull();
    }
  });
  test("of many that put a value at once one stands whole", async () => {
    const store = await storeOf(world());
    const all = Array.from({ length: 20 }, (_, one) => at(one));
    const gave = await Promise.all(all.map((moment) => apply(replaceValue(turnRequest, ids, { at: moment }), working(store))));
    expect(gave.map(({ gave: what }) => what)).toEqual(all.map(() => "done"));
    expect(all).toContain((await standsAs(store))?.at ?? at(-1));
  });
  test("where its folder takes no file the change says so, and nothing throws", async () => {
    const store = await storeOf(world());
    writeFileSync(join(store.state.path, "sessions"), "");
    expect(await apply(replaceValue(turnRequest, ids, { at: at(1) }), working(store))).toMatchObject({ gave: "failed" });
  });
});
