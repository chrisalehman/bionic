// The tools on an agent's start and its work, each from end to end: a call that does its job with the entries it wrote read back, a call
// each of its rules refuses, a call by one who may not make it, and the same call answered the same by a core that was started again. Each
// goes through the stub to the plugin as it ships, with real git under it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, symlinkSync, unlinkSync, utimesSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { FRESH_MODEL } from "../../payload/ts/claude-code/fresh-model.ts";
import { digestOfValue } from "../../payload/ts/core/text/digest.ts";
import { parseTimestamp, secondsOf, type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { noAnswerInWords, questionInWords } from "../../payload/ts/messages/second-opinion.ts";
import type { Called } from "../../payload/ts/operations/caller.ts";
import { noAsker } from "../../payload/ts/operations/opinions.ts";
import { adopt } from "../../payload/ts/operations/tools/agent-work.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, WITH_BUN, type World } from "../start/planted.ts";
import { git } from "../support/host.ts";
import { modelStandIn, objecting } from "../support/model-stand-in.ts";
import { directedBy, keepRun } from "../support/recorded-run.ts";
import { keepJoin, keepLines, keptAt, keptLines, lineOf, SESSION } from "../support/recorded-session.ts";
import { beginRun, keepBrief, keepInRun, planAt, put, repositoryWorld, RUN } from "../support/run-on-disk.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { answer as answerNow, type Answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, ruled, testRunsThatCannotGoOn, twice as twiceNow } from "../support/tool-answers.ts";
import { ALONE, type Agent, before, inSession, OF_PAYMENTS, PAYMENTS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

/** Milliseconds for one test: a case starts git some dozens of times. */
const LIMIT = 60_000;
const MINUTE = 60;
const secondsOfWritten = (written: string): number => secondsOf(valueOf(parseTimestamp(written)));
const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));
/** When an agent last showed itself is told to the second, and only one test asks for it. */
const SIGN = "2027-01-01T00:00:00Z";
const answered = ([words, failed]: Answer): Answer => [words.replace(/(?<=showed that it is there at )\S+Z/g, SIGN), failed];
const answeredBy = ({ text, failed }: { readonly text: string; readonly failed: boolean }): Answer => answered([text, failed]);
const answer = async (...of: Parameters<typeof answerNow>): Promise<Answer> => answered(await answerNow(...of));
const twice = async (...of: Parameters<typeof twiceNow>): Promise<readonly Answer[]> => (await twiceNow(...of)).map(answered);

// ---- a run with agents

type Told = SessionEntry["entry"];
/** A session that had the run before, and one of its own beside it. */
const [EARLIER, OTHER] = ["1a2b3c4d-1111-4222-8333-444455556666", "2b3c4d5e-1111-4222-8333-444455556666"] as const;
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Fill it | T1 | 30 | - | b.ts | - |"];
const PLAN = ["---", "scale: wave", "rigor: single", "working-branch: main", "---", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...TASKS, ""].join("\n");

const keep = (one: World, seconds: number, entries: readonly Told[], of: string = SESSION): void => keepLines(one, entries.map((entry) => lineOf(ago(seconds), entry, of)), of);
/** A session an hour into its run, which is active, and a run that another session began. */
function underWay(): World {
  const one = repositoryWorld();
  beginRun(one, ago(60 * MINUTE), PLAN);
  activate(one, SESSION);
  return one;
}
function activate(one: World, of: string): void {
  keep(one, 60 * MINUTE, [{ kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }], of);
}

interface Start {
  readonly of?: string;
  readonly role?: string | null;
  readonly run?: string | null;
  readonly task?: string | null;
  /** The lines of its brief. Null for an agent with none, and `gone` for one whose brief is not there any more. */
  readonly brief?: readonly string[] | "gone" | null;
  /** Null for an agent the harness never reported. */
  readonly id?: string | null;
  /** Minutes ago. */
  readonly began?: number;
  readonly closed?: "ended" | "closed" | "confirmed-stopped";
  /** An agent that was given no name is known by its call. */
  readonly isNamed?: boolean;
}
const callOf = (name: string): string => `toolu_${name}`;
const idFor = (name: string): string => `a-${name}`;
/** Puts an agent on a session's list as its start left it. */
function start(one: World, name: string, { of = SESSION, role = "bionic:implementor", run = RUN, task = null, brief = null, id = idFor(name), began = 30, closed, isNamed = true }: Start = {}): Agent {
  const agentCall = idOf("tool-call", callOf(name));
  if (Array.isArray(brief)) keepBrief(one, `brief-${name}`, ...brief);
  keep(one, began * MINUTE, [{
    kind: "agent-started", agentCall, name: isNamed ? name : null, role, run: run === null ? null : idOf("run", run), task: task === null ? null : idOf("task", task), worktree: null,
    brief: brief === null ? null : idOf("document", `brief-${name}`),
  }], of);
  if (id !== null) keepJoin(one, agentCall, id, ago(began * MINUTE));
  if (closed !== undefined) keep(one, 10 * MINUTE, [{ kind: "agent-entry-closed", agentCall, how: closed }], of);
  return { agent_id: id ?? "", agent_type: role ?? "" };
}

type Of<Kind extends Told["kind"]> = Extract<Told, { readonly kind: Kind }>;
/** What a session's record holds of these kinds, each with whether a tool's call led to it. */
function kept<Kind extends Told["kind"]>(one: World, kinds: readonly Kind[], of: string = SESSION): readonly (readonly [Of<Kind>, boolean])[] {
  const isOne = (entry: Told): entry is Of<Kind> => kinds.some((kind) => kind === entry.kind);
  return keptLines(one, of).flatMap(({ entry, call: by }) => (isOne(entry) ? [[entry, by !== null] as const] : []));
}
/** Does something while the session's record may not be written. */
async function unwritable<T>(one: World, of: string, work: () => Promise<T>): Promise<T> {
  const record = keptAt(one, sessionRecord.place, { session: of });
  chmodSync(record, 0o400);
  try { return await work(); } finally { chmodSync(record, 0o600); }
}

type Delivered = FactsByMessage["agent-delivery"];
const delivery = (agent: string, facts: Partial<Delivered> = {}): string =>
  message("agent-delivery", { agent, task: "", is: "no-brief", artifact: "", because: "", why: "", closed: "", closedAt: "", progress: "", lastSign: SIGN, ...facts });
type Taken = FactsByMessage["agent-taken-over"];
const takenOver = (agent: string, facts: Partial<Taken> = {}): string =>
  message("agent-taken-over", { isDryRun: false, agent, role: "bionic:implementor", task: "", from: EARLIER, id: idFor(agent), address: agent, ...facts });

// ---- whether an agent can be started

