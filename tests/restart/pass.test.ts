// The timers of the core with a clock the test hands in: when a pass is made, that one is made at a time, what becomes of one that takes
// too long or meets a fault, and that all of it ends with the core. The run, its git and the store are real.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawn } from "node:child_process";
import { dirname, join } from "node:path";
import { failed, succeeded } from "../../payload/ts/core/result.ts";
import { clearValue } from "../../payload/ts/formats/change.ts";
import { coresInUse } from "../../payload/ts/formats/home-store/cores-in-use.ts";
import { turnRequest } from "../../payload/ts/formats/home-store/turn-request.ts";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { apply } from "../../payload/ts/operations/apply.ts";
import { failsOnUnread, valueAt } from "../../payload/ts/operations/kept.ts";
import type { Send } from "../../payload/ts/operations/monitor.ts";
import { setTimers } from "../../payload/ts/operations/monitor-timers.ts";
import type { Look } from "../../payload/ts/system/load.ts";
import { idOf } from "../formats/samples.ts";
import { SHIPPED, storeOf, WITH_BUN, type World } from "../start/planted.ts";
import { atWork, handed, lastPassOf, LATE, LATE_ACTION, ownFile, question, requestedIn, runUnderWay, sender, session, type Told, withPhone, workingAt } from "../support/monitored-run.ts";
import { keepLines, lineOf } from "../support/recorded-session.ts";
import { keepInRun, put } from "../support/run-on-disk.ts";
import { at } from "../support/rule-cases.ts";

interface Given {
  readonly send?: Send;
  readonly look?: Look;
  /** Null where no event has named the session yet. */
  readonly named?: "main-thread" | "agent" | null;
}
/** A core that has just started in this world, at the moment 0, and whose session an event has named. */
async function started(one: World, { send = sender().send, look = async () => null, named = "main-thread" }: Given = {}) {
  const [clock, core] = [handed(0), new AbortController()];
  const timers = await setTimers({ clock, store: await storeOf(one), over: core.signal, project: { folder: one.project, gitFolder: succeeded(one.git), claudeHome: one.claudeHome }, send, longestCall: null, look });
  const heard = (by: "main-thread" | "agent", transcript: string | null = null): void => timers({ session, transcript, agent: by === "agent" ? idOf("agent", "a1") : null });
  if (named !== null) heard(named);
  return { clock, heard, end: () => core.abort() };
}
/** Waits until something is so. What a pass does is done by real programs and files, so no number of turns of the loop is enough. */
async function until(is: () => boolean | Promise<boolean>): Promise<void> {
  for (const began = performance.now(); !(await is());) {
    if (performance.now() - began > 30_000) throw new Error("it did not come to be so");
    await new Promise((resolve) => { setTimeout(resolve, 5); });
  }
}
/** A pass that has left its file, or read nothing, has then only to end, which takes no program and no file. */
const ended = (): Promise<void> => new Promise((resolve) => { setTimeout(resolve, 5); });
/** Waits until the pass of a moment has left its file, and gives that. */
async function passOf(one: World, seconds: number) {
  await until(async () => (await lastPassOf(one))?.at === at(seconds));
  const kept = await lastPassOf(one);
  await ended();
  return kept;
}
/** A sender that keeps a pass waiting until it is let go, and holds nothing any more from then on. */
function held() {
  let count = 0;
  let isHeld = true;
  const waiting: (() => void)[] = [];
  const send: Send = async () => {
    count += 1;
    if (isHeld) await new Promise<void>((resolve) => { waiting.push(resolve); });
    return null;
  };
  return { send, count: () => count, letGo: () => { isHeld = false; for (const go of waiting) go(); } };
}
const settings = ({ claudeHome }: World): string => join(claudeHome, "bionic-3/settings.json");

