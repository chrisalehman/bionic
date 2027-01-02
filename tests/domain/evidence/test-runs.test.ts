// What a test run showed and when a passing one counts: for each rule what it speaks on and what it lets pass, the answers of the one
// function that works the evidence out, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import { type Timestamp, timestampAt } from "../../../payload/ts/core/time.ts";
import { sessionState } from "../../../payload/ts/domain/agents/session-state.ts";
import type { FactsIn } from "../../../payload/ts/domain/declared.ts";
import { rules } from "../../../payload/ts/domain/evidence/rules.ts";
import {
  type CommitsSince, type EndOfShellCall, failedBefore, failedFirstIn, failedTestsAt, FAILING_COMMAND, fullTestRunsOf, headState, type HeadState, latestFullTestRun, type MadeTestRun, type NamedTestRun, newestRunAt, newestShowsNothing, resultOf, type SaidOfHead,
  shownFailure, showsAFailure, testRunAt, testRunEvidence, testRunsOf,
} from "../../../payload/ts/domain/evidence/test-runs.ts";
import type { FullTestRun, ShownFailure, TestRun, TestRunEvidence } from "../../../payload/ts/domain/evidence/types.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import type { TestRunEntry } from "../../../payload/ts/formats/records/test-runs.ts";
import { wordings } from "../../../payload/ts/messages/rules/evidence.ts";
import { ROOT } from "../../../tools/ts/sandbox.ts";
import { idOf } from "../../formats/samples.ts";
import { valueOf } from "../../support/value-of.ts";

const A = idOf("commit", "a".repeat(40));
const B = idOf("commit", "b".repeat(40));
const C = idOf("commit", "c".repeat(40));
const OWN = idOf("session", "session-own");
const OTHER = idOf("session", "session-other");
const TREE = idOf("worktree", "tree-1");
const APPROVED = idOf("digest", "1".repeat(64));
const COMMAND = maskCommand({ raw: "bun run check" });

/** The second of the day an entry was added in. */
const at = (second: number): Timestamp => valueOf(timestampAt(1_767_225_600 + second));
const head = (second: number, session = OWN) => ({ at: at(second), core: { pid: 1, startedAt: at(0) }, session, override: null });

// ---- what the records hold

type State = { readonly commit: typeof A; readonly clean: boolean } | null;
const CLEAN: State = { commit: A, clean: true };
type Intended = Extract<TestRunEntry["entry"], { readonly kind: "test-run-intended" }>;
type Reported = Extract<TestRunEntry["entry"], { readonly kind: "test-run-reported" }>;

const intend = (call: string, second: number, state: State = CLEAN, other: Partial<Intended> = {}): TestRunEntry =>
  ({ ...head(second), call: idOf("tool-call", call), entry: { kind: "test-run-intended", command: COMMAND, typed: null, configuration: APPROVED, state, ...other } });
const report = (call: string, second: number, as: "passed" | "failed", state: State = CLEAN, ran = COMMAND): TestRunEntry => {
  const said: Reported["report"] = as === "passed" ? { as } : { as, exitLine: "Exit code 1" };
  return { ...head(second), call: idOf("tool-call", call), entry: { kind: "test-run-reported", report: said, ran, state } };
};
/** The one run that these entries hold. */
function runOf(...record: readonly TestRunEntry[]): TestRun {
  const [run, ...others] = testRunsOf(TREE, record);
  if (run === undefined || others.length > 0) throw new Error("this case holds other than one run");
  return run;
}
const PASSED = runOf(intend("run", 10), report("run", 20, "passed"));
const FAILED = runOf(intend("run", 10), report("run", 20, "failed"));

/** What a session's record adds up to, by the program's own reading of it. */
type Said = SessionEntry["entry"];
const factOf = (said: readonly Said[], session = OWN): ShownFailure =>
  shownFailure(sessionState(session, { records: new Map([[session, said.map((entry, index) => ({ ...head(index, session), call: null, entry }))]]), joins: new Map(), used: new Map() }));
const shellCall = idOf("tool-call", "shell");
const falseCall = idOf("tool-call", "deliberate");
const FAILURE: Said = { kind: "failure-shown", shellCall, exitLine: "Exit code 2" };
const INTENDED: Said = { kind: "failing-command-intended", shellCall: falseCall };
const FALSE_FAILED: Said = { kind: "failing-command-reported", shellCall: falseCall, as: "failed" };
const FALSE_PASSED: Said = { kind: "failing-command-reported", shellCall: falseCall, as: "passed" };
const NONE = factOf([]);
const SHOWN = factOf([FAILURE]);