describe("agent check-readiness", () => {
  type Probe = Of<"readiness-probed">;
  const probes = (one: World): readonly Probe[] => kept(one, ["readiness-probed"]).map(([probe]) => probe);
  const seen = ({ branch, commit, uncommitted, otherSessions, cores, memoryKb, freeDiskKb }: Probe, isRecorded: boolean): string => message("readiness-seen", {
    isRecorded, branch: branch ?? "not known", commit: commit ?? "not known", uncommitted: uncommitted ?? "not known", otherSessions: otherSessions ?? "not known",
    cores: cores ?? "not known", memoryKb: memoryKb ?? "not known", freeDiskKb: freeDiskKb ?? "not known",
  });

  test("it says what it found of the project and the machine, records that by its call, and so again after the core was started again", async () => {
    const one = underWay();
    put(join(one.project, "new.ts"), "");
    const answers = await twice(one, SESSION, "agent_check-readiness");
    const found = probes(one);
    expect(found).toHaveLength(2);
    expect(found[0]).toMatchObject({ canWrite: { project: true, stateFolder: true }, branch: git(one.project, "branch", "--show-current"), commit: git(one.project, "rev-parse", "HEAD"), uncommitted: 1, otherSessions: 0 });
    expect(answers).toEqual([done(...found.slice(0, 1).map((probe) => seen(probe, true))), done(...found.slice(1).map((probe) => seen(probe, true)))]);
    expect(kept(one, ["readiness-probed"]).map(([, byCall]) => byCall)).toEqual([true, true]);
  }, LIMIT);
  test("a dry run says it too and records nothing", async () => {
    const one = underWay();
    await using claude = inSession(one, SESSION);
    const [words, failed] = await answer(claude, "agent_check-readiness", { dryRun: true });
    expect([failed, words.includes("Nothing was recorded"), words.includes(git(one.project, "rev-parse", "HEAD"))]).toEqual([false, true, true]);
    expect(probes(one)).toEqual([]);
  }, LIMIT);
  test("where nothing can be written in the project it is refused, and that is recorded in the place of what was found before", async () => {
    const one = underWay();
    await using claude = inSession(one, SESSION);
    await answer(claude, "agent_check-readiness");
    chmodSync(one.project, 0o500);
    try {
      expect(await answer(claude, "agent_check-readiness")).toEqual(not(ruled("no-start-where-nothing-can-be-written", { probed: true, cannotWrite: ["project"] })));
    } finally { chmodSync(one.project, 0o700); }
    expect(probes(one).map(({ canWrite }) => canWrite.project)).toEqual([true, false]);
  }, LIMIT);
  test("where it cannot be recorded that is said, and nothing is said to be ready", async () => {
    const one = underWay();
    await using claude = inSession(one, SESSION);
    const [words, failed] = await unwritable(one, SESSION, () => answer(claude, "agent_check-readiness"));
    expect([failed, words.includes("EACCES"), words.includes("can be started")]).toEqual([true, true, false]);
  }, LIMIT);
  test("it is for anyone: a session that directs no run, and an agent", async () => {
    const { where, agents: [agent] } = twoRuns();
    await using alone = inSession(where, ALONE);
    expect((await answer(alone, "agent_check-readiness"))[1]).toBe(false);
    await using own = inSession(where, OF_PAYMENTS);
    const { id } = await before(own, "agent_check-readiness", {}, agent);
    expect((await own.send("agent_check-readiness", {}, id)).failed).toBe(false);
  }, LIMIT);
});

// ---- the agents earlier sessions left

