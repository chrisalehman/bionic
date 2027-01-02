// The monitor's pass and what it stands on: the readings of the machine and of the files it goes by, the one reading of what a session's
// run is at, and the pass itself with a clock that the test hands in. git is real here, and each world is made for its test alone.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawn } from "node:child_process";
import { appendFileSync, chmodSync, cpSync, mkdtempSync, readFileSync, realpathSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { commitsSinceOf, isOfTheRelease, isProse, writesProseAlone } from "../payload/ts/domain/landing/changed-paths.ts";
import { newsAndActions } from "../payload/ts/domain/monitor/news-and-actions.ts";
import { clearValue, replaceValue } from "../payload/ts/formats/change.ts";
import { renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { write } from "../payload/ts/formats/format.ts";
import { type MachineSettings, machineSettings } from "../payload/ts/formats/home-store/machine-settings.ts";
import { monitorPass } from "../payload/ts/formats/home-store/monitor-pass.ts";
import { turnRequest } from "../payload/ts/formats/home-store/turn-request.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../payload/ts/formats/records/session-record.ts";
import { type TestRunEntry, testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { coresInUseKept } from "../payload/ts/operations/admission.ts";
import { apply, type Working } from "../payload/ts/operations/apply.ts";
import { failsOnUnread, valueAt } from "../payload/ts/operations/kept.ts";
import { keepCoresInUse, pass, type Send } from "../payload/ts/operations/monitor.ts";
import { briefOf, deliveryNow, whatIsSeen } from "../payload/ts/operations/seen.ts";
import { sessionOf } from "../payload/ts/operations/sessions.ts";
import type { Clock } from "../payload/ts/system/clock.ts";
import { type Look, measureCoresInUse, ofAll, onLinux, type Worked } from "../payload/ts/system/load.ts";
import { changedAt, filesUnder, standing } from "../payload/ts/system/paths.ts";
import { ownIdentity, runsWith } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import type { Store } from "../payload/ts/system/store.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { admissionOf, keepInAdmission, lineIn, slotOf } from "./support/admission-record.ts";
import { git } from "./support/host.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { approvalOfPlan, beginRun, committed, keepBrief, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, runEntriesOf } from "./support/run-on-disk.ts";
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
function putAt(path: string, text: string, seconds: number): void {
  const moment = new Date(1000 * (1_800_000_000 + seconds));
  put(path, text);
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
    for (const [name, text] of Object.entries(files)) putAt(join(top, name), text, 0);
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
    putAt(join(top, "a"), "", 30);
    putAt(join(top, "b/c"), "", 50);
    putAt(join(top, "d"), "", 40);
    expect(filesUnder(top)).toEqual(succeeded({ files: 3, newest: at(50) }));
    expect(filesUnder(join(top, "none"))).toMatchObject(failed({ code: "ENOENT" }));
  });
  test("it is looked through eight folders deep and no deeper", () => {
    const top = fresh();
    putAt(join(top, "1/2/3/4/5/6/7/eighth"), "", 50);
    putAt(join(top, "1/2/3/4/5/6/7/8/ninth"), "", 90);
    expect(filesUnder(top)).toEqual(succeeded({ files: 1, newest: at(50) }));
  });
  test("of 199 files the newest is known, and from 200 on it is not, however many there are", () => {
    const top = fresh();
    for (let one = 0; one < 199; one += 1) putAt(join(top, `f${one}`), "", one);
    expect(filesUnder(top)).toEqual(succeeded({ files: 199, newest: at(198) }));
    putAt(join(top, "g"), "", 500);
    expect(filesUnder(top)).toEqual(succeeded({ files: 200, newest: null }));
    putAt(join(top, "h"), "", 600);
    expect(filesUnder(top)).toEqual(succeeded({ files: 200, newest: null }));
  });
  test("no link is followed, and a folder that cannot be read is passed over", () => {
    const [top, other] = [fresh(), fresh()];
    putAt(join(other, "theirs"), "", 90);
    putAt(join(top, "own"), "", 10);
    putAt(join(top, "shut/inside"), "", 70);
    symlinkSync(other, join(top, "to-folder"));
    symlinkSync(join(other, "theirs"), join(top, "to-file"));
    chmodSync(join(top, "shut"), 0);
    expect(filesUnder(top)).toEqual(succeeded({ files: 1, newest: at(10) }));
    chmodSync(join(top, "shut"), 0o700);
    expect(filesUnder(top)).toEqual(succeeded({ files: 2, newest: at(70) }));
  });
  test("a file's own change is a moment of the one form", () => {
    const file = join(fresh(), "one");
    putAt(file, "", 77);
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
  const working = (store: Store): Working => workingAt(store, 0);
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

// ---- what a pass sees

const TESTS = "sh all-tests.sh";
const CONFIGURATION = `regression-command: ${TESTS}\n`;
const session = idOf("session", SESSION);
type Told = RunEntry["entry"];

/** Two tasks, of which the second waits for the first. */
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Fill it | T1 | 30 | - | b.ts | - |"];
/** The plan of a run whose branch is the project's `main`. */
function planText(base: string, head: readonly string[] = [], tasks: readonly string[] = TASKS): string {
  return [
    "---", "scale: wave", "rigor: single", "working-branch: main", `base-sha: ${base}`, ...head, "---", "## Tasks", "",
    "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    ...tasks, "",
  ].join("\n");
}
interface Setting {
  /** Lines of the plan's head beside the usual ones. */
  readonly head?: readonly string[];
  /** The rows of its tasks, where they are not the usual two. */
  readonly tasks?: readonly string[];
  /** What the run's record holds after the yes to the plan. */
  readonly run?: readonly Told[];
  readonly session?: readonly SessionEntry["entry"][];
  readonly configuration?: string;
}
/** A run at its fourth step, begun at the moment 0. Everything else that is given happened a second later. */
function runUnderWay({ head = [], tasks = TASKS, run = [], session: entries = [], configuration = CONFIGURATION }: Setting = {}): World {
  const one = repositoryWorld();
  put(join(one.project, ".bionic/config.yaml"), configuration);
  beginRun(one, at(0), planText(git(one.project, "rev-parse", "HEAD"), head, tasks));
  keepInRun(one, at(1), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }, ...run]);
  keepLines(one, [lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }), ...entries.map((entry) => lineOf(at(1), entry))]);
  return one;
}
const workingAt = (store: Store, seconds: number) => ({ clock: handed(seconds), store, over: new AbortController().signal });
const seenAt = async (one: World, seconds: number, running: readonly string[] | null = null) =>
  whatIsSeen({ session, running: running === null ? null : new Set(running.map((agent) => idOf("agent", agent))) }, workingAt(await storeOf(one), seconds));
