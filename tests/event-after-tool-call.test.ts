// What the event after a tool call does, from end to end: it joins an agent that was started to the entry made before its call and to the
// slot kept for it, adds nothing to the plan a write gave the session, keeps what a shell call showed, and tells an agent the instructions
// it has yet to be shown. Each case is put to the plugin as it ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { timestampAt } from "../payload/ts/core/time.ts";
import { FAILING_COMMAND } from "../payload/ts/domain/evidence/test-runs.ts";
import { agentJoin } from "../payload/ts/formats/claims/agent-join.ts";
import { read } from "../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { afterCall } from "../payload/ts/operations/events/after-tool-call.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, storeOf, type World } from "./start/planted.ts";
import { type ClaudeCode, type Ending, type Heard, shell } from "./stub/claude-code.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn } from "./support/admission-record.ts";
import { type Entry, headOf, heardOf, kept, open, type Setting, testEntries, TESTS, worldOf } from "./support/guarded-command.ts";
import { git } from "./support/host.ts";
import { CORE, keptAt, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { keepInRun, planAt, RUN, runEntriesOf } from "./support/run-on-disk.ts";
import { heldByCommand, intended } from "./support/shell-call.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
const WRITER = "bionic:implementor";

// ---- a call that has ended

interface Ended {
  readonly tool?: string;
  readonly input?: Readonly<Record<string, unknown>>;
  readonly response?: unknown;
  readonly call?: string;
  /** The agent that made the call. None for the main thread. */
  readonly by?: string;
}
const ends = (claude: ClaudeCode, { tool = "Read", input = { file_path: "/a" }, response = {}, call = "toolu_9", by }: Ended = {}): Promise<Heard> =>
  claude.happened("PostToolUse", tool, { tool_use_id: call, tool_input: input, tool_response: response, duration_ms: 5, ...(by === undefined ? {} : { agent_id: by, agent_type: WRITER }) });
/** A start is reported with the agent it started. */
const startEnds = (claude: ClaudeCode, call: string, agent: string | null, background = true): Promise<Heard> => ends(claude, {
  tool: "Agent", call, input: { description: "dig", prompt: "dig", subagent_type: WRITER, run_in_background: background }, response: { ...(agent === null ? {} : { agentId: agent }), status: background ? "async_launched" : "completed" },
});
const SAID_NOTHING = { decision: "none", reasons: [], context: [], notices: [] };
const answered = (one: Heard): readonly string[] => one.entries.map(({ came }) => came);

// ---- an agent that was started

const started = (call: string): SessionEntry["entry"] => ({ kind: "agent-started", agentCall: idOf("tool-call", call), name: call, role: WRITER, run: null, task: null, worktree: null, brief: null });
const takenBack = (call: string): SessionEntry["entry"] => ({ kind: "agent-entry-closed", agentCall: idOf("tool-call", call), how: "not-started" });
/** The request the start of this call made. */
const requested = (call: string): string => lineIn(valueOf(timestampAt(Date.now() / 1000)), {
  kind: "slot-requested", request: idOf("slot-request", call), harness: CORE, cores: 1, room: { inUse: 0, capacity: 8 }, work: { kind: "agent-start", session: idOf("session", SESSION), call: idOf("tool-call", call) },
});
const lapsed = (call: string): string => lineIn(at(9), { kind: "reservation-lapsed", request: idOf("slot-request", call) });
/** A session that made these starts, each with a reservation. */
function startsOf(calls: readonly string[], setting: Setting = {}, more: readonly string[] = []): World {
  const one = worldOf({ noRun: true, entries: calls.map(started), ...setting });
  keepInAdmission(one, [...calls.map(requested), ...more]);
  return one;
}
/** The agent the entry of a call is joined to. */
function joinedTo(one: World, call: string): string | null {
  const path = keptAt(one, agentJoin.place, { "tool-call": call });
  if (!existsSync(path)) return null;
  const join = valueOf(read(agentJoin, { ok: true, value: new Uint8Array(readFileSync(path)) }));
  return join.found ? join.value.agent : null;
}
const joinsIn = (one: World): readonly unknown[] => admissionOf(one).entries.flatMap((entry) => (entry.kind === "reservation-joined" ? [[String(entry.request), String(entry.agent)]] : []));

describe("an agent that was started", () => {
  test("is joined to the entry of its call and holds the slot that was kept for it, and the event says nothing", async () => {
    const one = startsOf(["toolu_1"]);
    await using claude = open(one);
    const heard = await startEnds(claude, "toolu_1", "a111");
    expect(heard).toMatchObject(SAID_NOTHING);
    expect(answered(heard)).toEqual(["answer"]);
    expect(joinedTo(one, "toolu_1")).toBe("a111");
    expect(joinsIn(one)).toEqual([["toolu_1", "a111"]]);
    expect(admissionOf(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);

  test("is joined once however often its start is reported, and no other agent is joined to its entry after it", async () => {
    const one = startsOf(["toolu_1"]);
    await using claude = open(one);
    for (const agent of ["a111", "a111", "a222"]) expect(answered(await startEnds(claude, "toolu_1", agent))).toEqual(["answer"]);
    expect([joinedTo(one, "toolu_1"), joinsIn(one)]).toEqual(["a111", [["toolu_1", "a111"]]]);
  }, LIMIT);

  test("has its slot joined by a second report where the first was lost after the join", async () => {
    const one = startsOf(["toolu_1"]);
    await using claude = open(one);
    await startEnds(claude, "toolu_1", "a111");
    writeFileSync(admissionAt(one), `\n${requested("toolu_1")}`);
    // Nobody but the agent the entry is joined to is given that slot.
    await startEnds(claude, "toolu_1", "a222");
    expect(joinsIn(one)).toEqual([]);
    await startEnds(claude, "toolu_1", "a111");
    expect(joinsIn(one)).toEqual([["toolu_1", "a111"]]);
  }, LIMIT);

  test("is joined to its own call's entry where two starts are reported at one moment", async () => {
    const one = startsOf(["toolu_1", "toolu_2"]);
    await using claude = open(one);
    await Promise.all([startEnds(claude, "toolu_2", "a222"), startEnds(claude, "toolu_1", "a111")]);
    expect([joinedTo(one, "toolu_1"), joinedTo(one, "toolu_2")]).toEqual(["a111", "a222"]);
    expect([...joinsIn(one)].toSorted()).toEqual([["toolu_1", "a111"], ["toolu_2", "a222"]]);
  }, LIMIT);

  for (const [what, one, agent, background, slots] of [
    ["an agent that was waited for holds no slot, for it has ended", () => startsOf(["toolu_1"]), "a111", false, 1],
    ["one whose reservation has lapsed holds none", () => startsOf(["toolu_1"], {}, [lapsed("toolu_1")]), "a111", true, 0],
  ] as const) test(`${what}, and is joined to its entry all the same`, async () => {
    const where = one();
    await using claude = open(where);
    expect(answered(await startEnds(claude, "toolu_1", agent, background))).toEqual(["answer"]);
    expect([joinedTo(where, "toolu_1"), joinsIn(where), admissionOf(where).standing.length]).toEqual(["a111", [], slots]);
  }, LIMIT);

  test("that asked for no slot is joined to its entry, and admission control's record is not made for it", async () => {
    const one = worldOf({ noRun: true, entries: [started("toolu_1")] });
    await using claude = open(one);
    await startEnds(claude, "toolu_1", "a111");
    expect([joinedTo(one, "toolu_1"), existsSync(admissionAt(one))]).toEqual(["a111", false]);
  }, LIMIT);

  for (const [what, setting, agent] of [
    ["no entry was made for the call", { entries: [] }, "a111"],
    ["the entry was taken back, as its start was refused", { entries: [started("toolu_1"), takenBack("toolu_1")] }, "a111"],
    ["the report names no agent", {}, null],
  ] as const) test(`is joined to nothing where ${what}`, async () => {
    const one = startsOf(["toolu_1", "toolu_2"], { entries: [...setting.entries ?? [started("toolu_1")], started("toolu_2")] });
    await using claude = open(one);
    const heard = await startEnds(claude, "toolu_1", agent);
    expect([answered(heard), heard.context]).toEqual([["answer"], []]);
    await startEnds(claude, "toolu_2", "a222");
    expect([joinedTo(one, "toolu_1"), joinedTo(one, "toolu_2")]).toEqual([null, "a222"]);
    expect(joinsIn(one)).toEqual([["toolu_2", "a222"]]);
  }, LIMIT);

  test("no message to an agent joins anything, though it is reported with the agent it reached", async () => {
    const one = startsOf(["toolu_1", "toolu_2"]);
    await using claude = open(one);
    await ends(claude, { tool: "SendMessage", call: "toolu_1", input: { to: "a111", message: "dig on" }, response: { agentId: "a111" } });
    await startEnds(claude, "toolu_2", "a222");
    expect([joinedTo(one, "toolu_1"), joinedTo(one, "toolu_2"), joinsIn(one)]).toEqual([null, "a222", [["toolu_2", "a222"]]]);
  }, LIMIT);

  test("where the session's record is damaged the event fails, joins nothing and holds nothing up", async () => {
    const one = startsOf(["toolu_1"]);
    appendFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), "\n{}\n");
    await using claude = open(one);
    const heard = await startEnds(claude, "toolu_1", "a111");
    expect(heard).toMatchObject(SAID_NOTHING);
    expect([answered(heard), joinedTo(one, "toolu_1"), admissionOf(one).entries.length]).toEqual([["failure"], null, 1]);
  }, LIMIT);

  test("where the join cannot be kept the event fails, and the agent is given no slot", async () => {
    const one = startsOf(["toolu_1"]);
    const folder = dirname(keptAt(one, agentJoin.place, { "tool-call": "toolu_1" }));
    mkdirSync(folder, { recursive: true, mode: 0o700 });
    chmodSync(folder, 0o500);
    await using claude = open(one);
    expect(answered(await startEnds(claude, "toolu_1", "a111"))).toEqual(["failure"]);
    expect(admissionOf(one).entries).toHaveLength(1);
  }, LIMIT);

  test("where the slot cannot be joined the event fails, and the agent is joined to its entry all the same", async () => {
    const one = startsOf(["toolu_1"]);
    chmodSync(admissionAt(one), 0o400);
    await using claude = open(one);
    expect(answered(await startEnds(claude, "toolu_1", "a111"))).toEqual(["failure"]);
    expect([joinedTo(one, "toolu_1"), joinsIn(one)]).toEqual(["a111", []]);
  }, LIMIT);
});

// ---- the plan a write gave the session

test("a write of a plan leaves the one entry that was made before it, and nothing more once it has ended", async () => {
  const one = worldOf({ noRun: true });
  const head = ["governing-skill: canonical-sdlc", "sdlc-step: 4", "canonical_sdlc_version: 15", "intent: build", "rigor: double", "scale: wave", "surface_type: cli", "language: none", "has_ui: false", "multi_agent: true", "deploy_target: none", "model_plan: none"];
  await using claude = open(one);
  const { before, ran, after } = await claude.call("Write", { file_path: planAt(one), content: `---\n${head.join("\n")}\n---\n# A plan\n\n## Goal\n\nThe pond is dug.\n` });
  expect([before.reasons, ran]).toEqual([[], true]);
  expect(after).toMatchObject(SAID_NOTHING);
  expect(kept(one, "session-plan-set").map(({ plan }) => plan)).toEqual([planAt(one)]);
}, LIMIT);

// ---- what a shell call showed

const MAIN = "main-checkout";
/** A shell call the event before it may have recorded something for. */
function shellEnds(claude: ClaudeCode, ending: Ending, { command = TESTS, ...ended }: Omit<Ended, "tool" | "input" | "response"> & { readonly command?: string } = {}): Promise<Heard> {
  if (ending.ends !== "passed") throw new Error("this event follows a call that did not fail");
  return ends(claude, { tool: "Bash", input: { command }, response: ending.response, ...ended });
}
/** What is said of a run that passed in a session whose shell has shown no failure, or has lost one. */
const doesNotCount = (one: World, shellOf: "not-shown" | "loses-a-failure"): string =>
  wordingOfRule({ rule: "passing-test-run-needs-a-shown-failure", facts: { commit: headOf(one.project), type: FAILING_COMMAND, shell: shellOf } });
const SHOWN = { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_f"), exitLine: "Exit code 1" } as const;
const isOfNoCommit = (one: World): string => wordingOfRule({ rule: "test-run-is-of-committed-code", facts: { commit: headOf(one.project), found: "uncommitted-change" } });

describe("a shell call", () => {
  test("whose commit was let through leaves the one entry that was made before it", async () => {
    const one = worldOf({});
    await using claude = open(one);
    await heardOf(claude, one, "git commit --allow-empty -m x", {}, { call: "toolu_9" });
    const before = kept(one, "action-let-through");
    expect(before).toMatchObject([{ action: "commit" }]);
    const heard = await shellEnds(claude, shell.passed("[work 1a2b3c] x"), { command: "git commit --allow-empty -m x" });
    expect(heard).toMatchObject(SAID_NOTHING);
    expect([answered(heard), kept(one, "action-let-through")]).toEqual([["answer"], before]);
  }, LIMIT);

  test("that ran the tests to their end is recorded as passed, with the command as it ran, and its first report counts", async () => {
    const one = worldOf({ entries: [SHOWN] });
    intended(one, { call: "toolu_9" });
    await using claude = open(one);
    for (const command of [`rtk ${TESTS}`, TESTS]) expect(await shellEnds(claude, shell.passed("12 passed"), { command })).toMatchObject(SAID_NOTHING);
    expect(testEntries(one, MAIN).slice(1)).toMatchObject([{ call: "toolu_9", entry: { kind: "test-run-reported", report: { as: "passed" }, ran: `rtk ${TESTS}`, state: { commit: headOf(one.project), clean: true } } }]);
  }, LIMIT);

  test("that passed in a session whose shell has shown no failure is recorded, and is said not to count until the command it names has failed", async () => {
    const one = worldOf({});
    intended(one, { call: "toolu_9" });
    await using claude = open(one);
    const heard = await shellEnds(claude, shell.passed("12 passed"));
    expect([answered(heard), heard.context]).toEqual([["answer"], [doesNotCount(one, "not-shown")]]);
    expect(testEntries(one, MAIN).slice(1)).toMatchObject([{ entry: { kind: "test-run-reported", report: { as: "passed" } } }]);
    expect(kept(one, "failure-shown")).toEqual([]);
  }, LIMIT);

  test("of the command that must fail that is reported as passed is kept so, and no run that passed counts from then on, whatever else has failed", async () => {
    const one = worldOf({ entries: [SHOWN] });
    await using claude = open(one);
    for (const call of ["toolu_f1", "toolu_f2"]) await heardOf(claude, one, FAILING_COMMAND, {}, { call });
    // Under the id of no such command it is a command like any other.
    for (const call of ["toolu_f1", "toolu_f1", "toolu_f3"]) expect(await shellEnds(claude, shell.passed(""), { call, command: `rtk ${FAILING_COMMAND}` })).toMatchObject(SAID_NOTHING);
    // One that went on in the background was not seen to end.
    expect(await shellEnds(claude, shell.wentOn(), { call: "toolu_f2", command: FAILING_COMMAND })).toMatchObject(SAID_NOTHING);
    expect(kept(one, "failing-command-reported")).toEqual([{ kind: "failing-command-reported", shellCall: idOf("tool-call", "toolu_f1"), as: "passed" }]);
    intended(one, { call: "toolu_9" });
    expect((await shellEnds(claude, shell.passed("12 passed"))).context).toEqual([doesNotCount(one, "loses-a-failure")]);
  }, LIMIT);

  test("under the id of no test run is none, though it ran the very same command", async () => {
    const one = worldOf({});
    intended(one, { call: "toolu_9" });
    await using claude = open(one);
    expect((await shellEnds(claude, shell.passed("12 passed"), { call: "toolu_10" })).context).toEqual([]);
    expect(testEntries(one, MAIN)).toHaveLength(1);
  }, LIMIT);

  test("that is evidence of nothing is told of before the instructions of the agent that made it", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    intended(one, { call: "toolu_9", clean: false });
    await using claude = open(one);
    expect((await shellEnds(claude, shell.passed("12 passed"), { by: "a1" })).context).toEqual([[isOfNoCommit(one), ...tells("i1")].join("\n\n")]);
  }, LIMIT);

  for (const [what, ending, standing] of [
    ["has ended", shell.passed("done"), ["toolu_8"]],
    ["went on in the background", shell.wentOn(), ["toolu_9", "toolu_8"]],
    ["was cut off, which may be either", shell.cutOff(), ["toolu_9", "toolu_8"]],
    ["is reported in a form nobody knows", { ends: "passed", response: "done", text: "done" }, ["toolu_9", "toolu_8"]],
  ] as const satisfies readonly (readonly [string, Ending, readonly string[]])[]) test(`of a heavy command that ${what} leaves these slots: ${standing.join(" and ")}`, async () => {
    const one = worldOf({});
    for (const call of ["toolu_9", "toolu_8"]) heldByCommand(one, call);
    await using claude = open(one);
    expect(answered(await shellEnds(claude, ending, { command: "npm test" }))).toEqual(["answer"]);
    expect(admissionOf(one).standing).toEqual([...standing]);
  }, LIMIT);

  test("where the record of the test runs is damaged, the event fails, tells no instruction and records none as shown, and gives the slot back", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    intended(one, { call: "toolu_9" });
    heldByCommand(one, "toolu_9");
    const record = keptAt(one, testRuns.place, { worktree: MAIN });
    appendFileSync(record, "\n{}\n");
    await using claude = open(one);
    const heard = await shellEnds(claude, shell.passed("12 passed"), { by: "a1" });
    expect(heard).toMatchObject(SAID_NOTHING);
    expect([answered(heard), shownIn(one), admissionOf(one).standing]).toEqual([["failure"], [], []]);
    // The next call of any other tool tells it.
    expect((await ends(claude, { by: "a1", call: "toolu_10" })).context).toEqual(tells("i1"));
  }, LIMIT);

  test("in a session in which bionic is not active leaves nothing and gives nothing back", async () => {
    const one = worldOf({ inactive: true });
    intended(one, { call: "toolu_9" });
    heldByCommand(one, "toolu_9");
    await using claude = open(one);
    const heard = await shellEnds(claude, shell.passed("12 passed"));
    expect([answered(heard), heard.context, testEntries(one, MAIN).length, admissionOf(one).standing]).toEqual([["answer"], [], 1, ["toolu_9"]]);
  }, LIMIT);
});

// ---- a commit none of bionic's rules was asked about

const COMMIT = "git commit --allow-empty -qm x";
const unadmittedIn = (one: World): readonly string[] => runEntriesOf(one).flatMap((entry) => (entry.kind === "commit-not-admitted" ? [String(entry.commit)] : []));
const overUnadmitted = (...commits: readonly string[]): string => wordingOfRule({ rule: "no-commit-over-an-unadmitted-one", facts: { commits } });
/** A call that was typed as another command, and that another plugin made a commit of after the guardrail was asked. */
async function commitsUnasked(claude: ClaudeCode, folder: string): Promise<string> {
  const { ran, after } = await claude.call("Bash", { command: "ls" }, { rewritten: { command: COMMIT }, runs: () => { git(folder, "commit", "--allow-empty", "-qm", "x"); return shell.passed(""); } });
  expect([ran, after?.entries, after?.context]).toEqual([true, [{ tool: "after-tool-call", came: "answer" }], []]);
  return headOf(folder);
}
/** A task's worktree whose branch holds such a commit, and the shell that stands in it. */
async function treeWithOne(setting: Setting = {}): Promise<{ readonly one: World; readonly folder: string; readonly claude: ClaudeCode; readonly commit: string }> {
  const one = worldOf({ worktrees: { w1: { task: "T1" }, w2: { task: "T1" } }, ...setting });
  const folder = join(one.project, ".worktrees/w1");
  const claude = session(SHIPPED, { session: SESSION, members: { cwd: folder } }, one);
  return { one, folder, claude, commit: await commitsUnasked(claude, folder) };
}

describe("a commit none of bionic's rules was asked about", () => {
  test("is recorded, and the next one over it is refused and names it, until an action by hand names it with a reason", async () => {
    const { one, folder, claude, commit } = await treeWithOne();
    await using _ = claude;
    expect(unadmittedIn(one)).toEqual([commit]);
    const next = async (call: string): Promise<Heard> => heardOf(claude, one, COMMIT, {}, { folder, call });
    const refused = await next("toolu_1");
    expect([refused.decision, refused.reasons]).toEqual(["refused", [overUnadmitted(commit)]]);
    expect(overUnadmitted(commit)).toContain(commit);
    // The principal may let it through, as the offer says.
    expect(kept(one, "refused").map(({ key }) => key?.rules)).toEqual([["no-commit-over-an-unadmitted-one"]]);
    // Nothing else waits for it.
    expect((await heardOf(claude, one, "git status", {}, { folder, call: "toolu_2" })).decision).toBe("none");
    keepInRun(one, at(6), [{ kind: "manual-action", action: `unjudged commit ${commit.slice(0, 12)}`, reason: "cut short", direction: null }]);
    expect((await next("toolu_3")).decision).toBe("refused");
    keepInRun(one, at(7), [{ kind: "manual-action", action: `unjudged commit ${commit}`, reason: "read by hand", direction: null }]);
    expect((await next("toolu_4")).decision).toBe("none");
  }, LIMIT);

  test.each<readonly [string, (one: World, folder: string) => void, string]>([
    ["once it was taken back", (_, folder) => { git(folder, "reset", "-q", "--soft", "HEAD^"); }, ".worktrees/w1"],
    ["once the working branch holds it", ({ project }) => { git(project, "merge", "-q", "--no-ff", "-m", "land", "wt/w1"); }, ".worktrees/w1"],
    ["in a worktree whose branch does not hold it", () => {}, ".worktrees/w2"],
  ])("holds no commit up %s", async (_, then, where) => {
    const { one, folder, claude } = await treeWithOne();
    await using __ = claude;
    expect((await heardOf(claude, one, COMMIT, {}, { folder })).reasons).toHaveLength(1);
    then(one, folder);
    expect((await heardOf(claude, one, COMMIT, {}, { folder: join(one.project, where), call: "toolu_2" })).decision).toBe("none");
  }, LIMIT);

  test("is named after the instructions an agent has yet to read", async () => {
    const by = { type: WRITER, joined: { task: "T1", worktree: "w1" } };
    const { one, folder, claude, commit } = await treeWithOne({ by, run: [instruct("i1", "T1")] });
    await using _ = claude;
    const unread = wordingOfRule({ rule: "no-commit-under-unread-instructions", facts: { instructions: ["i1: Do i1."] } });
    expect((await heardOf(claude, one, COMMIT, { by }, { folder })).reasons).toEqual([[unread, overUnadmitted(commit)].join("\n\n")]);
  }, LIMIT);

  test.each<readonly [string, string, Ending, string, number]>([
    ["that went on in the background", COMMIT, shell.wentOn(), "toolu_9", 1],
    ["that was let through with it", COMMIT, shell.passed(""), "toolu_let", 0],
    ["made in a repository that is not the project's", "git -C /tmp commit -m x", shell.passed(""), "toolu_9", 0],
    ["that only prints the words", `echo ${COMMIT}`, shell.passed(""), "toolu_9", 0],
  ])("of a call %s: of '%s'", async (_, command, ending, call, count) => {
    const one = worldOf({});
    await using claude = open(one);
    await heardOf(claude, one, COMMIT, {}, { call: "toolu_let" });
    expect(answered(await shellEnds(claude, ending, { command, call }))).toEqual(["answer"]);
    expect(unadmittedIn(one)).toEqual(Array.from({ length: count }, () => String(headOf(one.project))));
  }, LIMIT);

  test("is recorded in the run an agent was started for, and where no run is open or bionic is not active nowhere", async () => {
    const one = worldOf({ by: T1 });
    await using claude = open(one);
    await shellEnds(claude, shell.passed(""), { command: COMMIT, by: "a1" });
    expect(unadmittedIn(one)).toEqual([headOf(one.project)]);
    const inactive = worldOf({ inactive: true });
    await using other = open(inactive);
    expect(answered(await shellEnds(other, shell.passed(""), { command: COMMIT }))).toEqual(["answer"]);
    expect(unadmittedIn(inactive)).toEqual([]);
    const closed = worldOf({ run: [{ kind: "run-closed", how: "finished", reason: null }] });
    await using third = open(closed);
    expect(answered(await shellEnds(third, shell.passed(""), { command: COMMIT }))).toEqual(["answer"]);
    expect(unadmittedIn(closed)).toEqual([]);
  }, LIMIT);

  test("where it cannot be recorded the event fails, and the slot of the call is given back all the same", async () => {
    const one = worldOf({});
    heldByCommand(one, "toolu_9");
    chmodSync(keptAt(one, runRecord.place, { run: RUN }), 0o400);
    await using claude = open(one);
    expect(answered(await shellEnds(claude, shell.passed(""), { command: COMMIT }))).toEqual(["failure"]);
    expect([unadmittedIn(one), admissionOf(one).standing]).toEqual([[], []]);
  }, LIMIT);
});

// ---- what an agent is told

const T1 = { type: WRITER, joined: { task: "T1" } };
const UNJOINED = { type: WRITER };
const instruct = (name: string, task: string | null = null, agent: string | null = null): Entry => ({
  kind: "instruction-given", instruction: idOf("instruction", name), words: `Do ${name}.`, task: task === null ? null : idOf("task", task), agent: agent === null ? null : idOf("agent", agent), own: null, direction: null,
});
const shown = (name: string, agent = "a1"): Entry => ({ kind: "instruction-shown", instruction: idOf("instruction", name), agent: idOf("agent", agent) });
const tells = (...names: readonly string[]): readonly string[] => [wordingOfRule({ rule: "instruction-is-told-to-its-agent", facts: { instructions: names.map((name) => `${name}: Do ${name}.`) } })];
/** What the run's record says was shown: each instruction, to whom, and by which call. */
function shownIn(one: World): readonly unknown[] {
  const { entries } = valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, runRecord.place, { run: RUN }))) }));
  return entries.flatMap(({ entry, call }: RunEntry) => (entry.kind === "instruction-shown" ? [[String(entry.instruction), String(entry.agent), call === null ? null : String(call)]] : []));
}