describe("agent adopt", () => {
  const ADOPTED = ["agent-adopted"] as const;
  const adopted = (name: string, from: string = EARLIER, reason: string | null = null): unknown => [{ kind: "agent-adopted", agentCall: callOf(name), from, reason }, true];
  const NOTHING = done(message("nothing-to-take-over", {}));
  const left = (agent: string, because: "another-run" | "no-run" | "record-not-read" | "no-agent-id", run: string): string => message("agent-left-to-others", { agent, role: "bionic:implementor", from: EARLIER, because, run });

  test("it takes the open agents of the session's run, says what each delivered, names those it leaves with why, and after that finds nothing more", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER, task: "T1", brief: ["Expected artifact: out/a.md"] });
    start(one, "stranger", { of: EARLIER, run: "refunds" });
    start(one, "helper", { of: EARLIER, run: null });
    start(one, "unseen", { of: EARLIER, id: null });
    start(one, "gone", { of: EARLIER, closed: "ended" });
    start(one, "mine");
    const others = [left("stranger", "another-run", "refunds"), left("helper", "no-run", ""), left("unseen", "no-agent-id", RUN)];
    const given = { why: "the earlier session was cleared" };
    expect(await twice(one, SESSION, "agent_adopt", given)).toEqual([
      done(takenOver("digger", { task: "T1" }), delivery("digger", { task: "T1", is: "owed", artifact: "out/a.md", because: "missing" }), ...others), done(...others),
    ]);
    expect<unknown>(kept(one, ADOPTED)).toEqual([adopted("digger", EARLIER, given.why)]);
  }, LIMIT);
  test("where no other session has an open agent there is nothing to take over", async () => {
    const one = underWay();
    start(one, "mine");
    expect(await twice(one, SESSION, "agent_adopt")).toEqual([NOTHING, NOTHING]);
  }, LIMIT);
  test("a dry run says what it would take and records nothing", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    const would = done(takenOver("digger", { isDryRun: true }), delivery("digger"));
    expect(await twice(one, SESSION, "agent_adopt", { dryRun: true })).toEqual([would, would]);
    expect<unknown>(kept(one, ADOPTED)).toEqual([]);
  }, LIMIT);
  test("an agent with no name is known by its call and reached by its id", async () => {
    const one = underWay();
    start(one, "x", { of: EARLIER, isNamed: false });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_adopt")).toEqual(done(takenOver(callOf("x"), { id: idFor("x"), address: idFor("x") }), delivery(callOf("x"))));
  }, LIMIT);
  test("a reader that has ended is taken while the task it read for is still at work, and not after", async () => {
    const one = underWay();
    const reader = { of: EARLIER, role: "bionic:critic", closed: "ended" } as const;
    start(one, "r1", { ...reader, task: "T1" });
    start(one, "r2", { ...reader, task: "T2" });
    start(one, "w1", { of: EARLIER, task: "T1", closed: "ended" });
    keepInRun(one, ago(20 * MINUTE), [{ kind: "task-started", task: idOf("task", "T1"), worktree: null }]);
    await using claude = inSession(one, SESSION);
    const [words, failed] = await answer(claude, "agent_adopt");
    expect([failed, words.startsWith(takenOver("r1", { role: "bionic:critic", task: "T1" }))]).toEqual([false, true]);
    expect<unknown>(kept(one, ADOPTED)).toEqual([adopted("r1")]);
  }, LIMIT);
  test("one that two sessions had is taken once, from the one that had it last", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    keep(one, 20 * MINUTE, [{ kind: "agent-adopted", agentCall: idOf("tool-call", callOf("digger")), from: idOf("session", EARLIER), reason: null }], OTHER);
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_adopt")).toEqual(done(takenOver("digger", { from: OTHER }), delivery("digger")));
    expect<unknown>(kept(one, ADOPTED)).toEqual([adopted("digger", OTHER)]);
  }, LIMIT);
  test("a session with no run takes the agents of every run, and where a run that may be its own cannot be read it takes none", async () => {
    const { where } = twoRuns();
    keepLines(where, [lineOf(ago(5), { kind: "session-activated", page: "canonical-sdlc" }, ALONE)], ALONE);
    await using claude = inSession(where, ALONE);
    const record = keptAt(where, runRecord.place, { run: PAYMENTS });
    const sound = readFileSync(record, "utf8");
    writeFileSync(record, `${sound}\n{}\n`);
    const [words, failed] = await answer(claude, "agent_adopt");
    expect<unknown>([failed, words.includes(PAYMENTS), kept(where, ADOPTED, ALONE)]).toEqual([true, true, []]);
    writeFileSync(record, sound);
    const [, isFailed] = await answer(claude, "agent_adopt");
    expect([isFailed, kept(where, ADOPTED, ALONE).length]).toEqual([false, 7]);
  }, LIMIT);
  test("a session the records name for two open runs is told both and takes nothing", async () => {
    const one = underWay();
    keepRun(one, "refunds", { at: ago(50 * MINUTE), session: SESSION, entries: [directedBy(SESSION)] });
    start(one, "digger", { of: EARLIER });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_adopt")).toEqual(not(ruled("call-has-an-open-run", { why: "several", runs: ["refunds", RUN] })));
    expect<unknown>(kept(one, ADOPTED)).toEqual([]);
  }, LIMIT);
  test("a session that is not active is refused", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "agent_adopt")).toEqual(not(ruled("no-work-in-inactive-session", { session: ALONE })));
  }, LIMIT);
  test("from a session whose record is damaged none is taken, which is said of each, and this session goes on as before", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    keepLines(one, ["{}"], EARLIER);
    keepLines(one, ["{}"], OTHER);
    await using claude = inSession(one, SESSION);
    const all = done(left("digger", "record-not-read", RUN), message("agents-not-read", { sessions: [EARLIER, OTHER] }));
    for (const _ of [1, 2]) expect(await answer(claude, "agent_adopt")).toEqual(all);
    expect<unknown>(kept(one, ADOPTED)).toEqual([]);
  }, LIMIT);
  test("where the record of the session it was taken from is damaged later, this session goes on, and what was read of the agent holds", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER, task: "T1" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_adopt")).toEqual(done(takenOver("digger", { task: "T1" }), delivery("digger", { task: "T1" })));
    keepLines(one, ["{}"], EARLIER);
    const [why, sessions] = ["the tests take longer", [EARLIER]];
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(done(message("agent-given-time", { agent: "digger", minutes: "", wasOpened: false, why }), message("agent-perhaps-taken-over", { agent: "digger", sessions })));
    // With no start to read the agent is on no list, and everything else of the session stands.
    chmodSync(keptAt(one, sessionRecord.place, { session: EARLIER }), 0);
    start(one, "filler");
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "digger" }), message("agents-not-read", { sessions })));
    expect((await answer(claude, "agent_extend", { agent: "filler", why }))[1]).toBe(false);
  }, LIMIT);
  test("what cannot be recorded is not taken over, which is said", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    await using claude = inSession(one, SESSION);
    const [words, failed] = await unwritable(one, SESSION, () => answer(claude, "agent_adopt"));
    expect([failed, words.includes("EACCES"), words.startsWith("bionic: digger was not taken over"), kept(one, ADOPTED)]).toEqual([true, true, true, []]);
  }, LIMIT);
  test("one that another session took in the same moment belongs to that one, and that is said", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    /** The other session's entry comes as this one is about to write its own, and is dated after it. */
    let isTaken = false;
    const now = (): Timestamp => {
      if (!isTaken) keepLines(one, [lineOf(ago(-5), { kind: "agent-adopted", agentCall: idOf("tool-call", callOf("digger")), from: idOf("session", EARLIER), reason: null }, OTHER)], OTHER);
      isTaken = true;
      return clock.now();
    };
    const called: Called = {
      clock: { ...clock, now }, store: await storeOf(one), over: new AbortController().signal, call: idOf("tool-call", "toolu_adopt"), folder: one.project,
      caller: { session: idOf("session", SESSION), agent: null, run: idOf("run", RUN) }, asked: null, direction: null, opened: [], ask: noAsker,
    };
    const environment = { CLAUDE_PROJECT_DIR: process.env["CLAUDE_PROJECT_DIR"], CLAUDE_CONFIG_DIR: process.env["CLAUDE_CONFIG_DIR"] };
    Object.assign(process.env, { CLAUDE_PROJECT_DIR: one.project, CLAUDE_CONFIG_DIR: one.claudeHome });
    try {
      expect<unknown>(worded(await adopt({ isDryRun: false, why: null }, called))).toEqual({ failed: false, says: [message("agent-taken-by-another", { agent: "digger", by: OTHER })] });
    } finally {
      for (const [name, value] of Object.entries(environment)) { if (value === undefined) delete process.env[name]; else process.env[name] = value; }
    }
  }, LIMIT);
});

// ---- more time