/** What was seen of the session's run, which must be one that was read. */
async function readAt(one: World, seconds: number, running: readonly string[] | null = null) {
  const { of } = await seenAt(one, seconds, running);
  if (of.is !== "read") throw new Error("the run was not read", { cause: of });
  return of.seen;
}
const started = (agentCall: string, task: string | null, brief: string | null = null): SessionEntry["entry"] => ({
  kind: "agent-started", agentCall: idOf("tool-call", agentCall), name: null, role: "implementor", run: idOf("run", RUN),
  task: task === null ? null : idOf("task", task), worktree: null, brief: brief === null ? null : idOf("document", brief),
});
const taskStarted = (task: string, worktree: string | null = null): Told => ({ kind: "task-started", task: idOf("task", task), worktree: worktree === null ? null : idOf("worktree", worktree) });
const landed = (task: string, commit: string): Told => ({ kind: "landed", task: idOf("task", task), commit: idOf("commit", commit), how: "queue" });

describe("WORK", () => {
  const ENTRY = { run: idOf("run", RUN), brief: idOf("document", "b1") };
  /** What is judged of an agent that was started at the moment 100, in a project that holds these files. */
  async function judged(files: Readonly<Record<string, number>>, now: number, turnHasJustEnded: boolean, ...lines: readonly string[]) {
    const one = world();
    const store = await storeOf(one);
    keepBrief(one, "b1", ...lines);
    for (const [path, seconds] of Object.entries(files)) putAt(join(one.project, path), "x", seconds);
    keepLines(one, [lineOf(at(100), started("c1", null, "b1"))]);
    const [entry] = (await sessionOf(session, store)).agents.entries.values();
    const brief = await briefOf(ENTRY, store);
    if (entry === undefined || brief === null) throw new Error("the agent was not read");
    return deliveryNow({ entry, brief, project: one.project, now: at(now), turnHasJustEnded });
  }
  const ASKED = ["Expected artifact: out/a.md", "Progress artifact: record/p.md", "Cadence: 10 minutes"];

  test("a brief is read as it was rendered, and is none where there is none or it says something else", async () => {
    const one = world();
    keepBrief(one, "b1", ...ASKED);
    const store = await storeOf(one);
    expect(await briefOf(ENTRY, store)).toMatchObject({ artifact: { path: "out/a.md" }, progress: "record/p.md", minutesBetweenReports: 10 });
    expect(await briefOf({ ...ENTRY, brief: null }, store)).toBeNull();
    expect(await briefOf({ ...ENTRY, brief: idOf("document", "b2") }, store)).toBeNull();
    const document = join(one.project, ".bionic/state/runs", RUN, "b1/document.md");
    put(document, write(renderedDocument, { head: { document: "continuation" }, body: ASKED.join("\n") }));
    expect(await briefOf(ENTRY, store)).toBeNull();
    put(document, "no head\n");
    expect(await briefOf(ENTRY, store)).toBeNull();
  });
  test("an agent's work is delivered where its artifact was written after its start", async () => {
    expect(await judged({ "out/a.md": 150 }, 200, false, ...ASKED)).toMatchObject({ delivery: { is: "delivered", artifact: "out/a.md" }, process: null, lastSign: at(150) });
    expect(await judged({ "out/a.md": 90 }, 99999, false, ...ASKED)).toMatchObject({ delivery: { is: "owed", because: "older-than-the-start" } });
  });
  test("what it wrote within its time shows that it is at work, unless its turn has just ended", async () => {
    const written = { ".bionic/docs/record/p.md": 500 };
    expect(await judged(written, 1100, false, ...ASKED)).toMatchObject({ delivery: { is: "at-work", because: "missing" }, lastSign: at(500) });
    expect(await judged(written, 1101, false, ...ASKED)).toMatchObject({ delivery: { is: "owed" } });
    expect(await judged(written, 1100, true, ...ASKED)).toMatchObject({ delivery: { is: "owed" } });
    // Before it has written once the time counts from its start.
    expect(await judged({}, 700, false, ...ASKED)).toMatchObject({ delivery: { is: "at-work" }, lastSign: at(100) });
  });
  test("the process it waits for shows it too, whatever has ended", async () => {
    expect(await judged({}, 99999, true, ...ASKED, `Subprocess claim: \`${process.execPath}\``)).toMatchObject({ delivery: { is: "at-work" }, process: { is: "alive" } });
    expect(await judged({}, 99999, true, ...ASKED, "Subprocess claim: `no-such-process-of-anyone`")).toMatchObject({ delivery: { is: "owed" }, process: { is: "dead" } });
  });
  test("where the brief names a file that says it is done, the artifact alone is not enough", async () => {
    const asked = ["Expected artifact: out/a.md", "Done marker: out/done.txt"];
    expect(await judged({ "out/a.md": 150 }, 99999, false, ...asked)).toMatchObject({ delivery: { is: "owed", because: "not-said" } });
    expect(await judged({ "out/a.md": 150, "out/done.txt": 160 }, 99999, false, ...asked)).toMatchObject({ delivery: { is: "delivered" } });
  });
  test("an agent whose brief asks for nothing a file would show is done once its turn has ended, and not while it goes on", async () => {
    expect(await judged({}, 99999, false, "Cadence: 10 minutes")).toMatchObject({ delivery: { is: "owed", because: "not-said" } });
    expect(await judged({}, 99999, true, "Cadence: 10 minutes")).toMatchObject({ delivery: { is: "delivered", artifact: null } });
  });
  test("an artifact that is reached by a way up is none, and a folder counts by what is in it", async () => {
    expect(await judged({ "a.md": 150 }, 99999, false, "Expected artifact: out/../a.md")).toMatchObject({ delivery: { is: "owed", because: "climbs-out" } });
    expect(await judged({ "out/b/c.md": 150 }, 99999, false, "Expected artifact: out/b/")).toMatchObject({ delivery: { is: "delivered" } });
  });
});