const nothing = (why: Extract<TestRunEvidence, { readonly shows: "nothing" }>["why"]): TestRunEvidence => ({ shows: "nothing", why });
const PASSES: TestRunEvidence = { shows: "passed", commit: A, at: at(20) };
const FAILS: TestRunEvidence = { shows: "failed", commit: A, at: at(20) };

// ---- how a shell call ended

const ENDS: readonly (readonly [string, EndOfShellCall, "passed" | "failed" | "no-result", boolean])[] = [
  ["a completed call in the foreground", { failed: false, report: "completed" }, "passed", false],
  ["a call that went on in the background, or was marked interrupted", { failed: false, report: "not-completed" }, "no-result", false],
  ["a report of a shape nobody knows", { failed: false, report: "unknown" }, "no-result", false],
  ["a command that failed with 1", { failed: true, interrupted: false, exitCode: 1 }, "failed", true],
  ["a command that failed with 127", { failed: true, interrupted: false, exitCode: 127 }, "failed", true],
  ["a command that failed with 128, which a time limit may give", { failed: true, interrupted: false, exitCode: 128 }, "failed", false],
  ["a command that a signal ended", { failed: true, interrupted: false, exitCode: 129 }, "no-result", false],
  ["a command that was killed", { failed: true, interrupted: false, exitCode: 137 }, "no-result", false],
  ["a failed call that was interrupted", { failed: true, interrupted: true, exitCode: 1 }, "no-result", false],
  ["a failed call with no exit code", { failed: true, interrupted: false, exitCode: null }, "no-result", false],
  ["a failed call that says 0", { failed: true, interrupted: false, exitCode: 0 }, "no-result", false],
];
describe("result-of-a-test-run", () => {
  test.each(ENDS)("%s", (_, end, result) => {
    expect(resultOf(end)).toBe(result);
  });
});
describe("call-that-shows-a-failure", () => {
  test.each(ENDS)("%s", (_, end, __, shows) => {
    expect(showsAFailure(end)).toBe(shows);
  });
});

// ---- the runs of a worktree

describe("the runs of a worktree", () => {
  test("a report is joined to its intent by the call's id alone, whatever text ran", () => {
    const rewritten = report("run", 20, "passed", CLEAN, maskCommand({ raw: "timeout 600 bun run check" }));
    expect(runOf(intend("run", 10), rewritten)).toMatchObject({ worktree: TREE, session: OWN, call: "run", intended: { at: at(10), command: COMMAND }, reported: { at: at(20), ran: "timeout 600 bun run check" } });
    const two = testRunsOf(TREE, [intend("one", 1), intend("two", 2), report("two", 3, "failed"), report("one", 4, "passed")]);
    expect(two.map(({ call, reported }) => `${call} ${reported?.report.as}`)).toEqual(["two failed", "one passed"]);
  });
  test("a run with no report stands with none, and a report with no intent before it is of no test run", () => {
    expect(runOf(intend("run", 10)).reported).toBeNull();
    expect(testRunsOf(TREE, [report("run", 5, "passed"), intend("run", 10)]).map(({ reported }) => reported)).toEqual([null]);
    expect(testRunsOf(TREE, [intend("run", 10), report("another", 20, "passed")]).map(({ call, reported }) => ({ name: String(call), reported }))).toEqual([{ name: "run", reported: null }]);
  });
  test("an entry sent again changes nothing", () => {
    expect(runOf(intend("run", 10), intend("run", 11, { commit: B, clean: true }), report("run", 20, "failed"), report("run", 21, "passed"))).toEqual(FAILED);
  });
});

// ---- whether the shell of a session reports a failure