describe("agent extend", () => {
  const CHANGES = ["agent-time-extended", "agent-entry-opened-again"] as const;
  const why = "the tests take longer";
  const longer = (name: string, minutes: number | null): unknown => [{ kind: "agent-time-extended", agentCall: callOf(name), minutes, reason: why }, true];
  const gave = (agent: string, minutes: number | "", wasOpened = false): Answer => done(message("agent-given-time", { agent, minutes, wasOpened, why }));

  test("an agent has the time that is given from now on, by its name or its id, and so again after the core was started again", async () => {
    const one = underWay();
    start(one, "digger");
    expect(await twice(one, SESSION, "agent_extend", { agent: "digger", why, to: "1h 30m" })).toEqual([gave("digger", 90), gave("digger", 90)]);
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_extend", { agent: idFor("digger"), why, to: "90s" })).toEqual(gave("digger", 2));
    expect<unknown>(kept(one, CHANGES)).toEqual([longer("digger", 90), longer("digger", 90), longer("digger", 2)]);
  }, LIMIT);
  test("with no time the one it had begins again, and an entry that is closed is opened again with it", async () => {
    const one = underWay();
    start(one, "digger", { closed: "ended" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(gave("digger", "", true));
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(gave("digger", ""));
    expect<unknown>(kept(one, CHANGES)).toEqual([[{ kind: "agent-entry-opened-again", agentCall: callOf("digger") }, true], longer("digger", null), longer("digger", null)]);
  }, LIMIT);
  test("of two agents that had one name after each other the one at work is meant, and where both are closed the later", async () => {
    const one = underWay();
    start(one, "digger", { closed: "ended" });
    // The later one, under a call of its own and the name of the first.
    const named = (call: string, closed: boolean): void => {
      keep(one, 9 * MINUTE, [{ kind: "agent-started", agentCall: idOf("tool-call", call), name: "digger", role: null, run: idOf("run", RUN), task: null, worktree: null, brief: null }]);
      if (closed) keep(one, 8 * MINUTE, [{ kind: "agent-entry-closed", agentCall: idOf("tool-call", call), how: "ended" }]);
    };
    await using claude = inSession(one, SESSION);
    const calls = (): readonly string[] => kept(one, ["agent-time-extended"]).map(([{ agentCall }]) => agentCall);
    named("toolu_second", true);
    await answer(claude, "agent_extend", { agent: "digger", why });
    expect(calls()).toEqual(["toolu_second"]);
    named("toolu_third", true);
    await answer(claude, "agent_extend", { agent: "digger", why });
    // The second is open again by now, so it goes before the third that is closed.
    expect(calls()).toEqual(["toolu_second", "toolu_second"]);
  }, LIMIT);
  test("an agent that is on no list, and one that another session took over, are refused", async () => {
    const one = underWay();
    start(one, "digger");
    keep(one, 5 * MINUTE, [{ kind: "agent-adopted", agentCall: idOf("tool-call", callOf("digger")), from: idOf("session", SESSION), reason: null }], OTHER);
    await using claude = inSession(one, SESSION);
    for (const agent of ["nobody", "digger"]) expect(await answer(claude, "agent_extend", { agent, why })).toEqual(not(ruled("no-change-to-unlisted-agent", { agent })));
    expect<unknown>(kept(one, CHANGES)).toEqual([]);
  }, LIMIT);
  test("where another session's record is damaged it may have taken the agent over, which is said, and so of an agent that is on no list", async () => {
    const one = underWay();
    start(one, "digger");
    keepLines(one, ["{}"], EARLIER);
    await using claude = inSession(one, SESSION);
    const sessions = [EARLIER];
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(done(message("agent-given-time", { agent: "digger", minutes: "", wasOpened: false, why }), message("agent-perhaps-taken-over", { agent: "digger", sessions })));
    expect(await answer(claude, "agent_extend", { agent: "nobody", why })).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "nobody" }), message("agents-not-read", { sessions })));
  }, LIMIT);
  test("a session that is not active is refused, though it directs the run", async () => {
    const one = repositoryWorld();
    beginRun(one, ago(60 * MINUTE), PLAN);
    start(one, "digger");
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_extend", { agent: "digger", why })).toEqual(not(ruled("no-work-in-inactive-session", { session: SESSION })));
  }, LIMIT);
  test("another session and an agent may not", async () => {
    const { where, agents: [agent] } = twoRuns();
    await using alone = inSession(where, ALONE);
    await using own = inSession(where, OF_PAYMENTS);
    for (const [claude, by, who] of [[alone, "another-session", null], [own, "agent", agent ?? null]] as const) {
      const { heard } = await before(claude, "agent_extend", { agent: "implementor", why }, who);
      expect([heard.decision, heard.reasons]).toEqual(["refused", [turnedAway("agent_extend", by)]]);
    }
  }, LIMIT);
  test("what cannot be recorded is not given, which is said of the time and of a closed entry", async () => {
    const one = underWay();
    start(one, "digger");
    start(one, "filler", { closed: "ended" });
    await using claude = inSession(one, SESSION);
    for (const [agent, begins] of [["digger", "bionic: digger was given no time"], ["filler", "bionic: the entry of filler was not opened again"]] as const) {
      const [words, failed] = await unwritable(one, SESSION, () => answer(claude, "agent_extend", { agent, why }));
      expect([failed, words.includes("EACCES"), words.startsWith(begins)]).toEqual([true, true, true]);
    }
    expect<unknown>(kept(one, CHANGES)).toEqual([]);
  }, LIMIT);
});

// ---- more files

