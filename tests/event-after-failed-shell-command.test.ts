// What the event after a shell command that failed does, from end to end: it keeps that the session's shell reports a failure, by the line
// with the exit code and with nothing the command printed, keeps how a test run ended, and gives the slot of a heavy command back. Each
// case is put to the plugin as it ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { FAILING_COMMAND } from "../payload/ts/domain/evidence/test-runs.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import type { World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { admissionAt, admissionOf } from "./support/admission-record.ts";
import { headOf, heardOf, kept, open, type Setting, testEntries, TESTS, worldOf } from "./support/guarded-command.ts";
import { keptAt, SESSION } from "./support/recorded-session.ts";
import { runEntriesOf } from "./support/run-on-disk.ts";
import { heldByCommand, intended } from "./support/shell-call.ts";

const LIMIT = 60_000;
const MAIN = "main-checkout";

interface Failed {
  readonly error?: string;
  readonly interrupted?: boolean;
  readonly call?: string;
  readonly command?: string;
  readonly by?: string;
}
const fails = (claude: ClaudeCode, { error = "Exit code 1", interrupted = false, call = "toolu_9", command = "ls nowhere", by }: Failed = {}): Promise<Heard> =>
  claude.happened("PostToolUseFailure", "Bash", {
    tool_use_id: call, tool_input: { command }, error, is_interrupt: interrupted, duration_ms: 5, ...(by === undefined ? {} : { agent_id: by, agent_type: "bionic:implementor" }),
  });
const SAID_NOTHING = { decision: "none", reasons: [], context: [], notices: [] };
const answered = ({ entries }: Heard): readonly string[] => entries.map(({ came }) => came);
async function after(setting: Setting, failed: Failed, then: (one: World) => void = () => {}): Promise<{ readonly one: World; readonly heard: Heard }> {
  const one = worldOf(setting);
  then(one);
  await using claude = open(one);
  return { one, heard: await fails(claude, failed) };
}
/** All that bionic keeps of this world, as text. */
function everythingKept({ git, project, claudeHome }: World): string {
  const textOf = (folder: string): string => readdirSync(folder, { withFileTypes: true, recursive: true }).filter((one) => one.isFile()).map((one) => readFileSync(join(one.parentPath, one.name), "utf8")).join("\n");
  return [join(git, "bionic-3"), join(project, ".bionic"), claudeHome].map(textOf).join("\n");
}

describe("a command that failed", () => {
  test.each([1, 2, 127])("by itself, with exit code %d, leaves the line with its code, and nothing is said", async (code) => {
    const { one, heard } = await after({ noRun: true }, { error: `Exit code ${code}\nls: nowhere` });
    expect(heard).toMatchObject(SAID_NOTHING);
    expect(answered(heard)).toEqual(["answer"]);
    expect(kept(one, "failure-shown").map(({ shellCall, exitLine }) => [String(shellCall), exitLine])).toEqual([["toolu_9", `Exit code ${code}`]]);
  }, LIMIT);

  test("leaves nothing it printed and nothing of its text in any file of bionic's", async () => {
    const { one } = await after({}, { command: "fetch --by OSPREY-TYPED", error: "Exit code 3\nOSPREY-PRINTED\nand more" });
    expect(everythingKept(one)).toContain("Exit code 3");
    expect(everythingKept(one)).not.toContain("OSPREY");
  }, LIMIT);

  test.each<readonly [string, Failed]>([
    ["was ended as a timed-out one may be, with 128", { error: "Exit code 128" }], ["was ended by a signal", { error: "Exit code 137\nkilled" }],
    ["was interrupted", { error: "Exit code 1", interrupted: true }], ["is reported with no exit code", { error: "Command timed out" }],
  ])("but that %s shows nothing of the shell", async (_, failed) => {
    const one = worldOf({ noRun: true });
    await using claude = open(one);
    expect(answered(await fails(claude, failed))).toEqual(["answer"]);
    expect(kept(one, "failure-shown")).toEqual([]);
    await fails(claude, { call: "toolu_10" });
    expect(kept(one, "failure-shown").map(({ shellCall }) => String(shellCall))).toEqual(["toolu_10"]);
  }, LIMIT);

  test("of an agent shows it of the shell too", async () => {
    const { one } = await after({ noRun: true }, { by: "a1" });
    expect(kept(one, "failure-shown")).toHaveLength(1);
  }, LIMIT);

  test("and is the command that must fail is kept as reported, so that it counts again what an earlier report of it took away", async () => {
    const lost = { kind: "failing-command-reported", shellCall: idOf("tool-call", "toolu_8"), as: "passed" } as const;
    const one = worldOf({ noRun: true, entries: [lost] });
    await using claude = open(one);
    await heardOf(claude, one, FAILING_COMMAND, {}, { call: "toolu_9" });
    // The same words under another id are of no command that was seen before it ran.
    for (const call of ["toolu_10", "toolu_9", "toolu_9"]) expect(await fails(claude, { call, command: FAILING_COMMAND })).toMatchObject(SAID_NOTHING);
    expect(kept(one, "failing-command-reported")).toEqual([lost, { ...lost, shellCall: idOf("tool-call", "toolu_9"), as: "failed" }]);
  }, LIMIT);

  test.each<readonly [string, Failed]>([["was interrupted", { interrupted: true }], ["is reported with no exit code", { error: "Command timed out" }], ["was ended by a signal", { error: "Exit code 137" }]])(
    "and is the command that must fail, but %s, is no report of it", async (_, failed) => {
      const one = worldOf({ noRun: true });
      await using claude = open(one);
      await heardOf(claude, one, FAILING_COMMAND, {}, { call: "toolu_9" });
      expect(answered(await fails(claude, { command: FAILING_COMMAND, ...failed }))).toEqual(["answer"]);
      expect([kept(one, "failing-command-intended").length, kept(one, "failing-command-reported")]).toEqual([1, []]);
    }, LIMIT);

  test("in a session in which bionic is not active leaves nothing", async () => {
    const { one, heard } = await after({ inactive: true }, {}, (world) => { intended(world, { call: "toolu_9" }); heldByCommand(world, "toolu_9"); });
    expect([answered(heard), heard.context]).toEqual([["answer"], []]);
    expect([kept(one, "failure-shown"), testEntries(one, MAIN).length, admissionOf(one).standing]).toEqual([[], 1, ["toolu_9"]]);
  }, LIMIT);
});

