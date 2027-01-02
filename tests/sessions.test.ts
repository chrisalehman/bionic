// What an event's handler reads of sessions from the disk: the state of its own, which is given only where every file it rests on was
// read whole, and those of the other sessions of the project, as far as they can be read.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import type { SessionState } from "../payload/ts/domain/agents/types.ts";
import { agentJoin } from "../payload/ts/formats/claims/agent-join.ts";
import { type StopRequestUse, stopRequestUse } from "../payload/ts/formats/claims/stop-request-use.ts";
import { addEntry } from "../payload/ts/formats/change.ts";
import { write } from "../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { apply } from "../payload/ts/operations/apply.ts";
import { failsOnUnread, recordAt } from "../payload/ts/operations/kept.ts";
import { addToRun } from "../payload/ts/operations/runs.ts";
import { addToSession, livenessOfSessions, otherSessionsOf, sessionOf } from "../payload/ts/operations/sessions.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { ownIdentity } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { harnessFile, keepHarness, keepProcesses, processesAt } from "./support/live-session.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { valueOf } from "./support/value-of.ts";

const [OWN, FIRST, MIDDLE, LAST] = [idOf("session", "own"), idOf("session", "first"), idOf("session", "middle"), idOf("session", "last")];
type Told = SessionEntry["entry"];
const started = (name: string): Told => ({ kind: "agent-started", agentCall: idOf("tool-call", `call-${name}`), name, role: null, run: null, task: null, worktree: null, brief: null });
const takenOver = (name: string, from: string): Told => ({ kind: "agent-adopted", agentCall: idOf("tool-call", `call-${name}`), from: idOf("session", from), reason: null });
const closed = (name: string): Told => ({ kind: "agent-entry-closed", agentCall: idOf("tool-call", `call-${name}`), how: "closed" });
const asked = (request: string): Told => ({ kind: "stop-requested", request: idOf("stop-request", request), agent: idOf("agent", "a1"), listed: false, reason: "asked" });
/** Puts entries in the records of a world, a second apart. */
function kept(of: Readonly<Record<string, readonly Told[]>>): World {
  const one = world();
  for (const [session, entries] of Object.entries(of)) keepLines(one, entries.map((entry, second) => lineOf(at(second), entry, session)), session);
  return one;
}
/** Each agent of a state, with the id it is joined to, what its entry is in, and how often it was taken over. */
const agentsOf = ({ agents }: SessionState): readonly (readonly unknown[])[] => [...agents.entries.values()].map(({ name, joined, state, takenOver: times }) => [name, joined?.agent ?? null, state.is, times.length]);
const use: StopRequestUse = { at: at(5), core: CORE, session: OWN, call: idOf("tool-call", "call-stop"), agent: idOf("agent", "a1") };
/** Puts a file of the store in place, whatever it holds. */
function put(path: string, text: string): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
}