describe("agent add-files", () => {
  const ADDED = ["agent-files-added"] as const;
  const why = "the test stands there";
  const added = (name: string, ...files: readonly string[]): unknown => [{ kind: "agent-files-added", agentCall: callOf(name), files, reason: why }, true];
  const gave = (agent: string, files: readonly string[], all: readonly string[], isBriefRead = true): Answer => done(message("agent-given-files", { agent, added: files, all, isBriefRead, why }));
  const given = (agent: string, ...files: readonly string[]): Arguments => ({ agent, files, why });
  const BRIEF = ["Files: a.ts, tests/a.test.ts"];

  test("an agent may write the files that are new to it, and is told all it may write; the same again is refused by a core that was started again", async () => {
    const one = underWay();
    start(one, "digger", { brief: BRIEF });
    const again = not(ruled("no-files-already-held", { files: ["a.ts", "b.ts"] }));
    expect(await twice(one, SESSION, "agent_add-files", given("digger", "a.ts", "b.ts"))).toEqual([gave("digger", ["b.ts"], ["a.ts", "tests/a.test.ts", "b.ts"]), again]);
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given(idFor("digger"), "c.ts", "b.ts"))).toEqual(gave("digger", ["c.ts"], ["a.ts", "tests/a.test.ts", "b.ts", "c.ts"]));
    expect<unknown>(kept(one, ADDED)).toEqual([added("digger", "b.ts"), added("digger", "c.ts")]);
  }, LIMIT);
  test("what is no path is named and nothing of the call is given, and a list that says there is none gives nothing", async () => {
    const one = underWay();
    start(one, "digger", { brief: BRIEF });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts", "all the tests"))).toEqual(not(ruled("no-added-files-not-understood", { notPaths: ["all the tests"] })));
    expect(await answer(claude, "agent_add-files", given("digger", "none"))).toEqual(not(ruled("no-files-already-held", { files: [] })));
    expect<unknown>(kept(one, ADDED)).toEqual([]);
  }, LIMIT);
  test("the files of a task nobody was started for are the plan's, and where an agent of another name has it no such thing is said", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("T2", "b.ts"))).toEqual(not(ruled("no-files-for-task-not-started", { task: "T2" })));
    for (const agent of ["T1", "nobody"]) expect(await answer(claude, "agent_add-files", given(agent, "b.ts"))).toEqual(not(ruled("no-change-to-unlisted-agent", { agent })));
  }, LIMIT);
  test("a task is the plan's also where its row has a fault", async () => {
    const one = repositoryWorld();
    beginRun(one, ago(60 * MINUTE), PLAN.replace("| T2 | 4 | build |", "| T2 | 4 | dig |"));
    activate(one, SESSION);
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("T2", "b.ts"))).toEqual(not(ruled("no-files-for-task-not-started", { task: "T2" })));
    expect(await answer(claude, "agent_add-files", given("T3", "b.ts"))).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "T3" })));
  }, LIMIT);
  test("where the plan cannot be read that is said, and nobody is said to be on no list; an agent that is on it is given its files all the same", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    await using claude = inSession(one, SESSION);
    chmodSync(planAt(one), 0);
    expect(await answer(claude, "agent_add-files", given("T2", "b.ts"))).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "read", plan: "not-read" })));
    expect(await answer(claude, "agent_add-files", given("T2", "all the tests"))).toEqual(not(ruled("no-added-files-not-understood", { notPaths: ["all the tests"] })));
    // What the agent's own task is need not be asked of the plan.
    expect(await answer(claude, "agent_add-files", given("T1", "b.ts"))).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "T1" })));
    unlinkSync(planAt(one));
    expect(await answer(claude, "agent_add-files", given("T2", "b.ts"))).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "read", plan: "absent" })));
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts"))).toEqual(gave("digger", ["b.ts"], ["b.ts"]));
  }, LIMIT);
  test("in a run that is closed no task of the plan waits for an agent, so an agent that is on no list is said to be that", async () => {
    const one = underWay();
    keepInRun(one, ago(20 * MINUTE), [{ kind: "run-closed", how: "finished", reason: null }]);
    unlinkSync(planAt(one));
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("T2", "b.ts"))).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "T2" })));
  }, LIMIT);
  test("where another session's record is damaged it may have taken the agent over, which is said", async () => {
    const one = underWay();
    start(one, "digger");
    keepLines(one, ["{}"], EARLIER);
    await using claude = inSession(one, SESSION);
    const words = message("agent-given-files", { agent: "digger", added: ["b.ts"], all: ["b.ts"], isBriefRead: true, why });
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts"))).toEqual(done(words, message("agent-perhaps-taken-over", { agent: "digger", sessions: [EARLIER] })));
  }, LIMIT);
  test("an agent whose entry is closed is given none until the entry is opened again", async () => {
    const one = underWay();
    start(one, "digger", { closed: "ended" });
    await using claude = inSession(one, SESSION);
    const [words, failed] = await answer(claude, "agent_add-files", given("digger", "b.ts"));
    expect([failed, words.startsWith("bionic: the entry of agent digger is closed (ended, at")]).toEqual([true, true]);
    // An override may have the same call carried out after all, so a refused one has given nothing.
    expect<unknown>(kept(one, ADDED)).toEqual([]);
    await answer(claude, "agent_extend", { agent: "digger", why });
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts"))).toEqual(gave("digger", ["b.ts"], ["b.ts"]));
  }, LIMIT);
  test("where its brief cannot be read the files are given, and it is said that those of the brief are not known", async () => {
    const one = underWay();
    start(one, "digger", { brief: "gone" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts"))).toEqual(gave("digger", ["b.ts"], ["b.ts"], false));
  }, LIMIT);
  test("a session that is not active is refused, though it directs the run", async () => {
    const one = repositoryWorld();
    beginRun(one, ago(60 * MINUTE), PLAN);
    start(one, "digger");
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_add-files", given("digger", "b.ts"))).toEqual(not(ruled("no-work-in-inactive-session", { session: SESSION })));
  }, LIMIT);
  test("an agent may add to its own files and not to another's, and another session may not", async () => {
    const one = underWay();
    const agent = start(one, "digger", { brief: BRIEF });
    start(one, "filler");
    await using claude = inSession(one, SESSION);
    const own = await before(claude, "agent_add-files", given("digger", "b.ts"), agent);
    expect(answeredBy(await claude.send("agent_add-files", given("digger", "b.ts"), own.id))).toEqual(gave("digger", ["b.ts"], ["a.ts", "tests/a.test.ts", "b.ts"]));
    await using alone = inSession(one, ALONE);
    for (const [who, by, asks] of [[agent, "agent", claude], [null, "another-session", alone]] as const) {
      const { heard } = await before(asks, "agent_add-files", given("filler", "b.ts"), who);
      expect([heard.decision, heard.reasons]).toEqual(["refused", [turnedAway("agent_add-files", by)]]);
    }
    expect<unknown>(kept(one, ADDED)).toEqual([added("digger", "b.ts")]);
  }, LIMIT);
  test("what cannot be recorded is not given, which is said", async () => {
    const one = underWay();
    start(one, "digger", { brief: BRIEF });
    await using claude = inSession(one, SESSION);
    const [words, failed] = await unwritable(one, SESSION, () => answer(claude, "agent_add-files", given("digger", "b.ts")));
    expect([failed, words.includes("EACCES"), words.startsWith("bionic: digger was not given b.ts"), kept(one, ADDED)]).toEqual([true, true, true, []]);
  }, LIMIT);
});

// ---- what an agent delivered