describe("the shown failure of a session", () => {
  test.each<readonly [string, readonly Said[], ShownFailure]>([
    ["nothing was reported", [], { session: OWN, shown: false, why: "none-seen" }],
    ["any command failed", [FAILURE], { session: OWN, shown: true, by: "failed-call", call: shellCall }],
    ["the command that must fail failed", [INTENDED, FALSE_FAILED], { session: OWN, shown: true, by: "failing-command", call: falseCall }],
    ["it passed", [INTENDED, FALSE_PASSED], { session: OWN, shown: false, why: "failing-command-passed" }],
    ["it passed, and another command failed before it and after it", [FAILURE, FALSE_PASSED, FAILURE], { session: OWN, shown: false, why: "failing-command-passed" }],
    ["it passed and then failed", [FALSE_PASSED, FALSE_FAILED], { session: OWN, shown: true, by: "failing-command", call: falseCall }],
    ["it failed and then passed", [FALSE_FAILED, FAILURE, FALSE_PASSED], { session: OWN, shown: false, why: "failing-command-passed" }],
    ["it was typed and never reported", [INTENDED], { session: OWN, shown: false, why: "none-seen" }],
    ["it was typed and never reported, and another command failed", [FAILURE, INTENDED], { session: OWN, shown: true, by: "failed-call", call: shellCall }],
    ["it failed, was typed again and not reported", [FALSE_FAILED, INTENDED], { session: OWN, shown: true, by: "failing-command", call: falseCall }],
  ])("%s", (_, said, fact) => {
    expect(factOf(said)).toEqual(fact);
  });
  test("the command that must fail is one short command", () => {
    expect(FAILING_COMMAND).toBe("false");
  });
});

// ---- the evidence of one run

describe("evidence-of-a-test-run", () => {
  test.each<readonly [string, TestRun, ShownFailure, TestRunEvidence]>([
    ["a clean worktree at both readings and one commit", PASSED, SHOWN, PASSES],
    ["a change before the call", runOf(intend("run", 10, { commit: A, clean: false }), report("run", 20, "passed")), SHOWN, nothing("uncommitted-change")],
    ["a change after the call, which an untracked file is too", runOf(intend("run", 10), report("run", 20, "passed", { commit: A, clean: false })), SHOWN, nothing("uncommitted-change")],
    ["a commit that moved", runOf(intend("run", 10), report("run", 20, "passed", { commit: B, clean: true })), SHOWN, nothing("other-commit")],
    ["a failing run over a change", runOf(intend("run", 10, { commit: A, clean: false }), report("run", 20, "failed")), SHOWN, nothing("uncommitted-change")],
    ["a worktree that was not read before", runOf(intend("run", 10, null), report("run", 20, "passed")), SHOWN, nothing("state-not-read")],
    ["a worktree that was not read after", runOf(intend("run", 10), report("run", 20, "failed", null)), SHOWN, nothing("state-not-read")],
    ["a run that was not reported", runOf(intend("run", 10)), SHOWN, nothing("not-reported")],

    ["a pass with no shown failure", PASSED, NONE, nothing("no-shown-failure")],
    ["a pass, and a failure reported in the session", PASSED, SHOWN, PASSES],
    ["a failing run with no shown failure", FAILED, NONE, FAILS],
    ["a failing run, and the command that must fail passed", FAILED, factOf([FALSE_PASSED]), FAILS],
    ["a pass, and a failure shown in another session", PASSED, factOf([FAILURE], OTHER), nothing("no-shown-failure")],
    ["a pass, and another session's shell that loses a failure", PASSED, factOf([FALSE_PASSED], OTHER), nothing("no-shown-failure")],
    ["a pass, and the command that must fail passed", PASSED, factOf([FAILURE, FALSE_PASSED, FAILURE]), nothing("failing-command-passed")],
    ["a pass, and the command that must fail failed at last", PASSED, factOf([FALSE_PASSED, FALSE_FAILED]), PASSES],
  ])("%s", (_, run, shown, evidence) => {
    expect(testRunEvidence(run, shown)).toEqual(evidence);
  });
  test("a failure shown before the run and one shown after it make the same run count", () => {
    const failureAt = (second: number): ShownFailure => shownFailure({ session: OWN, failureShown: { at: at(second), shellCall, exitLine: "Exit code 1" }, failingCommandReported: null });
    expect([failureAt(1), failureAt(99)].map((shown) => testRunEvidence(PASSED, shown))).toEqual([PASSES, PASSES]);
  });
  test("it takes the two facts alone", () => {
    expectTypeOf<Parameters<typeof testRunEvidence>>().toEqualTypeOf<[TestRun, ShownFailure]>();
    expect(testRunEvidence.length).toBe(2);
  });
  test("no text of a command changes the answer", () => {
    const other = maskCommand({ raw: "true" });
    const run = runOf(intend("run", 10, CLEAN, { command: other }), report("run", 20, "passed", CLEAN, other));
    expect([SHOWN, NONE].map((shown) => testRunEvidence(run, shown))).toEqual([PASSES, nothing("no-shown-failure")]);
  });
});