describe("SEEN", () => {
  test("a session that no run names sees none, and the one that a run names sees that run", async () => {
    const one = repositoryWorld();
    expect((await seenAt(one, 10)).of).toEqual({ is: "none" });
    beginRun(one, at(0), planText("0a1b2c3"));
    expect((await seenAt(one, 10)).of).toMatchObject({ is: "read", run: RUN });
  });
  test("where the records give the session two runs neither is taken for the one that was meant, and the turn request is taken away", async () => {
    const one = runUnderWay({ session: [LATE] });
    await passAt(one, 61);
    expect(await requestedIn(one)).toBe(at(61));
    cpSync(dirname(keptAt(one, runRecord.place, { run: RUN })), dirname(keptAt(one, runRecord.place, { run: "wave-2" })), { recursive: true });
    expect((await seenAt(one, 62)).of).toEqual({ is: "several", runs: [idOf("run", RUN), idOf("run", "wave-2")] });
    expect(await passAt(one, 62)).toBeNull();
    expect(await requestedIn(one)).toBeNull();
  });
  test("the run, its plan, its agents and its branch are one reading", async () => {
    const one = runUnderWay({ run: [taskStarted("T1")], session: [started("c1", "T1", "b1")] });
    keepBrief(one, "b1", "Expected artifact: out/a.md");
    keepJoin(one, "c1", "a1", at(2));
    const seen = await readAt(one, 30);
    expect(seen).toMatchObject({ now: at(30), interval: 300, reading: { run: RUN, record: "read", plan: "read" }, agents: [{ entry: { task: "T1" }, brief: { artifact: { path: "out/a.md" } }, running: "unknown", hasLanded: false }] });
    expect(seen.work?.tasks).toMatchObject([{ task: "T1", worktree: null }]);
    expect(seen.work?.order).toMatchObject([{ task: "T2", waits: [{ for: "dependency" }] }]);
  });
  test("with the ids the harness still runs an agent is there or gone, and one on no list is named", async () => {
    const one = runUnderWay({ session: [started("c1", null), started("c2", null)] });
    keepJoin(one, "c1", "a1", at(2));
    keepJoin(one, "c2", "a2", at(2));
    const seen = await readAt(one, 30, ["a1", "a9"]);
    expect(seen.agents.map(({ running }) => running)).toEqual(["alive", "dead"]);
    expect(seen.onNoList).toEqual([{ agent: idOf("agent", "a9"), since: at(1), running: "alive", couldBe: [] }]);
    expect((await readAt(one, 30)).onNoList).toEqual([]);
  });
  test("a plan that cannot be read is damage once the principal said yes to it, and before that is being written", async () => {
    const wrong = planText("0a1b2c3").replace("| T1 | 4 | build |", "| T1 | 4 | no-kind |");
    const one = runUnderWay();
    put(planAt(one), wrong);
    expect(await readAt(one, 30)).toMatchObject({ reading: { plan: "not-read" }, work: null });
    const other = repositoryWorld();
    beginRun(other, at(0), wrong);
    expect(await readAt(other, 30)).toMatchObject({ reading: { plan: "read" }, work: null });
  });
  test("a damaged record is seen as one, and what was told of it still counts", async () => {
    const one = runUnderWay({ run: [{ kind: "pending-action-told", action: "x", about: "y" }] });
    appendFileSync(keptAt(one, runRecord.place, { run: RUN }), "\nno entry\n");
    expect((await seenAt(one, 30)).of).toMatchObject({
      is: "damaged", run: RUN, seen: { reading: { record: "not-read" }, run: { pendingActionsTold: [{ action: "x", about: "y" }], approvals: [] }, work: null },
    });
  });
  test("a run whose beginning is gone is absent, and nothing more is said of it", async () => {
    const one = repositoryWorld();
    keepLines(one, [lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) })]);
    expect((await seenAt(one, 30)).of).toEqual({ is: "absent", run: idOf("run", RUN), seen: null });
  });
  test("a setting the principal chose stands over the plan's, and the number of writers counts only where they set it", async () => {
    const places = async (...head: readonly string[]) => (await readAt(runUnderWay({ head }), 30)).work?.free;
    expect(await places("parallel-budget: source=user writers=1")).toBe(1);
    expect(await places("parallel-budget: source=user writers=0")).toBe(0);
    expect(await places("parallel-budget: source=probe writers=0")).toBe(await places());
    const one = runUnderWay({ head: ["regression: 1"] });
    committed(one.project, { "a.ts": "1" });
    expect((await readAt(one, 30)).work?.testRuns.due).toMatchObject({ due: true });
    keepInRun(one, at(2), [{ kind: "setting-chosen", setting: "regression", value: "no", direction: { how: "waiting-reply", reply: idOf("reply", "r1"), said: "no" } }]);
    expect((await readAt(one, 30)).work?.testRuns.due).toEqual({ due: false, why: "never" });
  });
  test("a place is taken by each agent that writes and is at work, and by a task that was begun and has no agent yet", async () => {
    const free = async (setting: Setting, then: (one: World) => void = () => {}) => {
      const one = runUnderWay({ head: ["parallel-budget: source=user writers=2"], ...setting });
      then(one);
      return (await readAt(one, 30)).work?.free;
    };
    const atIt: Setting = { run: [taskStarted("T1")], session: [started("c1", "T1")] };
    expect(await free({})).toBe(2);
    expect(await free(atIt)).toBe(1);
    expect(await free({ run: [taskStarted("T1")] })).toBe(1);
    // Its entry stays until it is closed, and it has ended once its slot was given back.
    const harness = valueOf(await ownIdentity(deadlineIn(20_000)));
    const slot = (holder: typeof harness, ...ends: readonly string[]) => (one: World): void => {
      keepJoin(one, "c1", "a1", at(2));
      keepInAdmission(one, [...slotOf("a1", "message").map((entry) => lineIn(at(2), entry.kind === "slot-requested" ? { ...entry, harness: holder } : entry)), ...ends.map((request) => lineIn(at(3), { kind: "slot-given-back", request: idOf("slot-request", request) }))]);
    };
    expect(await free(atIt, slot(harness))).toBe(1);
    expect(await free(atIt, slot(harness, "slot-a1"))).toBe(2);
    expect(await free(atIt, slot(CORE))).toBe(2);
  });
  test("a worktree of a task is compared with the head of the branch", async () => {
    const one = runUnderWay({ run: [taskStarted("T1", "w1")] });
    const path = keepWorktree(one, "w1", null, at(1));
    const own = committed(path, { "a.ts": "1" });
    expect((await readAt(one, 30)).work?.tasks).toMatchObject([{ task: "T1", worktree: { head: own, isClean: true, ahead: 1 } }]);
    put(join(path, "a.ts"), "2");
    expect((await readAt(one, 30)).work?.tasks).toMatchObject([{ worktree: { isClean: false } }]);
  });
});