describe("an instruction", () => {
  test("is told to its agent with the next call it makes, of whatever tool, and with none after it", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    await using claude = open(one);
    expect((await ends(claude, { by: "a1", call: "toolu_7" })).context).toEqual(tells("i1"));
    expect(shownIn(one)).toEqual([["i1", "a1", "toolu_7"]]);
    expect((await ends(claude, { by: "a1", call: "toolu_8", tool: "Bash", input: { command: "ls" }, response: { stdout: "" } })).context).toEqual([]);
    expect(shownIn(one)).toHaveLength(1);
  }, LIMIT);

  test("is told in its order beside another, in one text, and each is recorded for itself", async () => {
    const one = worldOf({ by: T1, run: [instruct("i2"), instruct("i1", "T1"), instruct("i3", "T2")] });
    await using claude = open(one);
    expect((await ends(claude, { by: "a1" })).context).toEqual(tells("i2", "i1"));
    expect(shownIn(one)).toEqual([["i2", "a1", "toolu_9"], ["i1", "a1", "toolu_9"]]);
  }, LIMIT);

  test("once told holds up no commit, which it does until then", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    await using claude = open(one);
    const commit = () => heardOf(claude, one, "git commit -m x", { by: T1 });
    expect((await ends(claude, { by: "a1" })).context).toEqual(tells("i1"));
    const held = wordingOfRule({ rule: "no-commit-under-unread-instructions", facts: { instructions: ["i1: Do i1."] } });
    expect((await commit()).reasons).not.toContain(held);
    const untold = worldOf({ by: T1, run: [instruct("i1")] });
    await using other = open(untold);
    expect((await heardOf(other, untold, "git commit -m x", { by: T1 })).reasons).toContain(held);
  }, LIMIT);

  test("that is refused a commit with is shown by that call, and is not told after it", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    await using claude = open(one);
    await heardOf(claude, one, "git commit -m x", { by: T1 }, { call: "toolu_5" });
    expect(shownIn(one)).toEqual([["i1", "a1", "toolu_5"]]);
    expect((await ends(claude, { by: "a1" })).context).toEqual([]);
  }, LIMIT);

  test("is told by one of two calls that end at one moment, and is told", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1"), instruct("i2")] });
    await using claude = open(one);
    const told = await Promise.all(["toolu_7", "toolu_8"].map((call) => ends(claude, { by: "a1", call })));
    const lines = told.flatMap(({ context }) => context.flatMap((text) => text.split("\n").slice(1)));
    expect(lines.toSorted()).toEqual(["i1: Do i1.", "i2: Do i2."]);
  }, LIMIT);

  test("that another call recorded first is left to that call, and the rest are told", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1"), instruct("i2")] });
    const store = await storeOf(one);
    // The last thing read before an instruction is recorded is the clock, so this is where the other call comes in between.
    const overtaken = { ...clock, passed: () => { keepInRun(one, at(5), [shown("i1")]); return 0; } };
    const told = await afterCall({ session: idOf("session", SESSION), agent: idOf("agent", "a1"), toolCall: idOf("tool-call", "toolu_9"), folder: one.project, ended: { of: "other" } }, { clock: overtaken, store, over: new AbortController().signal, deadline: 1 });
    expect(told.map((one): string => wordingOfRule(one))).toEqual([...tells("i2")]);
    expect(shownIn(one)).toEqual([["i1", "a1", null], ["i1", "a1", "toolu_9"], ["i2", "a1", "toolu_9"]]);
  }, LIMIT);

  for (const [what, setting, by, context] of [
    ["an agent no entry is joined to is told those to everybody", { by: UNJOINED, run: [instruct("i1", "T1"), instruct("i2")] }, "a1", tells("i2")],
    ["an agent is told one that was shown to another agent", { by: T1, run: [instruct("i1"), shown("i1", "a2")] }, "a1", tells("i1")],
    ["an agent is told none that is for another task", { by: T1, run: [instruct("i1", "T2")] }, "a1", []],
    ["an agent is told one that is for it alone, and none that is for another agent, also of its task", { by: T1, run: [instruct("i1", null, "a2"), instruct("i2", "T1", "a2"), instruct("i3", null, "a1")] }, "a1", tells("i3")],
    ["an agent is told none that was taken back", { by: T1, run: [instruct("i1"), { kind: "instruction-ended", instruction: idOf("instruction", "i1"), how: "withdrawn", home: null, direction: null }] }, "a1", []],
    ["the main thread is told none", { by: T1, run: [instruct("i1")] }, undefined, []],
    ["nobody is told one of a run that is closed", { by: T1, run: [instruct("i1"), { kind: "run-closed", how: "finished", reason: null }] }, "a1", []],
    ["nobody is told anything in a session in which bionic is not active", { by: T1, inactive: true, run: [instruct("i1")] }, "a1", []],
  ] as const satisfies readonly (readonly [string, Setting, string | undefined, readonly string[]])[]) test(what, async () => {
    const one = worldOf(setting);
    const before = shownIn(one).length;
    await using claude = open(one);
    const heard = await ends(claude, by === undefined ? {} : { by });
    expect([answered(heard), heard.context]).toEqual([["answer"], context]);
    expect(shownIn(one)).toHaveLength(before + context.length);
  }, LIMIT);

  test("is told to nobody where no run is open", async () => {
    const one = worldOf({ noRun: true, by: T1 });
    await using claude = open(one);
    const heard = await ends(claude, { by: "a1" });
    expect([answered(heard), heard.context]).toEqual([["answer"], []]);
  }, LIMIT);

  test("is not recorded as shown once the answer is late, so that a commit still waits for it", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    const store = await storeOf(one);
    const call = { session: idOf("session", SESSION), agent: idOf("agent", "a1"), toolCall: idOf("tool-call", "toolu_9"), folder: one.project, ended: { of: "other" } } as const;
    const told = (deadline: number) => afterCall(call, { clock, store, over: new AbortController().signal, deadline });
    expect(await told(clock.passed())).toEqual([]);
    expect(shownIn(one)).toEqual([]);
    await using claude = open(one);
    expect((await heardOf(claude, one, "ls", { by: T1 })).decision).toBe("none");
    expect((await heardOf(claude, one, "git commit -m x", { by: T1 })).reasons).toContain(wordingOfRule({ rule: "no-commit-under-unread-instructions", facts: { instructions: ["i1: Do i1."] } }));
    const other = worldOf({ by: T1, run: [instruct("i1")] });
    expect(await afterCall(call, { clock, store: await storeOf(other), over: new AbortController().signal, deadline: clock.passed() + 60 })).toHaveLength(1);
    expect(shownIn(other)).toHaveLength(1);
  }, LIMIT);

  test("is not told where the run's record is damaged: the event fails, and holds nothing up", async () => {
    const one = worldOf({ by: T1, run: [instruct("i1")] });
    const record = keptAt(one, runRecord.place, { run: RUN });
    appendFileSync(record, "\n{}\n");
    const text = readFileSync(record, "utf8");
    await using claude = open(one);
    const heard = await ends(claude, { by: "a1" });
    expect(heard).toMatchObject(SAID_NOTHING);
    expect(answered(heard)).toEqual(["failure"]);
    expect(readFileSync(record, "utf8")).toBe(text);
  }, LIMIT);
});