// ---- the runs of one command

const NAMED: NamedTestRun = { command: COMMAND, configuration: APPROVED };
const made = (record: readonly TestRunEntry[], shown = SHOWN): readonly MadeTestRun[] => testRunsOf(TREE, record).map((run) => ({ run, shown }));
const passedAt = (commit: typeof A, call: string, second: number, other: Partial<Intended> = {}): readonly TestRunEntry[] =>
  [intend(call, second, { commit, clean: true }, other), report(call, second + 1, "passed", { commit, clean: true })];
const failedAt = (commit: typeof A, call: string, second: number): readonly TestRunEntry[] =>
  [intend(call, second, { commit, clean: true }), report(call, second + 1, "failed", { commit, clean: true })];

describe("test-run-of-a-commit", () => {
  const passes = (commit: typeof A, second: number): TestRunEvidence => ({ shows: "passed", commit, at: at(second) });
  test.each<readonly [string, readonly MadeTestRun[], TestRunEvidence | null]>([
    ["no run", [], null],
    ["a run at that commit", made(passedAt(A, "one", 1)), passes(A, 2)],
    ["a run at another commit", made(passedAt(B, "one", 1)), null],
    ["a run of a command that holds the one named", made(passedAt(A, "one", 1, { command: maskCommand({ raw: "bun run check --only a" }) })), null],
    ["a run of a command that the one named holds", made(passedAt(A, "one", 1, { command: maskCommand({ raw: "bun run" }) })), null],
    ["a run under a configuration that is approved no more", made(passedAt(A, "one", 1, { configuration: idOf("digest", "2".repeat(64)) })), nothing("other-configuration")],
    ["a pass, then a failure", made([...passedAt(A, "one", 1), ...failedAt(A, "two", 5)]), { shows: "failed", commit: A, at: at(6) }],
    ["a failure, then a pass", made([...failedAt(A, "one", 1), ...passedAt(A, "two", 5)]), passes(A, 6)],
    ["a pass, then a run that showed nothing", made([...passedAt(A, "one", 1), intend("two", 5)]), passes(A, 2)],
    ["a pass, then one at another commit", made([...passedAt(A, "one", 1), ...failedAt(B, "two", 5)]), passes(A, 2)],
    ["two that showed nothing", made([intend("one", 1, { commit: A, clean: false }), report("one", 2, "passed"), intend("two", 5)]), nothing("not-reported")],
    ["a pass in a session with no shown failure", made(passedAt(A, "one", 1), NONE), nothing("no-shown-failure")],
  ])("%s", (_, runs, evidence) => {
    expect(testRunAt(NAMED, A, runs)).toEqual(evidence);
  });
  test("a full test run is each of them that showed something, at its own commit", () => {
    const runs = made([...passedAt(A, "one", 1), ...failedAt(B, "two", 5), intend("three", 8), ...passedAt(C, "four", 9, { command: maskCommand({ raw: "true" }) })]);
    expect(fullTestRunsOf(NAMED, runs)).toEqual([{ commit: A, at: at(2), passed: true }, { commit: B, at: at(6), passed: false }]);
  });
  test("why the newest run counts for nothing, whichever command it was of", () => {
    const [passed, other, old] = [passedAt(A, "one", 1), { command: maskCommand({ raw: "true" }) }, { configuration: idOf("digest", "2".repeat(64)) }];
    expect([[], passed, [...passed, intend("two", 5, CLEAN, other)], [...passed, ...passedAt(B, "two", 5, old)], [intend("zero", 0), ...passed]].map((record) => newestShowsNothing(NAMED, made(record))))
      .toEqual([null, null, "not-reported", "other-configuration", null]);
  });
});

// ---- a head

const green: FullTestRun = { commit: A, at: at(1), passed: true };
const red: FullTestRun = { ...green, passed: false };
const ran = (run: FullTestRun, since: CommitsSince, failedBefore = false): SaidOfHead => ({ kind: "full-test-run", run, failedBefore, since });
const over = (since: CommitsSince): SaidOfHead => ({ kind: "released-over", commit: A, since });
const change = (commit: typeof A, changes: "prose" | "release-documents" | "code") => ({ commit, changes });