describe("agent check-delivery", () => {
  const ARTIFACT = "Expected artifact: out/a.md";
  const at = ({ project }: World, path: string): string => join(project, path);

  test.each<readonly [string, readonly string[], (one: World) => void, Partial<Delivered>]>([
    ["has written its artifact", [ARTIFACT], (one) => put(at(one, "out/a.md"), "done"), { is: "delivered", artifact: "out/a.md" }],
    ["owes none", ["Deliverable-waiver: it only looks"], () => {}, { is: "waived", why: "it only looks" }],
    ["has written nothing", [ARTIFACT], () => {}, { is: "owed", artifact: "out/a.md", because: "missing" }],
    ["has left an empty file", [ARTIFACT], (one) => put(at(one, "out/a.md"), ""), { is: "owed", artifact: "out/a.md", because: "empty" }],
    ["has put a link there", [ARTIFACT], (one) => { put(at(one, "b.md"), "done"); put(at(one, "out/c.md"), ""); symlinkSync(at(one, "b.md"), at(one, "out/a.md")); }, { is: "owed", artifact: "out/a.md", because: "a-link" }],
    ["found the file there when it began", [ARTIFACT], (one) => { put(at(one, "out/a.md"), "old"); utimesSync(at(one, "out/a.md"), 1, 1); }, { is: "owed", artifact: "out/a.md", because: "older-than-the-start" }],
    ["has a path that leads out of the project", ["Expected artifact: ../a.md"], () => {}, { is: "owed", artifact: "../a.md", because: "climbs-out" }],
    ["wrote its progress a moment ago", [ARTIFACT, "Progress artifact: out/p.md", "Cadence: 15 min"], (one) => put(at(one, "out/p.md"), "begun"), { is: "at-work", artifact: "out/a.md", because: "missing", progress: "out/p.md" }],
  ])("an agent that %s is said to, and nothing is written", async (_, brief, left, facts) => {
    const one = underWay();
    start(one, "digger", { task: "T1", brief });
    left(one);
    const before = readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), "utf8");
    const all = done(delivery("digger", { task: "T1", ...facts }));
    expect(await twice(one, SESSION, "agent_check-delivery")).toEqual([all, all]);
    expect(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), "utf8")).toBe(before);
  }, LIMIT);
  test("every agent of the run is told, whichever session holds it, with how its entry was closed, and of a brief that is missing that", async () => {
    const one = underWay();
    start(one, "digger", { brief: ["Deliverable-waiver: it only looks"], closed: "ended" });
    start(one, "filler", { of: EARLIER, brief: "gone" });
    start(one, "stranger", { run: "refunds" });
    await using claude = inSession(one, SESSION);
    const [words, failed] = await answer(claude, "agent_check-delivery");
    const closedAt = words.match(/\(ended, at (\S+Z)\)/)?.[1] ?? "";
    expect(secondsOfWritten(closedAt)).toBeGreaterThan(0);
    expect<Answer>([words, failed]).toEqual(done(delivery("digger", { is: "waived", why: "it only looks", closed: "ended", closedAt }), delivery("filler", { is: "brief-not-read" })));
    expect(await answer(claude, "agent_check-delivery", { agent: "filler" })).toEqual(done(delivery("filler", { is: "brief-not-read" })));
    expect(await answer(claude, "agent_check-delivery", { agent: idFor("filler") })).toEqual(done(delivery("filler", { is: "brief-not-read" })));
  }, LIMIT);
  /** How many seconds ago the one agent of the run last showed itself. */
  async function shownBy(one: World): Promise<number> {
    await using claude = inSession(one, SESSION);
    const { result: { text } } = await claude.call(`${OWN_TOOL}agent_check-delivery`, {});
    return Date.now() / 1000 - secondsOfWritten(text.match(/is there at (\S+Z)/)?.[1] ?? "");
  }
  test.each<readonly [string, Start]>([["has no brief", {}], ["has a brief that is missing", { brief: "gone" }]])("more time for an agent that %s is a sign of it as it is for any other", async (_, started) => {
    const one = underWay();
    start(one, "digger", { began: 30, ...started });
    expect(await shownBy(one)).toBeGreaterThan(29 * MINUTE);
    keep(one, 5 * MINUTE, [{ kind: "agent-time-extended", agentCall: idOf("tool-call", callOf("digger")), minutes: 30, reason: "it digs on" }]);
    expect(await shownBy(one)).toBeLessThan(6 * MINUTE);
  }, LIMIT);
  test("when an agent last showed itself is when it last wrote, and where it wrote nothing when it began", async () => {
    const one = underWay();
    start(one, "digger", { brief: [ARTIFACT], began: 30 });
    const shown = (): Promise<number> => shownBy(one);
    expect(await shown()).toBeGreaterThan(29 * MINUTE);
    put(at(one, "out/a.md"), "done");
    expect(await shown()).toBeLessThan(MINUTE);
  }, LIMIT);
  test("an agent the run does not have is named with those it has, and a run without agents is said to have none", async () => {
    const one = underWay();
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_check-delivery")).toEqual(done(message("run-without-agents", { run: RUN })));
    start(one, "digger");
    expect(await answer(claude, "agent_check-delivery", { agent: "nobody" })).toEqual(not(message("agent-not-of-run", { agent: "nobody", run: RUN, agents: ["digger"] })));
  }, LIMIT);
  test("a session whose record is damaged is named, for an agent of it may be missing", async () => {
    const one = underWay();
    start(one, "digger");
    keepLines(one, ["{}"], EARLIER);
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_check-delivery")).toEqual(done(delivery("digger"), message("agents-not-read", { sessions: [EARLIER] })));
  }, LIMIT);
  test("it is asked by anyone of a run by its name, and a run that cannot be read or is none of the project's is refused", async () => {
    const one = underWay();
    start(one, "digger");
    await using alone = inSession(one, ALONE);
    expect(await answer(alone, "agent_check-delivery", { run: RUN })).toEqual(done(delivery("digger")));
    const other = await alone.call(`${OWN_TOOL}agent_check-delivery`, { run: "elsewhere" });
    expect([other.ran, other.before.reasons]).toEqual([false, [ruled("named-run-is-of-the-project", { named: "elsewhere", open: [RUN] })]]);
    unlinkSync(planAt(one));
    // What an agent delivered is not in the plan, so it is told without one.
    expect(await answer(alone, "agent_check-delivery", { run: RUN })).toEqual(done(delivery("digger")));
    writeFileSync(keptAt(one, runBegun.place, { run: RUN }), "{ damaged");
    expect(await answer(alone, "agent_check-delivery", { run: RUN })).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "not-read", plan: "not-read" })));
  }, LIMIT);
});

// ---- rulings

type Given = Extract<RunEntry["entry"], { readonly kind: "instruction-given" }>;
const OWN = { cause: "the bank gives no names", belongs: "the plan's second part", adds: 10 } as const;
const TEXT = "Use the id of the pond, not its name.";
const RULED = { text: TEXT, ...OWN } as const;
const instruction = (number: string, more: Partial<Given> = {}): Given =>
  ({ kind: "instruction-given", instruction: idOf("instruction", number), words: TEXT, task: null, agent: null, direction: null, own: { ...OWN, kept: null }, ...more });
const T1 = { task: idOf("task", "T1") } as const;