test("a commit by a call that failed is not recorded as one no rule was asked about, for none may have been made", async () => {
  const { one, heard } = await after({}, { command: "git commit -m x" });
  expect(answered(heard)).toEqual(["answer"]);
  expect(runEntriesOf(one).filter(({ kind }) => kind === "commit-not-admitted")).toEqual([]);
  // It was read all the same.
  expect(kept(one, "failure-shown")).toHaveLength(1);
}, LIMIT);

describe("a test run", () => {
  test("that failed is recorded with the line of its exit code and the command as it ran, and shows a failure too", async () => {
    const { one, heard } = await after({}, { command: `rtk ${TESTS}`, error: "Exit code 2\n1 failed" }, (world) => intended(world, { call: "toolu_9" }));
    expect(heard).toMatchObject(SAID_NOTHING);
    const [, report, ...more] = testEntries(one, MAIN);
    expect(more).toEqual([]);
    expect(report).toMatchObject({ call: "toolu_9", session: SESSION, entry: { kind: "test-run-reported", report: { as: "failed", exitLine: "Exit code 2" }, ran: `rtk ${TESTS}`, state: { commit: headOf(one.project), clean: true } } });
    expect(kept(one, "failure-shown")).toHaveLength(1);
  }, LIMIT);

  test("is that of its call alone: a failure under another id, of the very same command, is none", async () => {
    const { one, heard } = await after({}, { command: TESTS, call: "toolu_10" }, (world) => intended(world, { call: "toolu_9" }));
    expect([heard.context, testEntries(one, MAIN).length, kept(one, "failure-shown").length]).toEqual([[], 1, 1]);
  }, LIMIT);

  test("that is reported twice keeps its first report", async () => {
    const one = worldOf({});
    intended(one, { call: "toolu_9" });
    await using claude = open(one);
    for (const code of [1, 2]) await fails(claude, { command: TESTS, error: `Exit code ${code}` });
    expect(testEntries(one, MAIN).slice(1)).toMatchObject([{ entry: { report: { as: "failed", exitLine: "Exit code 1" } } }]);
  }, LIMIT);

  test("whose shell stands in another worktree afterwards was not seen after it, and the answer says so", async () => {
    const { one, heard } = await after({}, { command: TESTS }, (world) => intended(world, { call: "toolu_9", worktree: "w1" }));
    expect(heard.context).toEqual([wordingOfRule({ rule: "test-run-is-of-committed-code", facts: { commit: headOf(one.project), found: "state-not-read" } })]);
    expect(testEntries(one, "w1")[1]).toMatchObject({ entry: { kind: "test-run-reported", state: null } });
  }, LIMIT);

  test.each(["Exit code 1", "Command timed out"])("of a heavy command has its slot given back, whatever it is reported as: %s", async (error) => {
    const { one, heard } = await after({}, { error }, (world) => { heldByCommand(world, "toolu_9"); heldByCommand(world, "toolu_8"); });
    expect([answered(heard), admissionOf(one).standing]).toEqual([["answer"], ["toolu_8"]]);
  }, LIMIT);
});

describe("where the store cannot be read or written", () => {
  const damaged = (path: string): void => appendFileSync(path, "\n{}\n");
  test.each<readonly [string, (one: World) => void]>([
    ["the session's record is damaged", (one) => damaged(keptAt(one, sessionRecord.place, { session: SESSION }))],
    ["the record of the test runs is damaged", (one) => damaged(keptAt(one, testRuns.place, { worktree: MAIN }))],
    ["the record of the test runs cannot be written", (one) => chmodSync(keptAt(one, testRuns.place, { worktree: MAIN }), 0o400)],
  ])("%s, the event fails and holds nothing up, and the slot is given back all the same", async (_, then) => {
    const { one, heard } = await after({}, { command: TESTS }, (world) => { intended(world, { call: "toolu_9" }); heldByCommand(world, "toolu_9"); then(world); });
    expect(heard).toMatchObject(SAID_NOTHING);
    expect([answered(heard), admissionOf(one).standing]).toEqual([["failure"], []]);
    expect(readFileSync(keptAt(one, testRuns.place, { worktree: MAIN }), "utf8")).not.toContain("test-run-reported");
  }, LIMIT);

  test("the slot cannot be given back, the event fails, and what the run showed is kept", async () => {
    const { one, heard } = await after({}, { command: TESTS }, (world) => { intended(world, { call: "toolu_9" }); heldByCommand(world, "toolu_9"); chmodSync(admissionAt(world), 0o400); });
    expect(answered(heard)).toEqual(["failure"]);
    expect(testEntries(one, MAIN)).toHaveLength(2);
  }, LIMIT);
});