const HEADS: readonly (readonly [string, readonly SaidOfHead[], HeadState])[] = [
  ["a run that passed at the head", [ran(green, [])], { is: "passed", run: green }],
  ["a run that passed before prose and the documents of a release", [ran(green, [change(B, "prose"), change(C, "release-documents")])], { is: "passed", run: green }],
  ["a run in which nothing failed that had not failed before bionic's run began", [ran(red, [], true)], { is: "passed", run: red }],
  ["a failure the principal releases over", [ran(red, []), over([])], { is: "released-over", commit: A }],
  ["a failure the principal releases over, and prose since", [ran(red, [change(B, "prose")]), over([change(B, "prose")])], { is: "released-over", commit: A }],

  ["a run that failed at the head", [ran(red, [])], { is: "failed", run: red }],
  ["a run that failed before code was changed", [ran(red, [change(B, "code")])], { is: "failed", run: red }],
  ["a run that failed after one that passed", [ran(green, []), ran(red, [])], { is: "failed", run: red }],
  ["code changed after a pass", [ran(green, [change(B, "prose"), change(C, "code"), change(B, "code")])], { is: "changed-since", run: green, changed: C }],
  ["code changed after a run with failures from before", [ran(red, [change(B, "code")], true)], { is: "changed-since", run: red, changed: B }],
  ["commits since that git could not list", [ran(green, "not-read")], { is: "not-known", run: green }],
  ["a run on another branch", [ran(green, "elsewhere")], { is: "run-elsewhere", run: green }],
  ["no run", [], { is: "never-run" }],
  ["code changed since the principal released over the failure", [ran(red, [change(B, "code")]), over([change(B, "code")])], { is: "failed", run: red }],
  ["the documents of a release changed since they did", [ran(red, []), over([change(B, "release-documents")])], { is: "failed", run: red }],
  ["a run that failed after they did", [ran(red, []), over([]), ran(red, [])], { is: "failed", run: red }],
  ["their word on a commit of another branch", [ran(red, []), over("elsewhere")], { is: "failed", run: red }],
];
describe("the newest run at a commit", () => {
  const BOTH = [COMMAND, maskCommand({ raw: "bun test a.test.ts" })];
  const at = { commands: BOTH, configuration: APPROVED, commit: A };
  const of = (call: string, second: number, as: "passed" | "failed", state: State = CLEAN, other: Partial<Intended> = {}): MadeTestRun =>
    ({ run: runOf(intend(call, second, state, other), report(call, second + 1, as, state)), shown: SHOWN });
  const [FIRST, SECOND] = [of("one", 10, "failed"), of("two", 20, "passed", CLEAN, { command: maskCommand({ raw: "bun test a.test.ts" }) })];
  test("is the last that showed something, whichever of the commands it was of", () => {
    expect(newestRunAt(at, [FIRST, SECOND])).toEqual(SECOND);
    expect(newestRunAt({ ...at, commands: BOTH.slice(0, 1) }, [FIRST, SECOND])).toEqual(FIRST);
    expect(newestRunAt({ ...at, commands: [] }, [FIRST, SECOND])).toBeNull();
    expect(newestRunAt(at, [FIRST, SECOND, { ...SECOND, shown: NONE }])).toEqual(SECOND);
  });
  test("is the last of all where none showed anything", () => {
    const unshown: MadeTestRun = { ...SECOND, shown: NONE };
    expect(newestRunAt(at, [unshown, { run: runOf(intend("three", 30)), shown: SHOWN }])?.run.call).toBe(idOf("tool-call", "three"));
  });
  test("is none of another commit's nor of another configuration, and one of a commit that could not be read where there is no better", () => {
    const unread = of("four", 40, "passed", null);
    expect(newestRunAt(at, [of("five", 50, "passed", { commit: B, clean: true }), of("six", 60, "passed", CLEAN, { configuration: idOf("digest", "2".repeat(64)) })])).toBeNull();
    expect(newestRunAt(at, [unread])).toEqual(unread);
    expect(newestRunAt(at, [FIRST, unread])).toEqual(FIRST);
  });
});

describe("state-of-a-head", () => {
  test.each(HEADS)("%s", (_, said, state) => {
    expect(headState(said)).toEqual(state);
  });
  test("the newest run of the branch decides, and one on another branch is passed over", () => {
    expect(headState([ran(red, [change(B, "code")]), ran({ ...green, commit: B }, []), ran({ ...red, commit: C }, "elsewhere")])).toEqual({ is: "passed", run: { ...green, commit: B } });
  });
});