describe("the session's own state", () => {
  test("it is made of its record, of each record that leads from it, of the joined agents and of the used requests", async () => {
    const one = kept({
      [OWN]: [{ kind: "session-activated", page: "canonical-sdlc" }, started("mine"), started("waits"), takenOver("theirs", MIDDLE), asked("r1"), asked("r2")],
      [MIDDLE]: [takenOver("theirs", FIRST)], [FIRST]: [started("theirs"), started("not-mine")],
    });
    keepJoin(one, "call-mine", "a1", at(9));
    keepJoin(one, "call-theirs", "a2", at(9));
    put(keptAt(one, stopRequestUse.place, { session: OWN, "stop-request": "r1" }), write(stopRequestUse, use));
    const state = await sessionOf(OWN, await storeOf(one));
    expect(state.activated?.page).toBe("canonical-sdlc");
    expect(agentsOf(state)).toEqual([["mine", "a1", "working", 0], ["waits", null, "starting", 0], ["theirs", "a2", "working", 2]]);
    expect<unknown>(state.stopRequests.map(({ request, used }) => [request, used])).toEqual([["r1", use], ["r2", null]]);
  });
  test("a session with no record has nothing in it, and two that took one agent from each other are read to an end", async () => {
    const none = await sessionOf(OWN, await storeOf(world()));
    expect([none.activated, none.agents.entries.size]).toEqual([null, 0]);
    const round = kept({ [OWN]: [started("one"), takenOver("one", FIRST)], [FIRST]: [takenOver("one", OWN)] });
    expect(agentsOf(await sessionOf(OWN, await storeOf(round)))).toEqual([["one", null, "starting", 2]]);
  });

  const OF_OWN = "sessions/own/record.jsonl";
  const unsure: readonly (readonly [string, (one: World) => void, string])[] = [
    ["its record has a line that was cut short", (one) => keepLines(one, [lineOf(at(8), started("more"), OWN).slice(0, 40)], OWN), `${OF_OWN} is damaged at line 8`],
    ["its record is of a version that is not known", (one) => keepLines(one, [lineOf(at(8), started("more"), OWN).replace(/"version": ?1/, '"version": 2')], OWN), `${OF_OWN} was not read: unknown-version`],
    ["its record is a folder", (one) => mkdirSync(keptAt(one, sessionRecord.place, { session: LAST }), { recursive: true }), "sessions/last/record.jsonl was not read: not-a-file"],
    ["its record may not be read", (one) => chmodSync(keptAt(one, sessionRecord.place, { session: OWN }), 0), `${OF_OWN} was not read: EACCES`],
    ["the file that joins an agent is damaged", (one) => put(keptAt(one, agentJoin.place, { "tool-call": "call-theirs" }), "{}"), "agents/call-theirs/joined.json was not read: damaged"],
    ["the use of a request is damaged", (one) => put(keptAt(one, stopRequestUse.place, { session: OWN, "stop-request": "r1" }), ""), "sessions/own/stop-requests/r1/used.json was not read: damaged"],
  ];
  for (const [what, harm, why] of unsure) {
    test(`none is given where ${what}`, async () => {
      const one = kept({ [OWN]: [started("mine"), takenOver("theirs", FIRST), asked("r1")], [FIRST]: [started("theirs")] });
      const store = await storeOf(one);
      const of = why.includes("not-a-file") ? LAST : OWN;
      expect(agentsOf(await sessionOf(OWN, store))).toHaveLength(2);
      harm(one);
      await expect(sessionOf(of, store)).rejects.toThrow(why);
    });
  }

  test("of a record an agent was taken from what is sound holds, and where its start cannot be read only that agent is on no list", async () => {
    const one = kept({
      [OWN]: [started("mine"), takenOver("theirs", FIRST), takenOver("passed-on", MIDDLE)],
      [FIRST]: [started("theirs"), closed("theirs"), started("passed-on")], [MIDDLE]: [takenOver("passed-on", FIRST)],
    });
    const store = await storeOf(one);
    const whole = [["mine", null, "starting", 0], ["theirs", null, "closed", 1], ["passed-on", null, "starting", 2]];
    const now = async (): Promise<unknown> => agentsOf(await sessionOf(OWN, store));
    expect(await now()).toEqual(whole);
    keepLines(one, ["{}\n"], FIRST);
    expect(await now()).toEqual(whole);
    // The start of the agent that was passed on is found through the other one, whose record leads there too.
    chmodSync(keptAt(one, sessionRecord.place, { session: MIDDLE }), 0);
    keepLines(one, [lineOf(at(9), takenOver("last", LAST), OWN)], OWN);
    expect(await now()).toEqual([["mine", null, "starting", 0], ["theirs", null, "closed", 1], ["passed-on", null, "starting", 1]]);
    chmodSync(keptAt(one, sessionRecord.place, { session: FIRST }), 0);
    expect(await now()).toEqual([["mine", null, "starting", 0]]);
  });
});