describe("agent rule", () => {
  type Told = FactsByMessage["agent-ruled"];
  const UNASKED = ruled("no-opinion-was-given", { of: "call", reason: noAnswerInWords({ why: "no-program", program: "claude" }) });
  const toldOf = (agent: string, ruling: string, more: Partial<Told> = {}): string => message("agent-ruled", { agent, ruling, task: "", byPrincipal: false, isClosed: false, ...more });
  const given = (one: World): readonly Given[] => entriesIn(one, RUN, "instruction-given");
  const opinions = (one: World): readonly string[] => entriesIn(one, RUN, "opinion-asked", "opinion-given", "opinion-kept").map(({ kind }) => kind);
  /** A second opinion that objects to the ruling as it stands. */
  const OBJECTION: readonly RunEntry["entry"][] = [
    { kind: "opinion-asked", opinion: idOf("opinion", "toolu_0"), question: "call", documents: [digestOfValue({ decided: TEXT, cause: OWN.cause, belongs: OWN.belongs })] },
    { kind: "opinion-given", opinion: idOf("opinion", "toolu_0"), result: "objects", reason: "the id is given anew each day", stands: null, file: null },
  ];

  test("it is kept for the agent's task after a second opinion was asked, and a core started again gives the next number", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    expect(await twice(one, SESSION, "agent_rule", { agent: "digger", ...RULED })).toEqual([done(UNASKED, toldOf("digger", "I1", { task: "T1" })), done(UNASKED, toldOf("digger", "I2", { task: "T1" }))]);
    expect(given(one)).toEqual([instruction("I1", T1), instruction("I2", T1)]);
    expect(opinions(one)).toEqual(["opinion-asked", "opinion-given", "opinion-asked", "opinion-given"]);
  }, LIMIT);
  test("one for an agent with no task is for that agent alone, by its id, and another agent of no task is not bound by it", async () => {
    const one = underWay();
    start(one, "digger");
    start(one, "filler");
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_rule", { agent: idFor("digger"), ...RULED })).toEqual(done(UNASKED, toldOf("digger", "I1")));
    expect(given(one)).toEqual([instruction("I1", { agent: idOf("agent", idFor("digger")) })]);
    expect(await answer(claude, "agent_rulings", { agent: "filler" })).toEqual(done(message("no-rulings-for-agent", { agent: "filler", run: RUN })));
  }, LIMIT);
  test("one of no task whose id is not known yet is refused, for its ruling would bind every agent", async () => {
    const one = underWay();
    start(one, "digger", { id: null });
    start(one, "filler", { id: null, task: "T2" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_rule", { agent: "digger", ...RULED })).toEqual(not(ruled("no-ruling-for-agent-not-reached", { agent: "digger" })));
    expect([given(one), opinions(one)]).toEqual([[], []]);
    expect(await answer(claude, "agent_rule", { agent: "filler", ...RULED })).toEqual(done(UNASKED, toldOf("filler", "I1", { task: "T2" })));
  }, LIMIT);
  test("one for an agent whose entry is closed is kept for its task, which is said", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1", closed: "ended" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_rule", { agent: "digger", ...RULED })).toEqual(done(UNASKED, toldOf("digger", "I1", { task: "T1", isClosed: true })));
    expect(given(one)).toEqual([instruction("I1", T1)]);
  }, LIMIT);
  test("under the principal's name it is asked about first, with no second opinion, and is recorded with their yes or not at all", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    await using claude = inSession(one, SESSION);
    const asks = { agent: "digger", ...RULED, byPrincipal: true };
    const no = await call(claude, "agent_rule", asks, "person-no");
    expect([no.before.decision, no.ran, given(one)]).toEqual(["asked", false, []]);
    const yes = await call(claude, "agent_rule", asks);
    expect(answerOf(yes)).toEqual(done(toldOf("digger", "I1", { task: "T1", byPrincipal: true })));
    expect(given(one)).toEqual([instruction("I1", { ...T1, own: null, direction: { how: "permission-prompt", call: idOf("tool-call", yes.id) } })]);
    expect(opinions(one)).toEqual([]);
  }, LIMIT);
  test("the principal is not asked for a yes to what would be refused: an agent on no list, one that is not reached, and one of a run that is closed", async () => {
    const one = underWay();
    start(one, "digger", { id: null });
    start(one, "stranger", { task: "T1", run: "refunds" });
    await using claude = inSession(one, SESSION);
    const asked = async (agent: string): Promise<readonly unknown[]> => {
      const { heard } = await before(claude, "agent_rule", { agent, ...RULED, byPrincipal: true });
      return [heard.decision, heard.reasons];
    };
    expect(await asked("nobody")).toEqual(["refused", [ruled("no-change-to-unlisted-agent", { agent: "nobody" })]]);
    expect(await asked("digger")).toEqual(["refused", [ruled("no-ruling-for-agent-not-reached", { agent: "digger" })]]);
    expect(await asked("stranger")).toEqual(["refused", [ruled("call-has-an-open-run", { why: "none", runs: ["refunds"] })]]);
    start(one, "filler", { task: "T1" });
    expect((await asked("filler"))[0]).toBe("asked");
    expect(given(one)).toEqual([]);
  }, LIMIT);
  test("what is promised is what happens: the agent is told it with its next tool call, and once", async () => {
    const one = underWay();
    const digger = start(one, "digger", { task: "T1" });
    start(one, "filler", { task: "T2", closed: "ended" });
    keepLines(one, ["{}"], EARLIER);
    await using claude = inSession(one, SESSION);
    const sessions = [EARLIER];
    const [words] = await answer(claude, "agent_rule", { agent: "digger", ...RULED });
    expect(words).toContain("It is told the ruling with its next tool call");
    expect(words.endsWith(message("agent-perhaps-taken-over", { agent: "digger", sessions }))).toBe(true);
    expect((await answer(claude, "agent_rule", { agent: "filler", ...RULED }))[0]).toContain("It is told the ruling only once it is set to work again");
    expect(await answer(claude, "agent_rule", { agent: "nobody", ...RULED })).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "nobody" }), message("agents-not-read", { sessions })));
    const reads = async (id: string): Promise<readonly string[]> =>
      (await claude.happened("PostToolUse", "Read", { ...digger, tool_use_id: id, tool_input: { file_path: join(one.project, "a.ts") }, tool_response: {} })).context;
    expect([await reads("toolu_r1"), await reads("toolu_r2")]).toEqual([[ruled("instruction-is-told-to-its-agent", { instructions: [`I1: ${TEXT}`] })], []]);
    expect(await answer(claude, "agent_rulings", { agent: "digger" })).toEqual(done(message("ruling-of-agent", { ruling: "I1", words: TEXT, to: "task", of: "T1", byPrincipal: false, isShown: true }), message("agents-not-read", { sessions })));
  }, LIMIT);
  test("over an objection nothing is recorded until it is kept with a reason, and a reason is taken over an objection alone", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    keepInRun(one, ago(20 * MINUTE), OBJECTION);
    const asks = { agent: "digger", ...RULED };
    const held = not(ruled("objection-is-answered-before-a-call", { of: "call", reason: "the id is given anew each day" }));
    expect(await twice(one, SESSION, "agent_rule", asks)).toEqual([held, held]);
    await using claude = inSession(one, SESSION);
    const keepDesign = "the id is kept in the file";
    // The opinion is on the ruling with its cause and its place: with another of the three it is another ruling.
    for (const other of [{ text: "Use its name." }, { cause: "haste" }, { belongs: "nowhere" }]) {
      expect(await answer(claude, "agent_rule", { ...asks, ...other, keepDesign })).toEqual(not(ruled("only-an-objection-is-kept-over", { of: "call" })));
    }
    expect(given(one)).toEqual([]);
    expect(await answer(claude, "agent_rule", { ...asks, keepDesign })).toEqual(done(toldOf("digger", "I1", { task: "T1" })));
    expect([given(one), opinions(one)]).toEqual([[instruction("I1", { ...T1, own: { ...OWN, kept: keepDesign } })], ["opinion-asked", "opinion-given", "opinion-kept"]]);
  }, LIMIT);
  test("a fresh model is asked about the ruling in an empty folder, with its cause and its place, and its objection holds the ruling back", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    const model = modelStandIn(objecting("It is given anew each day."));
    await using claude = inSession(one, SESSION, { env: { PATH: `${model.bin}:${WITH_BUN}` } });
    expect(await answer(claude, "agent_rule", { agent: "digger", ...RULED })).toEqual(not(ruled("objection-is-answered-before-a-call", { of: "call", reason: "It is given anew each day." })));
    const question = questionInWords({ of: "call", decided: TEXT, cause: OWN.cause, belongs: OWN.belongs }, FRESH_MODEL.asReported).raw;
    expect(model.asked().map(({ question: asked, holds }) => ({ asked, holds }))).toEqual([{ asked: question, holds: [] }]);
    expect([given(one), opinions(one)]).toEqual([[], ["opinion-asked", "opinion-given"]]);
  }, LIMIT);
  test("an agent that is on no list is refused, and nobody is asked about it", async () => {
    const one = underWay();
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_rule", { agent: "nobody", ...RULED })).toEqual(not(ruled("no-change-to-unlisted-agent", { agent: "nobody" })));
    expect(opinions(one)).toEqual([]);
  }, LIMIT);
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "agent_rule", { agent: "implementor", ...RULED }), LIMIT);
  testRunsThatCannotGoOn({
    tool: "agent_rule", given: { agent: "implementor", ...RULED }, standing: [], added: (where) => entriesIn(where, PAYMENTS, "instruction-given"), isSaid: (fault) => message("agent-not-ruled", { agent: "implementor", fault }),
  });
  test("with the principal's yes it is not recorded either where the run's record cannot be written, nor for an agent of a run that is not begun here", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    start(one, "stranger", { task: "T1", run: "refunds" });
    await using claude = inSession(one, SESSION);
    const record = keptAt(one, runRecord.place, { run: RUN });
    chmodSync(record, 0o400);
    const [words, failed] = await answer(claude, "agent_rule", { agent: "digger", ...RULED, byPrincipal: true });
    chmodSync(record, 0o600);
    expect([failed, words.includes("EACCES"), words.startsWith("bionic: no ruling was recorded for digger")]).toEqual([true, true, true]);
    // The ruling is of the run the agent works for, and not of the one its session directs.
    expect(await answer(claude, "agent_rule", { agent: "stranger", ...RULED })).toEqual(not(ruled("call-has-an-open-run", { why: "none", runs: ["refunds"] })));
    expect(given(one)).toEqual([]);
  }, LIMIT);
});