describe("the tests that failed at a commit", () => {
  const recorded = (second: number, commit: typeof A, name: string, value: string, failed: readonly string[] = []) => ({ at: at(second), step: 4, name, value, failed, commit, file: null });
  const ofRun = recorded(10, A, "full-test-run", "2 failed", ["a.test.ts", "b.test.ts"]);
  const earlier = (test: string, commit = A) => recorded(20, commit, "earlier-failure", test);
  test("are those the record of its latest full test run names, and none of another commit's or of other evidence", () => {
    expect(failedTestsAt(A, { evidence: [ofRun] })).toEqual(["a.test.ts", "b.test.ts"]);
    expect(failedTestsAt(A, { evidence: [ofRun, recorded(30, A, "full-test-run", "1 failed", ["c.test.ts"]), recorded(40, A, "landing-check", "1 failed", ["d.test.ts"])] })).toEqual(["c.test.ts"]);
    expect(failedTestsAt(B, { evidence: [ofRun] })).toEqual([]);
  });
  test("failed before the run began where each was shown to have, at that commit", () => {
    expect(failedBefore(A, { evidence: [ofRun, earlier("a.test.ts"), earlier("b.test.ts")] })).toBe(true);
    expect(failedBefore(A, { evidence: [ofRun, earlier("a.test.ts")] })).toBe(false);
    expect(failedBefore(A, { evidence: [ofRun, earlier("a.test.ts"), earlier("b.test.ts", B)] })).toBe(false);
  });
  test("failed first in the run where they were not", () => {
    expect(failedFirstIn(A, { evidence: [ofRun, earlier("a.test.ts"), earlier("b.test.ts", B)] })).toEqual(["b.test.ts"]);
    expect(failedFirstIn(A, { evidence: [ofRun, earlier("a.test.ts"), earlier("b.test.ts")] })).toEqual([]);
  });
  test("are of the full test run that was recorded last, at whichever commit", () => {
    expect(latestFullTestRun({ evidence: [ofRun, recorded(30, B, "full-test-run", "1 failed", ["c.test.ts"]), earlier("a.test.ts")] })).toEqual({ commit: B, failed: ["c.test.ts"] });
    expect(latestFullTestRun({ evidence: [earlier("a.test.ts")] })).toBeNull();
  });
  test("were not where the run names none", () => {
    expect(failedBefore(A, { evidence: [recorded(10, A, "full-test-run", "it broke off"), earlier("a.test.ts")] })).toBe(false);
  });
});

// ---- what the rules say

type Facts = FactsIn<typeof rules>;
const ruleNamed = (name: string) => rules.find((rule) => rule.name === name);
const CHANGED = runOf(intend("run", 10, { commit: A, clean: false }), report("run", 20, "passed"));
const UNREPORTED = runOf(intend("run", 10));
const TOLD = ["test-run-ran-to-its-end", "test-run-is-of-committed-code", "passing-test-run-needs-a-shown-failure"] as const;

