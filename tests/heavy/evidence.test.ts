// What a run of the tests is evidence of, from end to end: the full test command is typed through the stub, the events before and after it
// are put to the plugin as it ships, and the evidence is worked out from what the two of them recorded.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { shownFailure, testRunEvidence, testRunsOf } from "../../payload/ts/domain/evidence/test-runs.ts";
import type { TestRunEvidence } from "../../payload/ts/domain/evidence/types.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { sessionOf } from "../../payload/ts/operations/sessions.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, storeOf, type World } from "../start/planted.ts";
import { type Called, type ClaudeCode, type Ending, type How, shell } from "../stub/claude-code.ts";
import { admissionOf, quiet } from "../support/admission-record.ts";
import { headOf, type Setting, testEntries, TESTS, worldOf } from "../support/guarded-command.ts";
import { answered, heldFor, openWith, tryAgainAt } from "../support/held-command.ts";
import { git } from "../support/host.ts";
import { SESSION } from "../support/recorded-session.ts";
import { committed, put } from "../support/run-on-disk.ts";
import { answer } from "../support/tool-answers.ts";

const LIMIT = 60_000;
const MAIN = "main-checkout";

/** A project at work on a machine with room, so that no test run waits for any. */
function project(setting: Setting = {}): World {
  const one = worldOf(setting);
  quiet(one);
  return one;
}
/** A session whose shell stands in this folder. */
const standingIn = (one: World, cwd: string): ClaudeCode => session(SHIPPED, { session: SESSION, members: { cwd } }, one);
const typed = (claude: ClaudeCode, how: How, command = TESTS): Promise<Called> => claude.call("Bash", { command }, how);
/** The one command that shows that the session's shell reports a failure, without which no run that passed counts. */
const failureShown = (claude: ClaudeCode): Promise<Called> => typed(claude, { runs: () => shell.failed(2, "no such file") }, "ls nowhere");

/** What each test run that was recorded is evidence of. */
async function evidenceIn(one: World, worktree = MAIN): Promise<readonly TestRunEvidence[]> {
  const shown = shownFailure(await sessionOf(idOf("session", SESSION), await storeOf(one)));
  return testRunsOf(idOf("worktree", worktree), testEntries(one, worktree)).map((run) => testRunEvidence(run, shown));
}
type Found = "state-not-read" | "uncommitted-change" | "other-commit";
const ofNoCommit = (commit: string, found: Found): string => wordingOfRule({ rule: "test-run-is-of-committed-code", facts: { commit, found } });
const notToItsEnd = (commit: string): string => wordingOfRule({ rule: "test-run-ran-to-its-end", facts: { commit } });
const isOneSentence = (text: string): boolean => text.trim().match(/[.!?](?=\s|$)/g)?.length === 1;

const ENDS = [["passed", () => shell.passed("12 passed"), "after-tool-call"], ["failed", () => shell.failed(1, "1 failed"), "after-failed-shell-command"]] as const;
const ignores = ({ project: folder }: World): void => put(join(folder, ".gitignore"), ".bionic/\n.worktrees/\nmore\n");
const unknownFile = ({ project: folder }: World): void => put(join(folder, "new.txt"), "x");