describe("the other sessions", () => {
  test("they are every session with a folder but the one that asks, in the order of their ids, and what is no session's is passed over", async () => {
    const one = kept({ [OWN]: [started("mine")], [MIDDLE]: [started("b"), takenOver("a", FIRST)], [FIRST]: [started("a"), closed("a")] });
    keepJoin(one, "call-a", "a1", at(9));
    put(keptAt(one, sessionRecord.place, { session: "no session" }), "{}\n");
    put(keptAt(one, sessionRecord.place, { session: ".DS_Store" }), "{}\n");
    const others = await otherSessionsOf(OWN, await storeOf(one));
    expect(others.map((other) => [other.session, agentsOf(other)])).toEqual([[FIRST, [["a", "a1", "closed", 0]]], [MIDDLE, [["b", null, "starting", 0], ["a", "a1", "closed", 1]]]]);
  });
  test("there is none in a store that holds no session", async () => {
    expect(await otherSessionsOf(OWN, await storeOf(world()))).toEqual([]);
  });
  test("of one that is damaged what is sound is read, and one that cannot be read has nothing in it", async () => {
    const one = kept({ [FIRST]: [started("a")], [MIDDLE]: [started("b")], [LAST]: [started("c")] });
    keepLines(one, ["{}\n"], FIRST);
    chmodSync(keptAt(one, sessionRecord.place, { session: MIDDLE }), 0);
    put(keptAt(one, agentJoin.place, { "tool-call": "call-c" }), "{}");
    expect((await otherSessionsOf(OWN, await storeOf(one))).map((other) => [other.session, agentsOf(other)])).toEqual([[FIRST, [["a", null, "starting", 0]]], [LAST, [["c", null, "starting", 0]]], [MIDDLE, []]]);
  });
  test("those that could not be read whole are told of once each and in the order of their ids, whichever fault is met first", async () => {
    // The first is at fault by what it leads to, which is read only after the records of all three.
    const one = kept({ [FIRST]: [takenOver("c", LAST)], [LAST]: [started("c")], [MIDDLE]: [started("b")] });
    for (const session of [LAST, MIDDLE]) keepLines(one, ["{}", "{}"], session);
    const unread: string[] = [];
    await otherSessionsOf(OWN, await storeOf(one), (session) => unread.push(session));
    expect(unread).toEqual([FIRST, LAST, MIDDLE]);
  });
  test("where it cannot be told which there are, none is given", async () => {
    const one = world();
    const store = await storeOf(one);
    const outside = kept({ [FIRST]: [started("a")] });
    symlinkSync(dirname(dirname(keptAt(outside, sessionRecord.place, { session: FIRST }))), dirname(dirname(keptAt(one, sessionRecord.place, { session: FIRST }))));
    await expect(otherSessionsOf(OWN, store)).rejects.toThrow("the sessions of the project could not be listed: link");
  });
});

describe("an entry as a change", () => {
  const change = (name: string) => addEntry(sessionRecord, { session: OWN }, { at: at(1), core: CORE, session: OWN, call: null, override: null, entry: started(name) });

  test("it is added at the end of the record, which it makes where there is none, and the next reading has it", async () => {
    const store = await storeOf(world());
    const working = { store, clock, over: new AbortController().signal };
    for (const name of ["one", "two"]) expect(await apply(change(name), working)).toEqual({ gave: "done" });
    expect(agentsOf(await sessionOf(OWN, store)).map(([name]) => name)).toEqual(["one", "two"]);
  });
  test("where it cannot be added, or is no longer wanted, it is said and the record stands as it stood", async () => {
    const one = kept({ [OWN]: [started("one")] });
    const store = await storeOf(one);
    const stop = new AbortController();
    const working = { store, clock, over: stop.signal };
    const record = keptAt(one, sessionRecord.place, { session: OWN });
    chmodSync(record, 0o400);
    expect(await apply(change("two"), working)).toEqual({ gave: "failed", why: `EACCES, at ${record}` });
    chmodSync(record, 0o600);
    stop.abort();
    expect(await apply(change("two"), working)).toMatchObject({ gave: "failed" });
    expect(agentsOf(await sessionOf(OWN, store)).map(([name]) => name)).toEqual(["one"]);
  });
  test("an operation adds one by its session, with the time, this process and the call that led to it, to the session's record and to a run's", async () => {
    const store = await storeOf(world());
    const working = { store, clock: { ...clock, now: () => at(7) }, over: new AbortController().signal };
    const call = idOf("tool-call", "call-9");
    const run = idOf("run", "wave-1");
    const told = { kind: "pending-action-told", action: "ready-task-is-started", about: "T-9" } as const;
    expect([await addToSession(OWN, started("one"), working), await addToSession(OWN, started("two"), working, call), await addToRun(run, OWN, told, working), await addToRun(run, OWN, told, working, call)]).toEqual(Array.from({ length: 4 }, () => ({ gave: "done" })));
    const head = { at: at(7), core: { pid: process.pid }, session: OWN, override: null };
    expect<unknown>(await recordAt(sessionRecord, { session: OWN }, store, failsOnUnread)).toMatchObject([{ ...head, call: null, entry: started("one") }, { ...head, call, entry: started("two") }]);
    expect<unknown>(await recordAt(runRecord, { run }, store, failsOnUnread)).toMatchObject([{ ...head, call: null, entry: told }, { ...head, call, entry: told }]);
  });
});