// ---- the pass

/** The sender of a test: it keeps what it was given, and says of each why it did not go, or that it went. */
function sender(...answers: readonly (string | null)[]) {
  const sent: string[] = [];
  const left = [...answers];
  const send: Send = async ({ about }) => { sent.push(about.join()); return left.shift() ?? null; };
  return { sent, send };
}
interface Passing {
  readonly send?: Send;
  readonly transcript?: string | null;
}
/** One pass of the session at a moment. */
const passAt = async (one: World, seconds: number, { send = sender().send, transcript = null }: Passing = {}) =>
  pass({ session, transcript }, { ...workingAt(await storeOf(one), seconds), send, longestCall: null });
const requestedIn = async (one: World) => (await valueAt(turnRequest, { session }, await storeOf(one), failsOnUnread))?.at ?? null;
const lastPassOf = async (one: World) => valueAt(monitorPass, { session }, await storeOf(one), failsOnUnread);
const ownFile = (one: World, name: string): string => join(one.project, ".bionic/state/sessions", SESSION, name);
/** Something the session has to do from the first second on. */
const LATE = { kind: "answer-was-late", event: "before-shell-command" } as const;
const LATE_ACTION = `late-answer-is-told ${LATE.event}`;
/** A run in which nothing is to be done: an agent is at its one task that can go on. */
const atWork = (): World => runUnderWay({ run: [taskStarted("T1")], session: [started("c1", "T1")] });

describe("PASS", () => {
  test("before an event has named the session a pass ends at once and reads nothing", async () => {
    const untouched = (): never => { throw new Error("it was read"); };
    const means = { get clock() { return untouched(); }, get store() { return untouched(); }, get over() { return untouched(); }, get send() { return untouched(); }, longestCall: null };
    expect(await pass(null, means)).toBeNull();
    await expect(pass({ session, transcript: null }, means)).rejects.toThrow("it was read");
  });
  test("a pass with something due leaves the turn request and says when the next is, and one with none leaves nothing", async () => {
    const [due, none] = [runUnderWay({ session: [LATE], configuration: "watch-interval: 10m\n" }), atWork()];
    expect(await passAt(due, 61)).toBe(600);
    expect(await requestedIn(due)).toBe(at(61));
    const kept = await lastPassOf(due);
    expect([kept?.at, kept?.pendingActions.includes(LATE_ACTION)]).toEqual([at(61), true]);
    expect(await passAt(none, 61)).toBe(300);
    expect(await requestedIn(none)).toBeNull();
    expect(await lastPassOf(none)).toMatchObject({ at: at(61), pendingActions: [] });
  });
  test("a landed task is news, and no turn is asked for it", async () => {
    const one = runUnderWay({ run: [taskStarted("T1")] });
    keepInRun(one, at(5), [landed("T1", committed(one.project, { "a.ts": "1" })), taskStarted("T2")]);
    keepLines(one, [lineOf(at(6), started("c1", "T2"))]);
    const { news, actions } = newsAndActions(await readAt(one, 200));
    expect([news.map(({ message, about }) => [message.message, about]), actions]).toEqual([[["landed-task-is-told", "T1"]], []]);
    await passAt(one, 200);
    expect([await requestedIn(one), (await lastPassOf(one))?.pendingActions]).toEqual([null, []]);
  });
  test("an action has stood for a minute before a turn is asked for, and a session in its turn is asked for none", async () => {
    const one = runUnderWay({ session: [LATE] });
    await passAt(one, 60);
    expect([await requestedIn(one), (await lastPassOf(one))?.pendingActions.includes(LATE_ACTION)]).toEqual([null, true]);
    const busy = runUnderWay({ session: [LATE, { kind: "turn-started", turn: 1 }] });
    const transcript = join(busy.claudeHome, "transcript.jsonl");
    putAt(transcript, "x", 50);
    await passAt(busy, 950, { transcript });
    expect(await requestedIn(busy)).toBeNull();
    // A turn that has shown nothing for longer than a call can last was interrupted.
    await passAt(busy, 951, { transcript });
    expect(await requestedIn(busy)).toBe(at(951));
  });
  test("a request that stands is never renewed, however old, and is taken away once nothing is due", async () => {
    const one = runUnderWay({ session: [LATE] });
    await passAt(one, 61);
    await passAt(one, 61 + 121);
    expect([await requestedIn(one), (await lastPassOf(one))?.at]).toEqual([at(61), at(182)]);
    keepInRun(one, at(200), [{ kind: "run-closed", how: "finished", reason: null }]);
    await passAt(one, 200);
    expect([await requestedIn(one), (await lastPassOf(one))?.at]).toEqual([null, at(200)]);
  });
  test("a request that cannot be read asks for nothing, and the next takes its place", async () => {
    const one = runUnderWay({ session: [LATE] });
    await passAt(one, 61);
    put(ownFile(one, "turn-request.json"), "{");
    await expect(requestedIn(one)).rejects.toThrow();
    await passAt(one, 70);
    expect(await requestedIn(one)).toBe(at(70));
  });
  test("where the session has no run the request that was left is taken away, and no next pass is told", async () => {
    const one = repositoryWorld();
    await apply(replaceValue(turnRequest, { session }, { at: at(1) }), workingAt(await storeOf(one), 1));
    expect(await requestedIn(one)).toBe(at(1));
    expect(await passAt(one, 10)).toBeNull();
    expect(await requestedIn(one)).toBeNull();
  });
  test("a run that cannot be read is an action, for what nobody can read goes on nowhere", async () => {
    const one = runUnderWay();
    appendFileSync(keptAt(one, runRecord.place, { run: RUN }), "\nno entry\n");
    await passAt(one, 61);
    expect([await requestedIn(one), (await lastPassOf(one))?.pendingActions]).toEqual([at(61), [`run-can-be-read ${RUN}`]]);
  });
  test("two passes one after the other each work it out anew: the second does not read what the first kept", async () => {
    const one = runUnderWay({ session: [LATE] });
    await passAt(one, 61);
    const first = await lastPassOf(one);
    put(ownFile(one, "monitor.json"), "{");
    await expect(lastPassOf(one)).rejects.toThrow();
    await passAt(one, 62);
    const second = await lastPassOf(one);
    expect([first?.at, second?.at]).toEqual([at(61), at(62)]);
    expect(second?.pendingActions).toEqual(first?.pendingActions);
  });
});