/** The full test run of a project with a runner of its own, which is promised every core of the machine. */
const RUNNER = "tests/run.sh";
/** A project whose work is over and whose runner has timed tests, with a release before this version. */
function withTimedTests(): World {
  const task = idOf("task", "T1");
  const one = worldOf({
    configuration: "watch-interval: 600\n", head: ["regression: end"], tasks: ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |"],
    run: [{ kind: "task-started", task, worktree: null }, { kind: "task-dropped", task, reason: "not wanted", direction: null }],
  });
  git(one.project, "branch", "trunk");
  git(one.project, "tag", "v1", "trunk");
  const runner = "#!/bin/sh\n# It takes --only and --timed.\n";
  committed(one.project, { [RUNNER]: runner, "tests/speed.test.sh": "#!/bin/sh\n# timed\n" });
  chmodSync(join(one.project, RUNNER), 0o755);
  git(one.project, "commit", "-q", "-a", "-m", "the runner runs");
  return one;
}
/** The command a tool names for the timed tests. */
async function timedCommand(claude: ClaudeCode, tool: "test_regression-status" | "test_measure-again"): Promise<string> {
  const [words] = await answer(claude, tool);
  const [command] = /tests\/run\.sh --timed [^\n`]*2>&1/.exec(words) ?? [];
  if (command === undefined) throw new Error(`${tool} names no command: ${words}`);
  return command;
}
/** One turn up to the full test run that ends so: the command that measures the missed limits again is named, and nothing holds a slot before that run. */
async function fullRunThat(claude: ClaudeCode, one: World, ending: () => Ending): Promise<{ readonly full: Called; readonly again: string }> {
  await failureShown(claude);
  await typed(claude, { runs: () => shell.passed("Gating: 1 passed, 0 failed") }, RUNNER);
  const missed = "timed: start 11 10\nspeed.test.sh: 8/9 passed, 1 failed\nGating: 0 passed, 1 failed\nFailed:\n    - speed.test.sh\n";
  const first = await timedCommand(claude, "test_regression-status");
  await typed(claude, { runs: () => { put(/>\| (\S+) 2>&1$/.exec(first)?.[1] ?? "", missed); return shell.failed(1); } }, first);
  const again = await timedCommand(claude, "test_measure-again");
  expect([again.includes("--pairs"), admissionOf(one).standing]).toEqual([true, []]);
  return { full: await typed(claude, { runs: ending }, RUNNER), again };
}

describe("EVIDENCE", () => {
  for (const [shows, ending, event] of ENDS) {
    test(`a run that ${shows} over a worktree that is clean both times is evidence of its commit, and nothing is said of it`, async () => {
      const one = project();
      await using claude = standingIn(one, one.project);
      await failureShown(claude);
      const { ran, after } = await typed(claude, { runs: ending });
      expect([ran, after?.entries, after?.context]).toEqual([true, [{ tool: event, came: "answer" }], []]);
      expect(await evidenceIn(one)).toMatchObject([{ shows, commit: headOf(one.project) }]);
    }, LIMIT);

    test.each<readonly [string, (one: World) => void, (one: World) => void, Found]>([
      ["a change before the call", ignores, () => {}, "uncommitted-change"],
      ["a change that is found only after it", () => {}, ignores, "uncommitted-change"],
      ["a file git does not know before the call", unknownFile, () => {}, "uncommitted-change"],
      ["a file git does not know that is found only after it", () => {}, unknownFile, "uncommitted-change"],
      ["a commit that was made while it ran", () => {}, ({ project: folder }) => { committed(folder, { "a.txt": "a" }); }, "other-commit"],
      ["a repository git does not answer in after it", () => {}, ({ git }) => put(join(git, "HEAD"), "nothing"), "state-not-read"],
    ])(`a run that ${shows}, with %s, is evidence of nothing, and the answer says so in one sentence`, async (_, before, during, found) => {
      const one = project();
      const commit = headOf(one.project);
      before(one);
      await using claude = standingIn(one, one.project);
      await failureShown(claude);
      const { ran, after } = await typed(claude, { runs: () => { during(one); return ending(); } });
      expect([ran, after?.entries]).toEqual([true, [{ tool: event, came: "answer" }]]);
      expect(after?.context).toEqual([ofNoCommit(commit, found)]);
      expect(after?.context.every(isOneSentence)).toBe(true);
      expect(await evidenceIn(one)).toEqual([{ shows: "nothing", why: found }]);
    }, LIMIT);

    test(`a run that ${shows}, whose command another plugin rewrote, is the one that was typed, by the id of its call`, async () => {
      const one = project();
      const rewritten = { command: `rtk ${TESTS}`, timeout: 5000 };
      await using claude = standingIn(one, one.project);
      await failureShown(claude);
      const { id, after } = await typed(claude, { rewritten, runs: ending });
      expect(after?.context).toEqual([]);
      expect(await evidenceIn(one)).toMatchObject([{ shows, commit: headOf(one.project) }]);
      const [run, ...others] = testRunsOf(idOf("worktree", MAIN), testEntries(one, MAIN));
      expect(others).toEqual([]);
      expect(run).toMatchObject({ call: id, intended: { command: TESTS }, reported: { ran: maskCommand({ raw: rewritten.command }) } });
    }, LIMIT);

    test(`a run that ${shows} in a task's worktree is evidence of the commit that one is at, whatever the main checkout holds`, async () => {
      const one = project({ worktrees: { w1: { task: "T1" } } });
      const folder = join(one.project, ".worktrees/w1");
      const commit = committed(folder, { "a.txt": "a" });
      unknownFile(one);
      await using claude = standingIn(one, folder);
      await failureShown(claude);
      expect((await typed(claude, { runs: ending })).after?.context).toEqual([]);
      expect(await evidenceIn(one, "w1")).toMatchObject([{ shows, commit }]);
      expect(testEntries(one, MAIN)).toEqual([]);
    }, LIMIT);
  }

  test.each<readonly [string, () => Ending, string]>([
    ["went on in the background", () => shell.wentOn("3 passed so far"), "after-tool-call"],
    ["was cut off", () => shell.cutOff("3 passed so far"), "after-tool-call"],
    ["is reported in a form nobody knows", () => ({ ends: "passed", response: { output: "12 passed" }, text: "12 passed" }), "after-tool-call"],
    ["was interrupted", shell.interrupted, "after-failed-shell-command"],
    ["was ended by a signal", () => shell.failed(137, "killed"), "after-failed-shell-command"],
    ["failed with no exit code in its report", () => ({ ends: "failed", error: "Command timed out", interrupted: false }), "after-failed-shell-command"],
  ])("a run that %s is evidence of nothing, and the answer says so", async (_, ending, event) => {
    const one = project();
    await using claude = standingIn(one, one.project);
    await failureShown(claude);
    const { after } = await typed(claude, { runs: ending });
    expect(after?.entries).toEqual([{ tool: event, came: "answer" }]);
    expect(after?.context).toEqual([notToItsEnd(headOf(one.project))]);
    expect(await evidenceIn(one)).toEqual([{ shows: "nothing", why: "not-reported" }]);
    // One that ended by itself is evidence beside it.
    await typed(claude, { runs: () => shell.passed("12 passed") });
    expect(await evidenceIn(one)).toMatchObject([{ shows: "nothing" }, { shows: "passed" }]);
  }, LIMIT);

  test("a run no event follows is evidence of nothing", async () => {
    const one = project();
    await using claude = standingIn(one, one.project);
    await failureShown(claude);
    const { ran, after } = await typed(claude, { runs: () => shell.unreported("refused") });
    expect([ran, after]).toEqual([true, null]);
    expect(await evidenceIn(one)).toEqual([{ shows: "nothing", why: "not-reported" }]);
  }, LIMIT);

  test.each([` ${TESTS}`, `${TESTS} `, `${TESTS};`, `${TESTS} a.test.sh`, `: && ${TESTS}`, `${TESTS} | tail -1`])("the command typed as '%s' is no run that was named, and is evidence of nothing", async (command) => {
    const one = project();
    await using claude = standingIn(one, one.project);
    const called = await typed(claude, { runs: () => shell.passed("12 passed") }, command);
    expect(called.after?.context ?? []).toEqual([]);
    expect(testEntries(one, MAIN)).toEqual([]);
    await typed(claude, { runs: () => shell.passed("12 passed") });
    expect(testEntries(one, MAIN)).toHaveLength(2);
  }, LIMIT);

  test("a run in the background is evidence of nothing, and one in the foreground after it is", async () => {
    const one = project();
    await using claude = standingIn(one, one.project);
    await failureShown(claude);
    await claude.call("Bash", { command: TESTS, run_in_background: true }, { runs: () => shell.passed("12 passed") });
    expect(testEntries(one, MAIN)).toEqual([]);
    await typed(claude, { runs: () => shell.passed("12 passed") });
    expect(await evidenceIn(one)).toMatchObject([{ shows: "passed" }]);
  }, LIMIT);

  // No turn ends in between: what gives the cores back is the report of the call.
  for (const [shows, ending] of ENDS) test(`a full test run that ${shows} gives its cores back as it is reported, and the command that measures the missed limits again goes on in the same turn`, async () => {
    const one = withTimedTests();
    await using claude = openWith(heldFor(3), one);
    const { full, again } = await fullRunThat(claude, one, ending);
    expect([full.ran, admissionOf(one).standing]).toEqual([true, []]);
    const next = await typed(claude, {}, again);
    expect([next.before.decision, next.before.reasons, next.ran]).toEqual(["none", [], true]);
  }, LIMIT);
  test("a full test run that went on in the background keeps its cores, and the command that measures the missed limits again finds no room", async () => {
    const one = withTimedTests();
    await using claude = openWith(heldFor(3), one);
    const { full, again } = await fullRunThat(claude, one, () => shell.wentOn());
    expect([full.ran, admissionOf(one).standing]).toEqual([true, [full.id]]);
    tryAgainAt(await answered(claude, one, again));
  }, LIMIT);
});