describe("whether sessions live", () => {
  const NO_RECORD = idOf("session", "no-record");
  const turn: Told = { kind: "turn-started", turn: 1 };
  /** A session of a core that runs, which a core that is gone began, and one that only such a core wrote to. */
  async function two(): Promise<World> {
    const one = kept({ [FIRST]: [turn], [MIDDLE]: [turn] });
    const core = valueOf(await ownIdentity(deadlineIn(20_000)));
    keepLines(one, [write(sessionRecord, { at: at(9), core, session: FIRST, call: null, override: null, entry: turn })], FIRST);
    return one;
  }
  const told = async (one: World, within?: number): Promise<readonly (readonly string[])[]> =>
    [...(await livenessOfSessions([FIRST, MIDDLE, NO_RECORD], await storeOf(one), ...(within === undefined ? [] : [deadlineIn(within)])))].map(([session, is]) => [session, is]);

  test("each is told by the core that wrote its last entry, and nothing is told of one that has none", async () => {
    expect(await told(await two())).toEqual([[FIRST, "alive"], [MIDDLE, "dead"]]);
  });
  test("one that was continued lives while a process that one of its starts recorded runs, be it the core or the harness, whichever wrote its last entry", async () => {
    const own = valueOf(await ownIdentity(deadlineIn(20_000)));
    for (const runs of [{ core: own }, { harness: own }]) {
      const one = await two();
      keepProcesses(one, MIDDLE, runs);
      keepProcesses(one, MIDDLE);
      expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "alive"]]);
    }
    const gone = await two();
    for (const _ of ["first", "again"]) keepProcesses(gone, MIDDLE);
    keepProcesses(gone, MIDDLE, { core: { ...own, startedAt: at(0) } });
    expect(await told(gone)).toEqual([[FIRST, "alive"], [MIDDLE, "dead"]]);
  });
  test("one whose starts cannot be read whole is not known, unless what can be read shows that it lives", async () => {
    const one = await two();
    for (const of of [FIRST, MIDDLE]) { keepProcesses(one, of); appendFileSync(processesAt(one, of), "\n{}"); }
    expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "unknown"]]);
    const unread = await two();
    keepProcesses(unread, MIDDLE);
    chmodSync(processesAt(unread, MIDDLE), 0);
    expect(await told(unread)).toEqual([[FIRST, "alive"], [MIDDLE, "unknown"]]);
  });
  test("one that Claude Code says is open in a process that runs lives, whatever was recorded of it, and no other is told by that", async () => {
    const own = valueOf(await ownIdentity(deadlineIn(20_000)));
    for (const of of [MIDDLE, NO_RECORD]) {
      const one = await two();
      keepProcesses(one, MIDDLE);
      keepHarness(one, own, of);
      expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, of === MIDDLE ? "alive" : "dead"], ...(of === NO_RECORD ? [[NO_RECORD, "alive"]] : [])]);
    }
  });
  test("what Claude Code says of a process that ended, or whose id another one has now, tells of nobody, whether or not it can be read", async () => {
    const own = valueOf(await ownIdentity(deadlineIn(20_000)));
    for (const gone of [CORE, { ...own, startedAt: at(0) }]) {
      const one = await two();
      keepHarness(one, gone, MIDDLE);
      expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "dead"]]);
    }
    const unread = await two();
    writeFileSync(harnessFile(unread, CORE.pid), "{");
    expect(await told(unread)).toEqual([[FIRST, "alive"], [MIDDLE, "dead"]]);
  });
  test("where it cannot be told what Claude Code says of a process that runs, or of any, a session that is not seen to run is not known", async () => {
    const made: readonly ((one: World) => void)[] = [
      (one) => writeFileSync(harnessFile(one, process.pid), "{}"),
      (one) => chmodSync(dirname(harnessFile(one, 1)), 0),
    ];
    for (const make of made) {
      const one = await two();
      make(one);
      expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "unknown"]]);
    }
  });
  test("where the processes cannot be read none is taken for dead", async () => {
    expect(await told(await two(), 0)).toEqual([[FIRST, "unknown"], [MIDDLE, "unknown"]]);
  });
  test("one whose record is damaged lives where its last sound entry says so, and is not known where it does not", async () => {
    const one = await two();
    for (const session of [FIRST, MIDDLE]) keepLines(one, ["{}"], session);
    expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "unknown"]]);
  });
  test("one whose record cannot be read is not known", async () => {
    const one = await two();
    chmodSync(keptAt(one, sessionRecord.place, { session: MIDDLE }), 0);
    expect(await told(one)).toEqual([[FIRST, "alive"], [MIDDLE, "unknown"]]);
  });
});