describe("SLOTS", () => {
  const stands = (one: World) => { const { standing, entries } = admissionOf(one); return [standing, entries.filter(({ kind }) => kind === "slot-given-back").length]; };
  test("the slot of an agent whose entry is closed is given back once, and one whose entry is open keeps it", async () => {
    const one = runUnderWay({ session: [started("c1", null), started("c2", null)] });
    keepJoin(one, "c1", "a1", at(2));
    keepJoin(one, "c2", "a2", at(2));
    keepInAdmission(one, [...slotOf("a1", "start"), ...slotOf("a2", "start")].map((entry) => lineIn(at(2), entry)));
    await passAt(one, 30);
    expect(stands(one)).toEqual([["slot-a1", "slot-a2"], 0]);
    keepLines(one, [lineOf(at(31), { kind: "agent-entry-closed", agentCall: idOf("tool-call", "c1"), how: "closed" })]);
    await passAt(one, 40);
    expect(stands(one)).toEqual([["slot-a2"], 1]);
    await passAt(one, 50);
    expect(stands(one)).toEqual([["slot-a2"], 1]);
    // Another that ends it a second time changes nothing.
    keepInAdmission(one, [lineIn(at(51), { kind: "slot-given-back", request: idOf("slot-request", "slot-a1") })]);
    await passAt(one, 60);
    expect(stands(one)).toEqual([["slot-a2"], 2]);
  });
  test("it is given back where the session has no run too", async () => {
    const one = repositoryWorld();
    keepLines(one, [lineOf(at(1), started("c1", null)), lineOf(at(3), { kind: "agent-entry-closed", agentCall: idOf("tool-call", "c1"), how: "ended" })]);
    keepJoin(one, "c1", "a1", at(2));
    keepInAdmission(one, slotOf("a1", "start").map((entry) => lineIn(at(2), entry)));
    expect(stands(one)).toEqual([["slot-a1"], 0]);
    await passAt(one, 30);
    expect(stands(one)).toEqual([[], 1]);
  });
});

