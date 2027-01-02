// The two tools on the full test run, each from end to end through the stub to the plugin as it ships. A command they name is typed as it
// stands, so the event before the shell call judges it and keeps what was to run, a shell runs it against a runner that prints what the case
// hands it, and the event after the call keeps how it ended.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { chmodSync, readFileSync, symlinkSync, unlinkSync, utimesSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { short } from "../../payload/ts/core/text/commit.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { type ClaudeCode, shell } from "../stub/claude-code.ts";
import { quiet } from "../support/admission-record.ts";
import { type Entry, headOf, open, type Setting, testEntries, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, planAt, put, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { answer, done, expectOnlyTheOrchestrator, message, not, ruled } from "../support/tool-answers.ts";
import { ALONE, inSession, twoRuns } from "../support/two-runs.ts";

const LIMIT = 120_000;
const MAIN = "main-checkout";

// ---- a project whose own runner has a timed test, and a release before this version

const RUNNER = "tests/run.sh";
const RUNNER_TEXT = `#!/bin/sh\n# It takes --only and --timed, and prints what the case put beside it.\ncat .git/prints\nexit "$(cat .git/ends)"\n`;
const TIMED_FILE = { "tests/speed.test.sh": "#!/bin/sh\n# timed\n" } as const;
/** Every task of the plan is over, so the machine is quiet. */
const BUILT: readonly Entry[] = [
  { kind: "task-started", task: idOf("task", "T1"), worktree: null }, { kind: "task-dropped", task: idOf("task", "T1"), reason: "not wanted", direction: null },
];
interface Project {
  readonly files?: Readonly<Record<string, string>>;
  readonly setting?: Setting;
  /** Nothing was released before. */
  readonly isFirst?: true;
}
function project({ files = TIMED_FILE, setting = {}, isFirst }: Project = {}): World {
  const one = worldOf({
    configuration: "watch-interval: 600\n", head: ["regression: end"], tasks: ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |"], run: BUILT, entries: [{ kind: "failure-shown", shellCall: idOf("tool-call", "toolu_f"), exitLine: "Exit code 1" }],
    ...setting,
  });
  git(one.project, "branch", "trunk");
  if (isFirst !== true) git(one.project, "tag", "v1", "trunk");
  put(join(one.project, RUNNER), RUNNER_TEXT);
  chmodSync(join(one.project, RUNNER), 0o755);
  committed(one.project, { [RUNNER]: RUNNER_TEXT, ...files });
  return one;
}

// ---- a command as it is typed and reported

interface Ends {
  readonly passed: boolean;
  readonly prints?: string;
  /** What befalls the project between the end of the command and the report of it. */
  readonly meanwhile?: () => void;
  /** The folder holds a change that is not committed once it ended. */
  readonly leavesAChange?: true;
  /** Nothing is reported of it. */
  readonly goesOn?: true;
}
/**
 * Has the command typed on the main thread and run by a shell, with the events before it and after it as the harness sends them. The
 * figure a quiet machine is laid with counts for half a minute, so it is laid again for each command.
 */
async function typed(claude: ClaudeCode, one: World, command: string, { passed, prints = "", meanwhile, leavesAChange, goesOn }: Ends): Promise<void> {
  quiet(one);
  const { ran, before } = await claude.call("Bash", { command }, {
    runs: (_, id) => {
      expect(testEntries(one, MAIN).find(({ call }) => String(call) === id)?.entry).toMatchObject({ kind: "test-run-intended", command });
      writeFileSync(join(one.git, "prints"), prints);
      writeFileSync(join(one.git, "ends"), passed ? "0" : "1");
      const { status: code, stdout } = spawnSync("sh", ["-c", command], { cwd: one.project, encoding: "utf8" });
      expect(code).toBe(passed ? 0 : 1);
      meanwhile?.();
      if (leavesAChange === true) put(join(one.project, "left.txt"), "1\n");
      if (goesOn === true) return shell.unreported("");
      return passed ? shell.passed(stdout) : shell.failed(1, stdout);
    },
  });
  expect([ran, before.reasons]).toEqual([true, []]);
}
/** The session is in a turn from now on, and a run that it begins goes on in it. */
const inATurn = (one: World): void => keepLines(one, [lineOf(clock.now(), { kind: "turn-started", turn: 1 })]);
const ok = (names: readonly string[]): string => `${names.map((name) => `timed: ${name} 1 10`).join("\n")}\nspeed.test.sh: 9/9 passed, 0 failed\nGating: 1 passed, 0 failed\n`;
const slow = (...names: readonly string[]): string => `${names.map((name) => `timed: ${name} 11 10`).join("\n")}\nspeed.test.sh: ${9 - names.length}/9 passed, ${names.length} failed\nGating: 0 passed, 1 failed\nFailed:\n    - speed.test.sh\n`;
/** Five pairs of each limit: of the last release, and of this version. */
const pairs = (release: number, version: number, ...names: readonly string[]): string =>
  `${names.flatMap((name) => [1, 2, 3, 4, 5].flatMap((pair) => [`timed: ${name} ${release} 10 last ${pair}`, `timed: ${name} ${version} 10 this ${pair}`])).join("\n")}\nspeed.test.sh: 9/9 passed, 0 failed\nGating: 1 passed, 0 failed\n`;
/** What the runner prints where it starts no test, with the code of a failure. */
const ORDER = "tests/run.sh: refused — the user's order stands: \"no tests today\" (given 2026-12-31). Nothing was run.\ntests/run.sh: only the user lifts it, in their own words; ask the user.";
const SETTLED = "tests/run.sh: refused — the proof of 0123abcd is settled (green); a run nothing owes is the person's.\ntests/run.sh: owed, and run: any run in a row's own tree. Nothing was run.";
const BUSY = "Gating: 0 passed, 1 failed\nFailed:\n    - speed.test.sh (not measured, the machine was busy)\n";

const outputOf = (one: World, which: "first" | "again"): string => join(one.project, ".bionic/state", `timed-tests-${which}-${short(headOf(one.project))}.log`);
const firstOf = (one: World): string => `${RUNNER} --timed >| ${outputOf(one, "first")} 2>&1`;
const againOf = (one: World, ...limits: readonly string[]): string => `${RUNNER} --timed --pairs ${short(git(one.project, "rev-parse", "v1"))} ${limits.join(" ")} >| ${outputOf(one, "again")} 2>&1`;
const evidenceIn = (one: World): readonly unknown[] => runEntriesOf(one).filter(({ kind }) => kind === "evidence-recorded");
const recorded = (one: World, value: string, failed: readonly string[], which: "first" | "again" = "first") => ({ kind: "evidence-recorded", step: 4, name: "timed-test-run", value, failed, commit: headOf(one.project), file: outputOf(one, which) });

// ---- what they say

type Status = FactsByMessage["regression-status"];
const status = (one: World, facts: Partial<Status>): string => message("regression-status", { branch: "work", head: headOf(one.project), state: "never-run", at: "", failed: [], changed: "", due: "due", count: 0, landed: 0, ...facts });
const passedHere = (one: World): string => status(one, { state: "passed", at: headOf(one.project), due: "ran-here" });
const NOT_WAITING = { missed: [], release: "", why: "" } as const;
const stands = (one: World, is: "first" | "under-way" | "not-read", more = {}): string => message("timed-tests-stand", { commit: headOf(one.project), is, ...NOT_WAITING, ...more });
const told = (one: World, run: "full" | "first" | "again", command: string): string => ruled("full-test-run-is-told", { run, commit: headOf(one.project), command });
const nothingThere = (one: World, is: Parameters<typeof message<"timed-tests-stand">>[1]["is"], more: Partial<FactsByMessage["timed-tests-stand"]> = {}): string =>
  ruled("missed-limits-are-there-to-measure", { commit: headOf(one.project), is, ...NOT_WAITING, ...more });

const regressionStatus = (claude: ClaudeCode): ReturnType<typeof answer> => answer(claude, "test_regression-status");
const measureAgain = (claude: ClaudeCode): ReturnType<typeof answer> => answer(claude, "test_measure-again");
/** The same call again, in a core that was started after the first was ended. */
async function restarted(one: World, ask: (claude: ClaudeCode) => ReturnType<typeof answer>): ReturnType<typeof answer> {
  await using claude = open(one);
  return await ask(claude);
}

// ---- the tests

describe("test regression-status", () => {
  test("names the command of a full test run that is due, letter by letter, then says what it showed and which timed tests are due", async () => {
    const one = project();
    {
      await using claude = open(one);
      const due = done(status(one, {}), told(one, "full", RUNNER));
      expect(await regressionStatus(claude)).toEqual(due);
      await typed(claude, one, RUNNER, { passed: true });
      expect(await regressionStatus(claude)).toEqual(done(passedHere(one), stands(one, "first"), told(one, "first", firstOf(one))));
      expect(evidenceIn(one)).toEqual([]);
    }
    expect(await restarted(one, regressionStatus)).toEqual(done(passedHere(one), stands(one, "first"), told(one, "first", firstOf(one))));
  }, LIMIT);
  test("says that it failed and which tests failed there, where the record names them", async () => {
    const one = project();
    await using claude = open(one);
    await typed(claude, one, RUNNER, { passed: false });
    const facts = { state: "failed", at: headOf(one.project), due: "ran-here" } as const;
    expect(await regressionStatus(claude)).toEqual(done(status(one, facts)));
    await claude[Symbol.asyncDispose]();
    const named = project();
    await using other = open(named);
    await typed(other, named, RUNNER, { passed: false });
    keepInRun(named, at(9), [{ kind: "evidence-recorded", step: 5, name: "full-test-run", value: "failed", failed: ["tests/a.test.sh"], commit: headOf(named.project), file: null }]);
    expect(await regressionStatus(other)).toEqual(done(status(named, { ...facts, at: headOf(named.project), failed: ["tests/a.test.sh"] })));
  }, LIMIT);
  test("says why a run that was made counts for nothing, and that code landed since the last that passed", async () => {
    const one = project({ setting: { entries: [] } });
    await using claude = open(one);
    await typed(claude, one, RUNNER, { passed: true });
    expect(await regressionStatus(claude)).toEqual(done(status(one, {}), message("test-run-shows-nothing", { of: "full", why: "no-shown-failure" }), told(one, "full", RUNNER)));
    await claude[Symbol.asyncDispose]();

    const moved = project({ files: {} });
    await using other = open(moved);
    await typed(other, moved, RUNNER, { passed: true });
    const passed = headOf(moved.project);
    expect(await regressionStatus(other)).toEqual(done(status(moved, { state: "passed", at: passed, due: "ran-here" })));
    const changed = committed(moved.project, { "a.ts": "1" });
    expect(await regressionStatus(other)).toEqual(done(status(moved, { state: "changed-since", at: passed, changed }), told(moved, "full", RUNNER)));
  }, LIMIT);
  test("says what has landed of what the plan waits for, that agents are at work, and that a run is under way", async () => {
    const counted = project({ setting: { head: ["regression: 3"], tasks: ["| T1 | 4 | build | Dig | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Fill | - | 30 | - | b.ts | - |"], run: [] } });
    await using claude = open(counted);
    expect(await regressionStatus(claude)).toEqual(done(status(counted, { due: "later", count: 3, landed: 1 })));
    await claude[Symbol.asyncDispose]();

    const busy = project({ setting: { by: { type: "bionic:implementor", joined: {} } } });
    await using second = open(busy);
    const [words, failed] = await regressionStatus(second);
    expect([failed, words.includes("digger"), words.includes(ruled("full-test-run-is-told", { run: "full", commit: headOf(busy.project), command: RUNNER }))]).toEqual([false, true, false]);
    await second[Symbol.asyncDispose]();

    const running = project();
    await using third = open(running);
    inATurn(running);
    await typed(third, running, RUNNER, { passed: true, goesOn: true });
    expect(await regressionStatus(third)).toEqual(done(status(running, { due: "under-way" })));
    await using another = inSession(running, ALONE);
    expect(await answer(another, "test_regression-status", { run: RUN })).toEqual(done(status(running, { due: "under-way" })));
  }, LIMIT);
  test("names no command while the agents of another session cannot be read, since one may be at work", async () => {
    const one = project();
    keepLines(one, [lineOf(at(2), { kind: "turn-started", turn: 1 })], ALONE);
    await using claude = open(one);
    expect(await regressionStatus(claude)).toEqual(done(status(one, {}), told(one, "full", RUNNER)));
    chmodSync(keptAt(one, sessionRecord.place, { session: ALONE }), 0);
    const [words, failed] = await regressionStatus(claude);
    expect([failed, words.startsWith(status(one, {})), words.includes(told(one, "full", RUNNER))]).toEqual([false, true, false]);
    expect(words).toContain(ruled("full-test-run-waits-for-work-under-way", { commit: headOf(one.project), atWork: [], ended: [], isRead: false }));
  }, LIMIT);
  test("names no command to another session while the record of the one that directs the run cannot be read, for a run of it may go on", async () => {
    const one = project();
    await using another = inSession(one, ALONE);
    expect(await answer(another, "test_regression-status", { run: RUN })).toEqual(done(status(one, {}), told(one, "full", RUNNER)));
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0);
    const [words, failed] = await answer(another, "test_regression-status", { run: RUN });
    expect([failed, words.startsWith(`bionic: which command tests the run ${RUN} is not known, so none is named: `), words.includes(SESSION)]).toEqual([true, true, true]);
  }, LIMIT);
  test("says why a run of the timed tests counts for nothing, and names the same command again", async () => {
    const one = project();
    await using claude = open(one);
    await typed(claude, one, RUNNER, { passed: true });
    await typed(claude, one, firstOf(one), { passed: true, prints: ok(["start"]), leavesAChange: true });
    expect(await regressionStatus(claude)).toEqual(done(
      passedHere(one), stands(one, "first"), message("test-run-shows-nothing", { of: "timed", why: "uncommitted-change" }), told(one, "first", firstOf(one)),
    ));
  }, LIMIT);
  test("is answered to anyone about a run they name, a closed one too, and is refused one that is none or cannot be read", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect((await answer(claude, "test_regression-status"))[1]).toBe(true);
    const [words, failed] = await answer(claude, "test_regression-status", { run: "payments" });
    expect([failed, words.startsWith("bionic: ")]).toEqual([false, true]);
    unlinkSync(join(where.project, "payments.plan.md"));
    expect(await answer(claude, "test_regression-status", { run: "payments" })).toEqual(not(ruled("run-can-be-read", { run: "payments", record: "read", plan: "absent" })));
    await claude[Symbol.asyncDispose]();
    const closed = twoRuns([[at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using late = inSession(closed.where, ALONE);
    expect(await answer(late, "test_regression-status", { run: "payments" })).toEqual(done(message("regression-of-closed-run", { run: "payments" })));
  }, LIMIT);
});

describe("test measure-again", () => {
  /** A project whose full test run passed, and whose timed tests ended so. */
  async function timed(claude: ClaudeCode, one: World, ends: Ends): Promise<void> {
    await typed(claude, one, RUNNER, { passed: true });
    await typed(claude, one, firstOf(one), ends);
  }

  test("reads which limits the timed tests missed, names the command that measures them, and reads that they are met", async () => {
    const one = project();
    const [head, file] = [headOf(one.project), outputOf(one, "first")];
    const again = told(one, "again", againOf(one, "start", "land"));
    {
      await using claude = open(one);
      await timed(claude, one, { passed: false, prints: slow("start", "land") });
      expect(await regressionStatus(claude)).toEqual(done(passedHere(one), stands(one, "not-read")));
      expect(await measureAgain(claude)).toEqual(done(message("timed-tests-read", { commit: head, result: "limits-missed", limits: ["start", "land"], file }), again));
      expect(evidenceIn(one)).toEqual([recorded(one, "limits-missed", ["start", "land"])]);
      expect(await measureAgain(claude)).toEqual(done(again));
    }
    expect(await restarted(one, measureAgain)).toEqual(done(again));
    await using claude = open(one);
    await typed(claude, one, againOf(one, "start", "land"), { passed: true, prints: pairs(9, 9, "start", "land") });
    expect(await measureAgain(claude)).toEqual(done(message("timed-tests-read", { commit: head, result: "cleared", limits: [], file: outputOf(one, "again") })));
    expect(evidenceIn(one)).toEqual([recorded(one, "limits-missed", ["start", "land"]), recorded(one, "cleared", [], "again")]);
    expect(await measureAgain(claude)).toEqual(not(ruled("missed-limits-are-there-to-measure", { commit: "", is: "passed", ...NOT_WAITING })));
    expect(evidenceIn(one)).toHaveLength(2);
  }, LIMIT);
  test("a limit that is missed again stands, with what it took, and nothing measures it once more", async () => {
    const one = project();
    await using claude = open(one);
    await timed(claude, one, { passed: false, prints: slow("start", "land") });
    await measureAgain(claude);
    await typed(claude, one, againOf(one, "start", "land"), { passed: true, prints: pairs(9, 11, "start") + pairs(9, 9, "land") });
    const facts = { limit: "start", runFailed: false, isRead: true, least: 11, bound: 10, isUnder: false, isPast: true, releaseLeast: 9, releaseMissed: false, isSlower: true };
    const failed = { commit: headOf(one.project), is: "failed", ...NOT_WAITING, why: "measured-again" } as const;
    expect(await measureAgain(claude)).toEqual(done(
      message("timed-tests-read", { commit: headOf(one.project), result: "not-cleared", limits: ["start"], file: outputOf(one, "again") }), ruled("missed-time-limit-is-cleared", facts), message("timed-tests-stand", failed),
    ));
    expect(evidenceIn(one).at(-1)).toEqual(recorded(one, "not-cleared", ["start"], "again"));
    expect(await measureAgain(claude)).toEqual(not(ruled("missed-limits-are-there-to-measure", failed)));
  }, LIMIT);
  test("a run that passed is recorded too, and one that passes after the limits were read clears none of them", async () => {
    const one = project();
    {
      await using claude = open(one);
      // The time of a file and of a report is read to the second, so the file is a second older than the report of its run.
      await timed(claude, one, { passed: true, prints: ok(["start"]), meanwhile: () => Bun.sleepSync(1100) });
      expect(await measureAgain(claude)).toEqual(done(message("timed-tests-read", { commit: headOf(one.project), result: "passed", limits: [], file: outputOf(one, "first") })));
      expect(evidenceIn(one)).toEqual([recorded(one, "passed", [])]);
    }
    const missed = project();
    await using claude = open(missed);
    await timed(claude, missed, { passed: false, prints: slow("start") });
    await measureAgain(claude);
    await typed(claude, missed, firstOf(missed), { passed: true, prints: ok(["start"]) });
    expect(await measureAgain(claude)).toEqual(done(told(missed, "again", againOf(missed, "start"))));
    expect(evidenceIn(missed)).toEqual([recorded(missed, "limits-missed", ["start"])]);
  }, LIMIT);
  test("a run typed until it passes shows no pass, where an earlier one failed there and was not read", async () => {
    const one = project();
    await using claude = open(one);
    await timed(claude, one, { passed: false, prints: slow("start") });
    await typed(claude, one, firstOf(one), { passed: true, prints: ok(["start"]) });
    const [words, failed] = await measureAgain(claude);
    expect([failed, words.startsWith(message("timed-tests-read", { commit: headOf(one.project), result: "other-failure", limits: [], file: outputOf(one, "first") }))]).toEqual([false, true]);
    expect(evidenceIn(one)).toEqual([recorded(one, "other-failure", [])]);
  }, LIMIT);

  const noResult = (one: World, { command, which = "first", why, said = "" }: { readonly command: string; readonly which?: "first" | "again"; readonly why: "nothing-run" | "not-counted" | "judged-nothing"; readonly said?: string }): string =>
    ruled("timed-tests-have-a-result", { commit: headOf(one.project), command, file: outputOf(one, which), why, said: maskCommand({ raw: said }) });
  const without: Readonly<Record<string, readonly [Ends, Omit<Parameters<typeof noResult>[1], "command">]>> = {
    "the runner refused under an order of the user's": [{ passed: false, prints: ORDER }, { why: "nothing-run", said: ORDER }],
    "the runner refused on a settled commit": [{ passed: false, prints: SETTLED }, { why: "nothing-run", said: SETTLED }],
    "ended before it counted its files": [{ passed: false, prints: "timed: start 11 10\nspeed.test.sh: 8/9 passed, 1 failed\n" }, { why: "not-counted" }],
    "passed and judged nothing, on a busy machine": [{ passed: true, prints: BUSY }, { why: "judged-nothing" }],
  };
  for (const [what, [ends, says]] of Object.entries(without)) {
    test(`a run that ${what} is as one never made: its command is named again, and one that passes after it passed`, async () => {
      const one = project();
      const due = not(nothingThere(one, "first"), told(one, "first", firstOf(one)));
      {
        await using claude = open(one);
        await timed(claude, one, ends);
        expect(await measureAgain(claude)).toEqual(not(noResult(one, { ...says, command: firstOf(one) })));
        expect(evidenceIn(one)).toEqual([recorded(one, "no-result", [])]);
        expect(await regressionStatus(claude)).toEqual(done(passedHere(one), stands(one, "first"), told(one, "first", firstOf(one))));
        expect(await measureAgain(claude)).toEqual(due);
      }
      expect(await restarted(one, measureAgain)).toEqual(due);
      await using claude = open(one);
      // A reading is told from the report of a later run by the second.
      Bun.sleepSync(1100);
      await typed(claude, one, firstOf(one), { passed: true, prints: ok(["start"]) });
      expect(await measureAgain(claude)).toEqual(done(message("timed-tests-read", { commit: headOf(one.project), result: "passed", limits: [], file: outputOf(one, "first") })));
      expect(evidenceIn(one)).toEqual([recorded(one, "no-result", []), recorded(one, "passed", [])]);
    }, LIMIT);
  }
  test("a second measure the runner refused is not the one a missed limit has, which is named again", async () => {
    const one = project();
    await using claude = open(one);
    await timed(claude, one, { passed: false, prints: slow("start") });
    await measureAgain(claude);
    for (const prints of [ORDER, SETTLED]) {
      await typed(claude, one, againOf(one, "start"), { passed: false, prints });
      expect(await measureAgain(claude)).toEqual(not(noResult(one, { command: againOf(one, "start"), which: "again", why: "nothing-run", said: prints })));
      expect(await measureAgain(claude)).toEqual(done(told(one, "again", againOf(one, "start"))));
      Bun.sleepSync(1100);
    }
    await typed(claude, one, againOf(one, "start"), { passed: true, prints: pairs(9, 9, "start") });
    expect((await measureAgain(claude))[0]).toStartWith(message("timed-tests-read", { commit: headOf(one.project), result: "cleared", limits: [], file: outputOf(one, "again") }));
    expect(evidenceIn(one)).toEqual([recorded(one, "limits-missed", ["start"]), recorded(one, "no-result", [], "again"), recorded(one, "no-result", [], "again"), recorded(one, "cleared", [], "again")]);
  }, LIMIT);
  test("a run that was refused takes nothing from a failure before it", async () => {
    const one = project();
    await using claude = open(one);
    await timed(claude, one, { passed: false, prints: slow("start") });
    await typed(claude, one, firstOf(one), { passed: false, prints: ORDER });
    await measureAgain(claude);
    Bun.sleepSync(1100);
    await typed(claude, one, firstOf(one), { passed: true, prints: ok(["start"]) });
    await measureAgain(claude);
    expect(evidenceIn(one)).toEqual([recorded(one, "no-result", []), recorded(one, "other-failure", [])]);
  }, LIMIT);

  const unread: Readonly<Record<string, readonly ["absent" | "not-read" | "other-time", Omit<Ends, "meanwhile">, ((file: string) => void)?]>> = {
    "a file that was taken away": ["absent", { passed: false, prints: slow("start") }, (file) => unlinkSync(file)],
    "a file nobody can read": ["not-read", { passed: false, prints: slow("start") }, (file) => chmodSync(file, 0o000)],
    "a file from before the run": ["other-time", { passed: false, prints: slow("start") }, (file) => utimesSync(file, 1_700_000_000, 1_700_000_000)],
    "a file that was changed after the run": ["other-time", { passed: true, prints: ok(["start"]) }, (file) => utimesSync(file, 1_900_000_000, 1_900_000_000)],
  };
  for (const [what, [why, ends, meanwhile]] of Object.entries(unread)) {
    test(`which limits were missed is not known from ${what}: nothing is recorded, and the same command is named again`, async () => {
      const one = project();
      const file = outputOf(one, "first");
      const isSaid = not(ruled("timed-tests-have-a-result", { commit: headOf(one.project), command: firstOf(one), file, why, said: "" }));
      {
        await using claude = open(one);
        await timed(claude, one, { ...ends, ...(meanwhile === undefined ? {} : { meanwhile: () => meanwhile(file) }) });
        expect(await measureAgain(claude)).toEqual(isSaid);
      }
      expect(await restarted(one, measureAgain)).toEqual(isSaid);
      expect(evidenceIn(one)).toEqual([]);
    }, LIMIT);
  }

  test("each rule that finds nothing to measure says why, and nothing is recorded", async () => {
    const one = project();
    await using claude = open(one);
    expect(await measureAgain(claude)).toEqual(not(ruled("missed-limits-are-there-to-measure", { commit: "", is: "none", ...NOT_WAITING }), told(one, "full", RUNNER)));
    await typed(claude, one, RUNNER, { passed: true });
    expect(await measureAgain(claude)).toEqual(not(nothingThere(one, "first"), told(one, "first", firstOf(one))));
    inATurn(one);
    await typed(claude, one, firstOf(one), { passed: false, goesOn: true });
    expect(await measureAgain(claude)).toEqual(not(nothingThere(one, "under-way")));
    await claude[Symbol.asyncDispose]();

    const other = project({ isFirst: true });
    await using second = open(other);
    await timed(second, other, { passed: false, prints: slow("start").replace("1 failed", "2 failed") });
    expect((await measureAgain(second))[0]).toContain(message("timed-tests-read", { commit: headOf(other.project), result: "other-failure", limits: [], file: outputOf(other, "first") }));
    expect(await measureAgain(second)).toEqual(not(nothingThere(other, "failed", { why: "not-a-limit" })));
    expect(evidenceIn(other)).toHaveLength(1);
    expect(evidenceIn(one)).toEqual([]);
  }, LIMIT);
  test("missed limits wait while a task is open, and while an agent is at work", async () => {
    const one = project();
    await using claude = open(one);
    await timed(claude, one, { passed: false, prints: slow("start") });
    await measureAgain(claude);
    await claude[Symbol.asyncDispose]();
    const plan = readFileSync(planAt(one), "utf8");
    put(planAt(one), `${plan}| T9 | 4 | build | One more | - | 30 | - | c.ts | - |\n`);
    await using second = open(one);
    expect(await measureAgain(second)).toEqual(not(nothingThere(one, "again", { missed: ["start"], release: git(one.project, "rev-parse", "v1") })));
    await second[Symbol.asyncDispose]();

    const busy = project({ setting: { by: { type: "bionic:implementor", joined: {} } } });
    await using third = open(busy);
    await timed(third, busy, { passed: false, prints: slow("start") });
    await measureAgain(third);
    const [words, failed] = await measureAgain(third);
    expect([failed, words.includes("digger"), words.includes("--pairs")]).toEqual([true, true, false]);
  }, LIMIT);
  test("the way to the file through a link is not taken", async () => {
    const one = project();
    await using claude = open(one);
    const elsewhere = join(one.project, "elsewhere.log");
    writeFileSync(elsewhere, ok(["start"]));
    utimesSync(elsewhere, 1_700_000_000, 1_700_000_000);
    await timed(claude, one, { passed: false, prints: slow("start"), meanwhile: () => { unlinkSync(outputOf(one, "first")); symlinkSync(elsewhere, outputOf(one, "first")); } });
    expect((await measureAgain(claude))[1]).toBe(true);
    expect(evidenceIn(one)).toEqual([]);
  }, LIMIT);
  test("no agent starts while the timed tests are due, and one may once their result is read", async () => {
    const one = project();
    await using claude = open(one);
    const isHeld = async (): Promise<boolean> => {
      const { reasons } = await claude.happened("PreToolUse", "Agent", { cwd: one.project, tool_use_id: "toolu_start", tool_input: { description: "look", prompt: "Look at the pond.", subagent_type: "Explore", name: "looker", run_in_background: true } });
      return reasons.join("\n").includes(ruled("no-start-while-a-full-test-run-is-due", { run: "first", commit: headOf(one.project), landed: 0 }));
    };
    await typed(claude, one, RUNNER, { passed: true });
    expect(await isHeld()).toBe(true);
    await typed(claude, one, firstOf(one), { passed: true, prints: ok(["start"]) });
    await measureAgain(claude);
    expect(await isHeld()).toBe(false);
  }, LIMIT);
  test("neither names a command while the project's configuration cannot be read, which may name another", async () => {
    const one = project();
    await using claude = open(one);
    chmodSync(join(one.project, ".bionic/config.yaml"), 0);
    for (const ask of [regressionStatus, measureAgain]) {
      const [said, failed] = await ask(claude);
      expect([said, failed]).toEqual([`bionic: which command tests the run ${RUN} is not known, so none is named: the configuration of the project, .bionic/config.yaml, cannot be read. See to that, then ask again.`, true]);
    }
  }, LIMIT);
  test("where git cannot be asked neither says that no test run was made or that none can be, for that is not known", async () => {
    const one = project();
    await using claude = open(one);
    git(one.project, "config", "filter.one.clean", "cat");
    for (const ask of [regressionStatus, measureAgain]) {
      const [said, failed] = await ask(claude);
      expect([said.startsWith(`bionic: which command tests the run ${RUN} is not known, so none is named: the project's own settings of git name a program`), said.includes("filter.one.clean"), failed]).toEqual([true, true, true]);
    }
    git(one.project, "config", "--unset", "filter.one.clean");
    expect((await regressionStatus(claude))[0]).toContain(status(one, {}));
  }, LIMIT);
  test("another session and an agent may not", async () => {
    await expectOnlyTheOrchestrator(twoRuns(), "test_measure-again", {});
  });
});