describe("PASS", () => {
  const TIMEOUT = 60_000;
  test("a pass is made each time the configured interval has passed, and none before an event has named the session", async () => {
    const one = runUnderWay({ session: [LATE], configuration: "watch-interval: 10m\n" });
    const { clock, heard } = await started(one, { named: null });
    clock.move(600);
    await ended();
    heard("main-thread");
    clock.move(599);
    clock.move(1);
    const made = await passOf(one, 1200);
    expect([made?.pendingActions.includes(LATE_ACTION), made?.failed]).toEqual([true, null]);
    expect(await requestedIn(one)).toBe(at(1200));
    clock.move(600);
    expect(await passOf(one, 1800)).toMatchObject({ failed: null });
  }, TIMEOUT);
  test("a project whose git folder is not known has the usual interval, and its core starts all the same", async () => {
    const one = runUnderWay({ configuration: "watch-interval: 10m\n" });
    const clock = handed(0);
    const core = new AbortController();
    const project = { folder: one.project, gitFolder: failed({ path: one.git, code: "EACCES" }), claudeHome: one.claudeHome };
    const timers = await setTimers({ clock, store: await storeOf(one), over: core.signal, project, send: sender().send, longestCall: null, look: async () => null });
    timers({ session });
    clock.move(300);
    expect(await passOf(one, 300)).toMatchObject({ failed: null });
    core.abort();
  }, TIMEOUT);
  test("an interval that was changed is taken from the next pass on", async () => {
    const one = atWork();
    const { clock } = await started(one);
    put(join(one.project, ".bionic/config.yaml"), "watch-interval: 1m\n");
    clock.move(300);
    await passOf(one, 300);
    clock.move(300);
    await passOf(one, 600);
    clock.move(60);
    expect(await passOf(one, 660)).toMatchObject({ failed: null });
  }, TIMEOUT);
  test("a firing while a pass runs is skipped, and the next one after it makes a pass", async () => {
    const one = await withPhone(runUnderWay({ run: [question("q1")] }));
    const phone = held();
    const { clock } = await started(one, { send: phone.send });
    clock.move(300);
    await until(() => phone.count() === 1);
    clock.move(300);
    // A second pass would come to the same question, and has far longer for it here than the first took.
    await new Promise((resolve) => { setTimeout(resolve, 2000); });
    expect(phone.count()).toBe(1);
    phone.letGo();
    // The pass began at 300 and is at its end at 600, and none began then.
    await passOf(one, 600);
    clock.move(299);
    expect((await lastPassOf(one))?.at).toBe(at(600));
    clock.move(1);
    expect(await passOf(one, 900)).toMatchObject({ failed: null });
  }, TIMEOUT);
  test("a pass past its stated time is given up and changes nothing any more, and the next starts afresh", async () => {
    const one = await withPhone(runUnderWay({ run: [question("q1")] }));
    const phone = held();
    const { clock } = await started(one, { send: phone.send });
    clock.move(300);
    await until(() => phone.count() === 1);
    clock.move(899);
    expect(await lastPassOf(one)).toBeNull();
    clock.move(1);
    expect(await passOf(one, 1200)).toMatchObject({ pendingActions: [], failed: { passes: 1, why: "too-long" } });
    phone.letGo();
    clock.move(300);
    // What the one given up would have recorded is not there, so the question is sent again.
    await until(() => phone.count() === 2);
    expect(await passOf(one, 1500)).toMatchObject({ failed: null });
  }, TIMEOUT);
  test("nothing of one pass is read by the next, nor by the first of a core started again", async () => {
    const one = runUnderWay({ session: [LATE] });
    const first = await started(one);
    first.clock.move(300);
    const found = await passOf(one, 300);
    put(ownFile(one, "monitor.json"), "{");
    first.clock.move(300);
    await until(async () => lastPassOf(one).then((kept) => kept !== null, () => false));
    expect(await passOf(one, 600)).toMatchObject({ pendingActions: found?.pendingActions });
    first.end();
    const second = await started(one);
    second.clock.move(300);
    expect(await passOf(one, 300)).toMatchObject({ core: found?.core, pendingActions: found?.pendingActions, failed: null });
  }, TIMEOUT);

  test("three passes that failed one after another are told once, and again after one was whole", async () => {
    const one = await withPhone(atWork());
    const { clock } = await started(one);
    const whole = await Bun.file(settings(one)).text();
    let moment = 0;
    const next = async () => { clock.move(300); moment += 300; return (await passOf(one, moment))?.failed?.passes ?? 0; };
    const asked = () => requestedIn(one);
    const takeAway = async () => apply(clearValue(turnRequest, { session }), workingAt(await storeOf(one), moment));
    put(settings(one), "{");
    expect([await next(), await next(), await asked()]).toEqual([1, 2, null]);
    expect([await next(), await asked()]).toEqual([3, at(900)]);
    const failure = (await lastPassOf(one))?.failed;
    expect([failure?.why, failure?.fault.includes("settings.json")]).toEqual(["fault", true]);
    await takeAway();
    expect([await next(), await asked()]).toEqual([4, null]);
    put(settings(one), whole);
    expect(await next()).toBe(0);
    put(settings(one), "{");
    expect([await next(), await next(), await asked()]).toEqual([1, 2, null]);
    expect([await next(), await asked()]).toEqual([3, at(moment)]);
  }, TIMEOUT);
  test("a session in its turn is asked for none when passes fail, and is once the turn is over", async () => {
    const one = await withPhone(atWork());
    keepLines(one, [lineOf(at(1), { kind: "turn-started", turn: 1 })]);
    put(settings(one), "{");
    const { clock, heard } = await started(one);
    for (const moment of [300, 600, 900]) { clock.move(300); await passOf(one, moment); }
    expect([(await lastPassOf(one))?.failed?.passes, await requestedIn(one)]).toEqual([3, null]);
    heard("main-thread");
    keepLines(one, [lineOf(at(901), { kind: "turn-ended", turn: 1 })]);
    clock.move(300);
    await passOf(one, 1200);
    expect(await requestedIn(one)).toBe(at(1200));
  }, TIMEOUT);

  const IN_TURN: SessionEntry["entry"] = { kind: "turn-started", turn: 1 };
  test("an event of the session's own shows that its turn goes on, and one of an agent's does not", async () => {
    const one = runUnderWay({ session: [LATE, IN_TURN] });
    const { clock, heard } = await started(one);
    clock.move(300);
    await passOf(one, 300);
    clock.move(300);
    await passOf(one, 600);
    heard("main-thread");
    clock.move(300);
    await passOf(one, 900);
    clock.move(300);
    await passOf(one, 1200);
    heard("agent");
    expect(await requestedIn(one)).toBeNull();
    clock.move(300);
    await passOf(one, 1500);
    expect(await requestedIn(one)).toBeNull();
    clock.move(300);
    await passOf(one, 1800);
    expect(await requestedIn(one)).toBe(at(1800));
  }, TIMEOUT);

  test("the timers end with the core: nothing waits any more, and a pass under way changes nothing", async () => {
    const closed: Told = { kind: "run-closed", how: "finished", reason: null };
    const one = await withPhone(runUnderWay({ run: [question("q1")] }));
    const phone = held();
    const { clock, end } = await started(one, { send: phone.send });
    expect(clock.waiting()).toBeGreaterThan(0);
    clock.move(300);
    await until(() => phone.count() === 1);
    end();
    expect(clock.waiting()).toBe(0);
    phone.letGo();
    keepInRun(one, at(301), [closed]);
    clock.move(3000);
    await new Promise((resolve) => { setTimeout(resolve, 200); });
    expect([clock.waiting(), await lastPassOf(one), phone.count()]).toEqual([0, null, 1]);
  }, TIMEOUT);

  test("the process of a core whose timers stand ends as soon as Claude Code has closed its end", async () => {
    const one = atWork();
    const core = spawn(process.execPath, [join(SHIPPED, "ts/main.ts")], {
      stdio: ["pipe", "pipe", "inherit"], env: { PATH: WITH_BUN, HOME: dirname(one.claudeHome), CLAUDE_CONFIG_DIR: one.claudeHome, CLAUDE_PROJECT_DIR: one.project, CLAUDE_PLUGIN_ROOT: SHIPPED },
    });
    const ended = new Promise<number | null>((resolve) => { core.on("close", resolve); });
    const figure = async () => valueAt(coresInUse, {}, await storeOf(one), failsOnUnread);
    // The first measuring is kept by a core whose program has loaded, and the next waits by then.
    await until(async () => (await figure()) !== null);
    const closed = performance.now();
    core.stdin.end();
    expect(await ended).toBe(0);
    expect(performance.now() - closed).toBeLessThan(5000);
  }, TIMEOUT);

  test("the cores in use are measured as the core starts and again each ten seconds, one measuring at a time", async () => {
    const one = atWork();
    let looks = 0;
    const waiting: (() => void)[] = [];
    const look: Look = async () => {
      looks += 1;
      const now = { used: looks * 10, passed: looks * 5 };
      if (looks === 3) await new Promise<void>((resolve) => { waiting.push(resolve); });
      return now;
    };
    const { clock } = await started(one, { look });
    const figure = async () => (await valueAt(coresInUse, {}, await storeOf(one), failsOnUnread))?.at ?? null;
    await until(() => looks === 1);
    clock.move(2);
    await until(async () => (await figure()) === at(2));
    clock.move(8);
    await until(() => looks === 3);
    clock.move(10);
    expect(looks).toBe(3);
    for (const go of waiting) go();
    await until(() => clock.waiting() === 3);
    clock.move(2);
    await until(async () => (await figure()) === at(22));
    clock.move(8);
    await until(() => looks === 5);
  }, TIMEOUT);
});