describe("TEST RUNS", () => {
  const RUN_ACTION = "full-test-run-is-told";
  /** The session's shell has shown that it reports a failure, so that a run that passed there counts. */
  const SHOWN: SessionEntry["entry"] = { kind: "failure-shown", shellCall: idOf("tool-call", "s1"), exitLine: "Exit code 1" };
  /** The record of one run of the whole test command at this commit, and how it was reported. Null where it was not. */
  function keepTestRun(one: World, commit: string, seconds: number, as: "passed" | "failed" | null): void {
    const state = { commit: idOf("commit", commit), clean: true };
    const line = (entry: TestRunEntry["entry"]): string => write(testRuns, { at: at(seconds), core: CORE, session, call: idOf("tool-call", "t1"), override: null, entry });
    put(keptAt(one, testRuns.place, { worktree: "w1" }), [
      line({ kind: "test-run-intended", command: maskCommand({ raw: TESTS }), configuration: digestOf(new Uint8Array(readFileSync(join(one.project, ".bionic/config.yaml")))), state }),
      ...(as !== null ? [line({ kind: "test-run-reported", report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" }, ran: maskCommand({ raw: TESTS }), state })] : []),
    ].map((text) => `\n${text}`).join(""));
  }
  const dueIn = async (one: World, seconds: number) => (await readAt(one, seconds)).work?.testRuns.due;
  /** A run whose first task has landed in this commit. */
  function withALanding(tasks?: readonly string[]): { readonly one: World; readonly merged: string } {
    const one = runUnderWay({ head: ["regression: 1"], ...(tasks === undefined ? {} : { tasks }), run: [taskStarted("T1")], session: [SHOWN] });
    const merged = committed(one.project, { "a.ts": "1" });
    keepInRun(one, at(5), [landed("T1", merged)]);
    return { one, merged };
  }

  test("after a merge with no full test run on its commit a turn is asked for it, and after that run none is", async () => {
    const { one, merged } = withALanding();
    await passAt(one, 66);
    expect([await requestedIn(one), (await lastPassOf(one))?.pendingActions]).toEqual([at(66), [`${RUN_ACTION} ${merged}`]]);
    keepTestRun(one, merged, 100, "passed");
    // An agent is at the second task, so that nothing else is due.
    keepInRun(one, at(101), [taskStarted("T2")]);
    keepLines(one, [lineOf(at(101), started("c1", "T2"))]);
    await passAt(one, 300);
    expect([await requestedIn(one), (await lastPassOf(one))?.pendingActions, await dueIn(one, 300)]).toEqual([null, [], { due: false, why: "ran-here" }]);
  });
  test("while the run goes on none is asked for, and one whose turn is over was broken off", async () => {
    const { one, merged } = withALanding();
    keepLines(one, [lineOf(at(90), { kind: "turn-started", turn: 1 })]);
    keepTestRun(one, merged, 100, null);
    expect(await dueIn(one, 120)).toEqual({ due: false, why: "under-way" });
    keepLines(one, [lineOf(at(130), { kind: "turn-ended", turn: 1 })]);
    expect(await dueIn(one, 140)).toMatchObject({ due: true, commit: merged, command: TESTS });
  });
  test("what changes prose alone owes none, and the next commit of code does", async () => {
    const { one, merged } = withALanding();
    keepTestRun(one, merged, 100, "passed");
    committed(one.project, { "README.md": "1" });
    expect(await dueIn(one, 120)).toEqual({ due: false, why: "no-landing-since" });
    const code = committed(one.project, { "b.ts": "1" });
    expect(await dueIn(one, 120)).toMatchObject({ due: true, commit: code });
  });
  const BROKEN = "tests/pond.test.ts";
  /** What is to be done for a full test run that failed in one test, which a later task may name. */
  async function afterAFailure(tasks?: readonly string[], ...more: readonly ((commit: string) => Told)[]) {
    const { one, merged } = withALanding(tasks);
    keepTestRun(one, merged, 100, "failed");
    const recorded = (name: string, failed: readonly string[], value: string): Told => ({ kind: "evidence-recorded", step: 4, name, value, failed: [...failed], commit: idOf("commit", merged), file: null });
    keepInRun(one, at(101), [recorded("full-test-run", [BROKEN], "1 failed"), ...more.map((entry) => entry(merged))]);
    const seen = await readAt(one, 120);
    return { due: seen.work?.testRuns.due, mends: newsAndActions(seen).actions.flatMap(({ message }) => (message.message === "failed-test-run-is-mended" ? [message.facts.failed] : [])) };
  }
  test("a test that failed is to be mended until a task names it, and one that failed before the run is not", async () => {
    expect(await afterAFailure()).toEqual({ due: { due: false, why: "ran-here" }, mends: [[BROKEN]] });
    expect(await afterAFailure([TASKS[0] ?? "", `| T2 | 4 | build | Mend it | T1 | 30 | - | ${BROKEN} | - |`])).toMatchObject({ mends: [] });
    expect(await afterAFailure(undefined, (commit) => ({ kind: "evidence-recorded", step: 4, name: "earlier-failure", value: BROKEN, failed: [], commit: idOf("commit", commit), file: null }))).toMatchObject({ mends: [] });
  });
  test("a head the principal waived the full test run for owes none", async () => {
    const { one, merged } = withALanding();
    expect(await dueIn(one, 120)).toMatchObject({ due: true });
    keepInRun(one, at(101), [{ kind: "waiver-given", of: "full-test-run", commit: idOf("commit", merged), reason: "a trial", direction: { how: "waiting-reply", reply: idOf("reply", "r1"), said: "waive" } }]);
    expect(await dueIn(one, 120)).toEqual({ due: false, why: "no-landing-since" });
  });
  test("while an agent that writes is at work, or left its work, the run that is due waits for it", async () => {
    const { one } = withALanding();
    keepInRun(one, at(6), [taskStarted("T2")]);
    keepLines(one, [lineOf(at(7), started("c1", "T2"))]);
    expect((await readAt(one, 120)).work?.testRuns.work).toEqual({ atWork: ["c1"], ended: [] });
    keepLines(one, [lineOf(at(8), { kind: "agent-entry-closed", agentCall: idOf("tool-call", "c1"), how: "ended" })]);
    expect((await readAt(one, 120)).work?.testRuns.work).toEqual({ atWork: [], ended: ["c1"] });
    keepLines(one, [lineOf(at(9), started("c2", "T2"))]);
    expect((await readAt(one, 120)).work?.testRuns.work).toEqual({ atWork: ["c2"], ended: [] });
  });
  const reviewOf = (question: string, commit: string, result: "pass" | "fail"): Told =>
    ({ kind: "review-recorded", question, commit: idOf("commit", commit), reviewer: null, file: "/none/review.md", digest: digestOf(new Uint8Array()), result });
  const waiverOf = (question: string, commit: string): Told =>
    ({ kind: "waiver-given", of: question, commit: idOf("commit", commit), reason: "a trial", direction: { how: "waiting-reply", reply: idOf("reply", "r1"), said: "waive" } });
  const LAST = "| T8 | 6 | test | Look once more | T1 | 30 | - | - | - |";
  const READ = "| T9 | 6 | review | Read it · questions: evidence | T1 | 30 | - | - | - |";
  /** What each task that did not start waits for, in a run whose first task has landed and was tested. */
  const waitsIn = async (one: World) =>
    Object.fromEntries((await readAt(one, 120)).work?.order.map(({ task, waits }) => [String(task), waits.map((wait) => (wait.for === "dependency" ? wait.dependency.on : wait.for))]) ?? []);
  test("a question of the reviews that failed holds the last test until the principal waives it", async () => {
    const { one, merged } = withALanding([TASKS[0] ?? "", LAST, READ]);
    keepTestRun(one, merged, 100, "passed");
    keepInRun(one, at(101), [{ kind: "step-taken", step: 6 }, waiverOf("adversarial", merged), waiverOf("structure", merged), reviewOf("evidence", merged, "fail")]);
    expect(await waitsIn(one)).toEqual({ T8: ["reviews"], T9: ["code"] });
    keepInRun(one, at(102), [waiverOf("evidence", merged)]);
    expect(await waitsIn(one)).toEqual({ T8: [], T9: ["code"] });
  });
  /** A review of the whole branch up to a commit, with its page on the disk. */
  function readAs(one: World, question: string, commit: string, result: "pass" | "fail", name = question): Told {
    const page = join(one.project, `.bionic/docs/record/${name}.md`);
    put(page, `reviewed: ${git(one.project, "rev-parse", `${commit}~1`)}..${commit}\nquestion: ${question}\nresult: ${result}\nscope: whole\ncauses: 0\n`);
    return { kind: "review-recorded", question, commit: idOf("commit", commit), reviewer: null, file: page, digest: digestOf(new Uint8Array(readFileSync(page))), result };
  }
  test("a review that passed is to be read again once code has landed after it, and not for prose", async () => {
    const { one, merged } = withALanding([TASKS[0] ?? "", READ]);
    keepTestRun(one, merged, 100, "passed");
    keepInRun(one, at(101), [{ kind: "step-taken", step: 6 }, readAs(one, "evidence", merged, "pass")]);
    expect(await waitsIn(one)).toEqual({ T9: ["code"] });
    committed(one.project, { "README.md": "1" });
    expect(await waitsIn(one)).toEqual({ T9: ["code"] });
    keepTestRun(one, committed(one.project, { "b.ts": "1" }), 110, "passed");
    expect(await waitsIn(one)).toEqual({ T9: [] });
  });
  test("a question whose page says that it failed holds the last test, until the principal waives it or a later reading passes", async () => {
    for (const answer of ["waiver", "reading"] as const) {
      const { one, merged } = withALanding([TASKS[0] ?? "", LAST, READ]);
      keepTestRun(one, merged, 100, "passed");
      keepInRun(one, at(101), [{ kind: "step-taken", step: 6 }, readAs(one, "adversarial", merged, "pass"), readAs(one, "structure", merged, "pass"), readAs(one, "evidence", merged, "fail")]);
      expect((await waitsIn(one))["T8"]).toEqual(["reviews"]);
      keepInRun(one, at(102), [answer === "waiver" ? waiverOf("evidence", merged) : readAs(one, "evidence", merged, "pass", "evidence-again")]);
      expect((await waitsIn(one))["T8"]).toEqual([]);
    }
  });
  test("a question that was waived is to be read once code has landed after that, and not for prose", async () => {
    const { one, merged } = withALanding([TASKS[0] ?? "", READ]);
    keepTestRun(one, merged, 100, "passed");
    keepInRun(one, at(101), [{ kind: "step-taken", step: 6 }]);
    expect(await waitsIn(one)).toEqual({ T9: [] });
    keepInRun(one, at(102), [waiverOf("evidence", merged)]);
    expect(await waitsIn(one)).toEqual({ T9: ["code"] });
    committed(one.project, { "README.md": "1" });
    expect(await waitsIn(one)).toEqual({ T9: ["code"] });
    keepTestRun(one, committed(one.project, { "b.ts": "1" }), 110, "passed");
    expect(await waitsIn(one)).toEqual({ T9: [] });
  });
  test("a question waived at the commit the run began from covers what needs no reading since, and no code", async () => {
    const one = runUnderWay({ head: ["regression: 1"], tasks: ["| T1 | 4 | doc | Tell of it | - | 30 | - | README.md | - |", LAST], run: [taskStarted("T1")], session: [SHOWN] });
    const began = git(one.project, "rev-parse", "HEAD");
    const told = committed(one.project, { "README.md": "1" });
    keepTestRun(one, told, 100, "passed");
    keepInRun(one, at(101), [landed("T1", told), { kind: "step-taken", step: 6 }, ...["evidence", "adversarial", "structure"].map((question) => waiverOf(question, began))]);
    expect(await waitsIn(one)).toEqual({ T8: [] });
    keepTestRun(one, committed(one.project, { "a.ts": "1" }), 110, "passed");
    expect(await waitsIn(one)).toEqual({ T8: ["reviews"] });
  });
  test("while a page was not read nobody knows what its review came to: it holds code that waits for it, and prose goes on", async () => {
    const { one, merged } = withALanding([TASKS[0] ?? "", READ, "| T3 | 7 | doc | Tell of it | T9 | 30 | - | pond.ts | - |", "| T4 | 7 | doc | List it | T9 | 30 | - | CHANGELOG.md | - |"]);
    keepTestRun(one, merged, 100, "passed");
    for (const result of ["fail", "pass"] as const) {
      keepInRun(one, at(101), [{ kind: "step-taken", step: 7 }, reviewOf("evidence", merged, result)]);
      expect(await waitsIn(one)).toMatchObject({ T9: ["code"], T3: ["task"], T4: [] });
    }
    expect(newsAndActions(await readAt(one, 120)).actions.map(({ message, about }) => [message.message, about])).toEqual([["ready-task-is-started", "T4"]]);
  });
  test.each(["docs", ".bionic/docs", null])("a document of the plan is found where its pointer leads, in %p, and its approval stands until it changes", async (folder) => {
    const [requirements, design] = ["a.requirements.md", "a.spec.md"].map((name) => `${folder === null ? "" : `${folder}/`}specs/${name}`);
    const one = runUnderWay({ head: [`requirements: ${requirements}`, `spec: ${design}`], tasks: ["| T1 | 4 | build | Dig the pond | approval:step1, approval:step2 | 30 | - | a.ts | - |"] });
    const waits = async () => (await readAt(one, 30)).work?.order.flatMap(({ waits: all }) => all.map((wait) => (wait.for === "dependency" && wait.dependency.on === "approval" ? wait.dependency.name : wait.for)));
    expect(await waits()).toEqual(["step1", "step2"]);
    for (const [step, pointer] of [["step1", requirements], ["step2", design]] as const) {
      const file = join(one.project, folder === null ? ".bionic/docs" : "", pointer ?? "");
      put(file, step);
      const [reply, digest] = [idOf("reply", step), digestOf(new Uint8Array(readFileSync(file)))];
      keepInRun(one, at(2), [
        { kind: "reply-awaited", reply, turn: 1, digest, replies: ["approve"], sentence: "May it be built?", replyLine: "approve" }, { kind: "reply-shown", reply },
        { kind: "approval-given", of: step, documents: [digest], commit: null, early: false, number: null, direction: { how: "waiting-reply", reply, said: "approve" } },
      ]);
    }
    expect(await waits()).toEqual([]);
    put(join(one.project, folder === null ? ".bionic/docs" : "", design ?? ""), "changed");
    expect(await waits()).toEqual(["step2"]);
  });
  test("a folder of documents with its whole path is known by its place on the disk, whatever it is called", async () => {
    const { one, merged } = withALanding();
    const settings = join(one.project, ".bionic/config.yaml");
    const other = join(dirname(one.project), "other-name");
    symlinkSync(one.project, other);
    const afterPages = async (folder: string) => {
      put(settings, `${CONFIGURATION}docs-tracked: ${folder}\n`);
      keepTestRun(one, merged, 100, "passed");
      return dueIn(one, 120);
    };
    const pages = committed(one.project, { "pages/a.ts": "1" });
    for (const project of [one.project, other]) expect(await afterPages(join(project, "pages"))).toEqual({ due: false, why: "no-landing-since" });
    expect(await afterPages(join(dirname(one.project), "pages"))).toMatchObject({ due: true, commit: pages });
  });
});

describe("NOTIFICATIONS", () => {
  const TO: NonNullable<MachineSettings["notifications"]> = { topicFile: "/none/topic", topicName: "TOPIC", titlePrefix: "", reader: { is: "confirmed", topic: digestOf(new Uint8Array()) } };
  const question = (id: string): Told => ({ kind: "open-question-asked", question: idOf("open-question", id), words: `May ${id}?`, about: null });
  async function withPhone(one: World): Promise<World> {
    await apply(replaceValue(machineSettings, {}, { sharePercent: 50, coresKeptBack: 1, notifications: TO }), workingAt(await storeOf(one), 0));
    return one;
  }
  const notified = (one: World) => runEntriesOf(one).filter(({ kind }) => kind === "notification-sent");
  const sentOf = (id: string, failure: string | null): Told => ({ kind: "notification-sent", about: `question ${id}`, failure });

  test("each is recorded by what it is about as soon as it was tried, and is sent once", async () => {
    const one = await withPhone(runUnderWay({ run: [question("q1"), question("q2")] }));
    const phone = sender();
    await passAt(one, 10, phone);
    await passAt(one, 20, phone);
    expect(phone.sent).toEqual(["question q1", "question q2"]);
    expect(notified(one)).toEqual([sentOf("q1", null), sentOf("q2", null)]);
  });
  test("nothing is sent of a run that is closed, nor once the pass is no longer wanted", async () => {
    const closed = await withPhone(runUnderWay({ run: [question("q1")] }));
    keepInRun(closed, at(5), [{ kind: "run-closed", how: "finished", reason: null }]);
    const phone = sender();
    await passAt(closed, 10, phone);
    expect([phone.sent, (await lastPassOf(closed))?.at]).toEqual([[], at(10)]);
    const one = await withPhone(runUnderWay({ run: [question("q1"), question("q2")] }));
    await expect(pass({ session, transcript: null }, { ...workingAt(await storeOf(one), 10), over: AbortSignal.abort(), send: phone.send, longestCall: null })).rejects.toThrow("no longer wanted");
    expect(phone.sent).toEqual([]);
    const wanted = new AbortController();
    const send: Send = async (notification) => { wanted.abort(); return phone.send(notification); };
    await expect(pass({ session, transcript: null }, { ...workingAt(await storeOf(one), 10), over: wanted.signal, send, longestCall: null })).rejects.toThrow("no longer wanted");
    expect(phone.sent).toEqual(["question q1"]);
  });
  test("after one that did not go the others wait for the next pass", async () => {
    const one = await withPhone(runUnderWay({ run: [question("q1"), question("q2")] }));
    const phone = sender("no network");
    await passAt(one, 10, phone);
    expect([phone.sent, notified(one)]).toEqual([["question q1"], [sentOf("q1", "no network")]]);
    await passAt(one, 20, phone);
    expect(phone.sent).toEqual(["question q1", "question q1", "question q2"]);
  });
  test("where no phone is set up nothing is sent, and where the settings are damaged the turn is asked for and the fault is told", async () => {
    const one = runUnderWay({ run: [question("q1")], session: [LATE] });
    const phone = sender();
    await passAt(one, 10, phone);
    put(join(one.claudeHome, "bionic-3/settings.json"), "{");
    await expect(passAt(one, 61, phone)).rejects.toThrow("the monitor's pass was not made whole");
    expect([phone.sent, await requestedIn(one), (await lastPassOf(one))?.at]).toEqual([[], at(61), at(61)]);
  });
});

describe("LOAD", () => {
  /** Of a machine on which three cores are at work at each look. */
  function threeAtWork(): Look {
    let looks = 0;
    return async () => { looks += 1; return { used: looks * 3, passed: looks }; };
  }
  test("nobody waits for a measuring: while one goes on the figure that was kept last is there at once, with its time", async () => {
    const store = await storeOf(world());
    const means = workingAt(store, 10);
    const look = threeAtWork();
    expect(await coresInUseKept(store)).toBeNull();
    const first = keepCoresInUse(means, look);
    await Promise.resolve();
    means.clock.move(2);
    await first;
    const kept = { at: at(12), cores: 3, overSeconds: 2 };
    expect(await coresInUseKept(store)).toEqual(kept);
    // The clock stands while the figure is read, so the second measuring cannot have ended before.
    means.clock.move(100);
    const second = keepCoresInUse(means, look);
    expect(await coresInUseKept(store)).toEqual(kept);
    means.clock.move(2);
    await second;
    expect(await coresInUseKept(store)).toEqual({ ...kept, at: at(114) });
  });
  test("a measuring that gives nothing leaves the last figure, and a pass measures nothing", async () => {
    const one = runUnderWay();
    const store = await storeOf(one);
    const means = workingAt(store, 10);
    const first = keepCoresInUse(means, threeAtWork());
    await Promise.resolve();
    means.clock.move(2);
    await first;
    const second = keepCoresInUse(means, async () => null);
    await Promise.resolve();
    means.clock.move(2);
    await second;
    expect(await coresInUseKept(store)).toMatchObject({ at: at(12), cores: 3 });
    // The clock of a pass stands, so one that waited for a measuring would not end.
    await passAt(one, 100);
    expect([(await lastPassOf(one))?.at, (await coresInUseKept(store))?.at]).toEqual([at(100), at(12)]);
  });
});