describe("agent rulings", () => {
  const line = (ruling: string, more: Partial<FactsByMessage["ruling-of-agent"]> = {}): string => message("ruling-of-agent", { ruling, words: TEXT, to: "agent", of: idFor("digger"), byPrincipal: false, isShown: false, ...more });
  const none = (agent: string): string => message("no-rulings-for-agent", { agent, run: RUN });
  const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } as const;
  const DIGGER = idOf("agent", idFor("digger"));

  test("it lists what binds the agent, with whose word it is and whether the agent was shown it, and the same by a core started again", async () => {
    const one = underWay();
    start(one, "digger", { task: "T1" });
    start(one, "filler", { task: "T2" });
    start(one, "unseen", { task: "T1", id: null });
    start(one, "helper");
    keepInRun(one, ago(20 * MINUTE), [
      instruction("I1", T1), instruction("I2", { direction: PROMPT, own: null }), instruction("I3", { agent: DIGGER }), instruction("I4", T1),
      { kind: "instruction-ended", instruction: idOf("instruction", "I4"), how: "withdrawn", home: null, direction: null },
      { kind: "instruction-shown", instruction: idOf("instruction", "I1"), agent: DIGGER },
    ]);
    const [toTask, toEvery] = [{ to: "task", of: "T1" }, { to: "every-agent", of: "", byPrincipal: true }] as const;
    const all = done(line("I1", { ...toTask, isShown: true }), line("I2", toEvery), line("I3"));
    expect(await twice(one, SESSION, "agent_rulings", { agent: "digger" })).toEqual([all, all]);
    await using claude = inSession(one, SESSION);
    for (const agent of ["filler", "helper"]) expect(await answer(claude, "agent_rulings", { agent })).toEqual(done(line("I2", toEvery)));
    // One whose id is not known was shown nothing, and has what is for its task.
    expect(await answer(claude, "agent_rulings", { agent: "unseen" })).toEqual(done(line("I1", toTask), line("I2", toEvery)));
  }, LIMIT);
  test("an agent nothing binds is said to have none, and one the run does not have is named with those it has", async () => {
    const one = underWay();
    start(one, "digger", { closed: "ended" });
    start(one, "stranger", { run: "refunds" });
    await using claude = inSession(one, SESSION);
    expect(await answer(claude, "agent_rulings", { agent: "digger" })).toEqual(done(none("digger")));
    for (const agent of ["nobody", "stranger"]) expect(await answer(claude, "agent_rulings", { agent })).toEqual(not(message("agent-not-of-run", { agent, run: RUN, agents: ["digger"] })));
  }, LIMIT);
  test("anyone may ask it of a run by its name, also of an agent another session holds, and a session that could not be read whole is named", async () => {
    const one = underWay();
    start(one, "digger", { of: EARLIER });
    keepLines(one, ["{}"], EARLIER);
    await using alone = inSession(one, ALONE);
    expect(await answer(alone, "agent_rulings", { agent: "digger", run: RUN })).toEqual(done(none("digger"), message("agents-not-read", { sessions: [EARLIER] })));
    writeFileSync(keptAt(one, runBegun.place, { run: RUN }), "{ damaged");
    expect(await answer(alone, "agent_rulings", { agent: "digger", run: RUN })).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "not-read", plan: "not-read" })));
  }, LIMIT);
});