describe("what is said of one run", () => {
  /** Each run with the one rule that tells of it, its facts and a part of its words. */
  const SPOKEN: readonly (readonly [string, MadeTestRun, (typeof TOLD)[number], Facts[(typeof TOLD)[number]], string])[] = [
    ["a run that was not reported", { run: UNREPORTED, shown: SHOWN }, "test-run-ran-to-its-end", { commit: A }, "Type the same command again in the foreground"],
    ["a change before the call", { run: CHANGED, shown: SHOWN }, "test-run-is-of-committed-code", { commit: A, found: "uncommitted-change" }, "held a change that was not committed"],
    ["a change after the call", { run: runOf(intend("run", 10), report("run", 20, "passed", { commit: A, clean: false })), shown: NONE }, "test-run-is-of-committed-code", { commit: A, found: "uncommitted-change" }, "not even an untracked file"],
    ["a commit that moved", { run: runOf(intend("run", 10), report("run", 20, "failed", { commit: B, clean: true })), shown: SHOWN }, "test-run-is-of-committed-code", { commit: A, found: "other-commit" }, "moved to another commit"],
    ["a worktree that was not read", { run: runOf(intend("run", 10, null), report("run", 20, "passed")), shown: SHOWN }, "test-run-is-of-committed-code", { commit: "", found: "state-not-read" }, "git could not say"],
    ["a pass with no shown failure", { run: PASSED, shown: NONE }, "passing-test-run-needs-a-shown-failure", { commit: A, type: "false", shell: "not-shown" }, "type `false` through the shell tool in the foreground"],
    ["a pass, and the command that must fail passed", { run: PASSED, shown: factOf([FALSE_PASSED]) }, "passing-test-run-needs-a-shown-failure", { commit: A, type: "false", shell: "loses-a-failure" }, "once the hook that loses the failure is mended"],
  ];
  const ofOneRun = rules.filter((rule) => rule.name === "test-run-ran-to-its-end" || rule.name === "test-run-is-of-committed-code" || rule.name === "passing-test-run-needs-a-shown-failure");

  test.each(SPOKEN)("%s", (_, input, name, facts) => {
    const said = ofOneRun.flatMap((rule) => rule.consult(input) ?? []);
    expect(said.map(({ rule, says, facts: has }) => ({ rule, says, facts: has }))).toEqual([{ rule: name, says: "tell", facts }]);
  });
  test.each(SPOKEN)("the words on %s", (_, input, __, ___, part) => {
    const words = ofOneRun.flatMap((rule) => {
      const said = rule.consult(input);
      if (said === null) return [];
      switch (said.rule) {
        case "test-run-ran-to-its-end": return [wordings[said.rule](said.facts)];
        case "test-run-is-of-committed-code": return [wordings[said.rule](said.facts)];
        case "passing-test-run-needs-a-shown-failure": return [wordings[said.rule](said.facts)];
      }
    });
    expect(words).toHaveLength(1);
    expect(words[0]).toContain(part);
    expect(words[0]).toMatch(/^This test run .{60,}\.$/s);
    expect(words[0]).not.toMatch(/undefined|null|NaN|\[object| {2}/);
  });
  test.each<readonly [string, MadeTestRun]>([
    ["a pass that counts", { run: PASSED, shown: SHOWN }],
    ["a failing run with no shown failure", { run: FAILED, shown: NONE }],
  ])("nothing is said of %s", (_, input) => {
    expect(ofOneRun.map(({ name }) => name)).toEqual([...TOLD]);
    expect(ofOneRun.map((rule) => rule.consult(input))).toEqual([null, null, null]);
  });
  test("a run over what was not committed, and one that lacks the shown failure, are each answered in one sentence", () => {
    const uncommitted = (["state-not-read", "uncommitted-change", "other-commit"] as const).map((found) => wordings["test-run-is-of-committed-code"]({ commit: A, found }));
    const lacking = (["not-shown", "loses-a-failure"] as const).map((shell) => wordings["passing-test-run-needs-a-shown-failure"]({ commit: A, type: FAILING_COMMAND, shell }));
    for (const words of [...uncommitted, ...lacking]) expect(words.match(/[.?!](?:\s|$)/g)).toEqual(["."]);
  });
});

describe("head-passes-its-full-test-run", () => {
  const rule = rules.find((one) => one.name === "head-passes-its-full-test-run");
  const consult = (state: HeadState) => rule?.consult({ head: C, state });
  const none = { head: C, ran: "", changed: "" };
  const REFUSED: readonly (readonly [HeadState, Facts["head-passes-its-full-test-run"], string])[] = [
    [{ is: "never-run" }, { ...none, why: "never-run" }, "no full test run has shown anything"],
    [{ is: "run-elsewhere", run: green }, { ...none, why: "run-elsewhere", ran: A }, "no commit of this branch"],
    [{ is: "failed", run: red }, { ...none, why: "failed", ran: A }, "who may release over it"],
    [{ is: "changed-since", run: green, changed: B }, { head: C, why: "changed-since", ran: A, changed: B }, "bbbbbbbbbbbb changed code after it"],
    [{ is: "not-known", run: green }, { ...none, why: "not-known", ran: A }, "git could not list"],
  ];
  test.each(REFUSED)("refuses %j", (state, facts, part) => {
    const said = consult(state);
    expect(said).toEqual({ rule: "head-passes-its-full-test-run", says: "refuse", facts });
    const words = said === null || said === undefined ? "" : wordings["head-passes-its-full-test-run"](said.facts);
    expect(words).toContain(part);
    expect(words).toMatch(/^The version at cccccccccccc is not shown to pass its tests: .{40,}\.$/s);
    expect(words).not.toMatch(/undefined|null|NaN|\[object| {2}/);
  });
  test.each<readonly [HeadState]>([[{ is: "passed", run: green }], [{ is: "released-over", commit: A }]])("lets %j pass", (state) => {
    expect(consult(state)).toBeNull();
  });
  test("no override is beside the principal's word, which the state holds", () => {
    expect(rule?.override).toBe("never");
  });
});

// ---- the whole

const CHOOSING = ["result-of-a-test-run", "call-that-shows-a-failure", "evidence-of-a-test-run", "test-run-of-a-commit", "state-of-a-head"] as const;
describe("the rules that choose", () => {
  test("each gives the answer of its function", () => {
    const given = rules.flatMap((rule): readonly { readonly name: string; readonly answers: readonly unknown[]; readonly expected: readonly unknown[] }[] => {
      switch (rule.name) {
        case "result-of-a-test-run": return [{ name: rule.name, answers: ENDS.map(([, end]) => rule.decide(end)), expected: ENDS.map(([, , result]) => result) }];
        case "call-that-shows-a-failure": return [{ name: rule.name, answers: ENDS.map(([, end]) => rule.decide(end)), expected: ENDS.map(([, , , shows]) => shows) }];
        case "evidence-of-a-test-run": return [{ name: rule.name, answers: [SHOWN, NONE].map((shown) => rule.decide({ run: PASSED, shown })), expected: [PASSES, nothing("no-shown-failure")] }];
        case "test-run-of-a-commit": return [{ name: rule.name, answers: [A, B].map((commit) => rule.decide({ named: NAMED, commit, made: made(passedAt(A, "one", 19)) })), expected: [PASSES, null] }];
        case "state-of-a-head": return [{ name: rule.name, answers: HEADS.map(([, said]) => rule.decide(said)), expected: HEADS.map(([, , state]) => state) }];
        default: return [];
      }
    });
    expect(given.map(({ name }) => name)).toEqual([...CHOOSING]);
    for (const { answers, expected } of given) expect(answers).toEqual(expected);
  });
});

describe("the places of the shell", () => {
  /** What the shell decides on the log of a whole run, the head it proves and the version that rests on it. */
  const OWN_FUNCTIONS = new Set([
    "poker_verb_measure_again", "_proof_floor_log", "_proof_floor_match", "proof_floor_absent", "proof_head", "proof_head_state", "_proof_head_judged",
    "_proof_follow_words", "proof_owed_needs", "_proof_past_f", "_proof_past_f_awk", "_facts_unproved", "_facts_unread", "_facts_debt",
  ]);
  /** The lines of this part in functions that decide on reviews and causes too. */
  const OWN_LINES = new Set([
    "poker/proof.sh 1084", "poker/proof.sh 1300", "poker/proof.sh 1318", "hooks/session-poker.sh 584", "lib/proof.sh 1192", "lib/proof.sh 2640", "lib/proof.sh 2643", "lib/proof.sh 2644",
    "lib/proof.sh 2698", "lib/proof.sh 2701", "lib/proof.sh 2702", "lib/proof.sh 2996", "lib/proof.sh 3009",
  ]);
  const places = readFileSync(join(ROOT, "rules/shell-places/evidence.tsv"), "utf8").split("\n").filter((line) => line !== "").map((line) => {
    const [path = "", number = "", fn = "", , , carriedBy = ""] = line.split("\t");
    return { place: `${path.split("/").slice(-2).join("/")} ${number}`, fn, carriedBy };
  });
  const own = places.filter(({ place, fn }) => OWN_LINES.has(place) || OWN_FUNCTIONS.has(fn));

  test("no place of this part is left open", () => {
    expect([...OWN_LINES].filter((line) => !own.some(({ place }) => place === line))).toEqual([]);
    expect([...OWN_FUNCTIONS].filter((name) => !own.some(({ fn }) => fn === name))).toEqual([]);
    expect(own.filter(({ carriedBy }) => !/^(?:no-rule \S.*\.|difference \d+)$/.test(carriedBy) && ruleNamed(carriedBy) === undefined)).toEqual([]);
  });
  test("the rules that decide on the log of a run and on a head carry the places where the shell does", () => {
    const carriers = new Set(own.map(({ carriedBy }) => carriedBy));
    for (const name of ["test-run-ran-to-its-end", "test-run-is-of-committed-code", "test-run-of-a-commit", "head-passes-its-full-test-run"]) expect(carriers).toContain(name);
  });
});
