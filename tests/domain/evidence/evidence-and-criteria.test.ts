// Evidence and what it proves, and a criterion with its test and its state: for each rule what it refuses and what it lets pass, and
// the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import type { FactsShape, Override, RefusingRule } from "../../../payload/ts/core/rule.ts";
import { type Timestamp, timestampAt } from "../../../payload/ts/core/time.ts";
import { type CriterionHistory, criterionState, type SaidOfCriterion, testInForce } from "../../../payload/ts/domain/evidence/criterion.ts";
import { type Bound, figureIn, meets, targetIn } from "../../../payload/ts/domain/evidence/figures.ts";
import {
  type CutLine, type EarlierFailure, type EvidenceFile, type GivenEvidence, type LogOfARun, type Measurement, rules, type TestAtTheStart, type TestCorrection, type WalkPage,
} from "../../../payload/ts/domain/evidence/rules.ts";
import type { Criterion, CriterionState, Evidence, EvidenceName, Review, Walk } from "../../../payload/ts/domain/evidence/types.ts";
import { releaseCheckIsTakenFromTheWorkingBranch } from "../../../payload/ts/domain/landing/check.ts";
import { wordings } from "../../../payload/ts/messages/rules/evidence.ts";
import { ROOT } from "../../../tools/ts/sandbox.ts";
import { idOf } from "../../formats/samples.ts";
import { some } from "../../support/seeded.ts";

type Rules = typeof rules;
type Rule<Name extends Rules[number]["name"]> = Extract<Rules[number], { readonly name: Name }>;

const byName: ReadonlyMap<string, Rules[number]> = new Map(rules.map((rule) => [rule.name, rule]));
const isOf = <Name extends Rules[number]["name"]>(name: Name, rule: Rules[number] | undefined): rule is Rule<Name> => rule?.name === name;
function ruleOf<const Name extends Rules[number]["name"]>(name: Name): Rule<Name> {
  const rule = byName.get(name);
  if (!isOf(name, rule)) throw new Error(`there is no rule ${name}`);
  return rule;
}

/** The rules that were given a case to refuse and one to pass. */
const tried = new Set<string>();
/** One rule, whether the principal's yes opens it, what it refuses with the facts it gives, and what it lets pass. */
function cases<Input, Facts extends FactsShape>(
  { name, override, decide }: RefusingRule<string, Input, Facts>, words: (facts: Facts) => string, yes: Override,
  refused: readonly (readonly [string, Input, Facts])[],
  passed: readonly (readonly [string, Input])[],
): void {
  if (refused.length > 0 && passed.length > 0) tried.add(name);
  describe(name, () => {
    test(`an override is ${yes}`, () => {
      expect(override).toBe(yes);
    });
    test.each(refused)("refuses: %s", (_, input, facts) => {
      expect(decide(input)).toEqual(facts);
      const said = words(facts);
      expect(said).toMatch(/^\S.{60,}[.?]$/s);
      expect(said).not.toMatch(/undefined|null|NaN|\[object|“”| {2}/);
    });
    test.each(passed)("lets pass: %s", (_, input) => {
      expect(decide(input)).toBeNull();
    });
  });
}

const A = idOf("commit", "a".repeat(40));
const B = idOf("commit", "b".repeat(40));

// ---- evidence

const file: EvidenceFile = { path: "T1.log", is: "file", inARecordFolder: true, recordFolders: "/shop/docs/record" };
cases(ruleOf("evidence-file-is-there"), wordings["evidence-file-is-there"], "never", [["no file", { ...file, is: "absent", inARecordFolder: false }, { file: "T1.log" }]], [["a file", file]]);
cases(ruleOf("evidence-file-is-no-link"), wordings["evidence-file-is-no-link"], "allowed", [["a link", { ...file, is: "link" }, { file: "T1.log" }]], [["a file", file]]);
cases(ruleOf("evidence-file-stands-in-a-record-folder"), wordings["evidence-file-stands-in-a-record-folder"], "never", [
  ["a file elsewhere", { ...file, inARecordFolder: false }, { file: "T1.log", recordFolders: file.recordFolders }],
  ["a file elsewhere, whatever its path says", { ...file, path: "/shop/docs/record/wave-1/T1.log", inARecordFolder: false }, { file: "/shop/docs/record/wave-1/T1.log", recordFolders: file.recordFolders }],
  ["a link that leads elsewhere", { ...file, is: "link", inARecordFolder: false }, { file: "T1.log", recordFolders: file.recordFolders }],
], [
  ["a file in one", file],
  ["a file in one that was reached under another name", { ...file, path: "/SHOP/docs/record/wave-1/T1.log" }],
  ["no file, which another rule refuses", { ...file, is: "absent", inARecordFolder: false }],
]);

cases(ruleOf("release-check-evidence-comes-from-its-run"), wordings["release-check-evidence-comes-from-its-run"], "allowed",
  [["the release check", { name: "release-check", file: "check.log" }, { file: "check.log" }]],
  [["a task", { name: "task", file: "T1.log" }]]);

cases(ruleOf("working-branch-has-a-commit"), wordings["working-branch-has-a-commit"], "never", [
  ["a plan that names no branch", { branch: null, commit: null }, { branch: "" }],
  ["a branch with no commit", { branch: "wave/01", commit: null }, { branch: "wave/01" }],
], [["a branch with one", { branch: "wave/01", commit: A }]]);

const given: GivenEvidence = { of: "task", file: "T1.log", commit: A, head: A, between: "no-code", uncommitted: false, passed: true };
const elsewhere = { file: "T1.log", commit: B, head: A };
cases(ruleOf("evidence-is-of-the-working-branch"), wordings["evidence-is-of-the-working-branch"], "never", [
  ["a walk on another branch", { ...given, of: "walk", commit: B, between: "another-branch" }, elsewhere],
  ["a measurement on another branch", { ...given, of: "criterion", commit: B, between: "another-branch" }, elsewhere],
], [
  ["a walk at an earlier commit of the branch", { ...given, of: "walk", commit: B, between: "code" }],
  ["a task's, which the principal may let through", { ...given, commit: B, between: "another-branch" }],
]);
cases(ruleOf("evidence-of-a-task-is-a-file-it-names"), wordings["evidence-of-a-task-is-a-file-it-names"], "never",
  [["a file no task names", { file: "T1.log", tasks: [] }, { file: "T1.log" }]], [["one a task names", { file: "T1.log", tasks: [idOf("task", "T1")] }]]);
cases(ruleOf("evidence-is-of-the-commit-it-is-given-for"), wordings["evidence-is-of-the-commit-it-is-given-for"], "allowed", [
  ["a task's run at another commit", { ...given, commit: B, between: "code" }, elsewhere],
  ["a task's run at another commit with the same code", { ...given, commit: B }, elsewhere],
  ["a task's run at a commit of another branch", { ...given, commit: B, between: "another-branch" }, elsewhere],
  ["a task's run that names no commit", { ...given, commit: null }, { file: "T1.log", commit: "", head: A }],
  ["a measurement from before the code changed", { ...given, of: "criterion", commit: B, between: "code" }, elsewhere],
], [
  ["a task's run at the head", given],
  ["a measurement at the head", { ...given, of: "criterion" }],
  ["a measurement since which no code changed", { ...given, of: "criterion", commit: B }],
  ["a walk, which is recorded at its own commit", { ...given, of: "walk", commit: B, between: "code" }],
]);
cases(ruleOf("evidence-is-of-committed-work"), wordings["evidence-is-of-committed-work"], "allowed", [["changes not committed", { ...given, uncommitted: true }, { file: "T1.log" }]], [["a clean worktree", given]]);
cases(ruleOf("evidence-says-that-it-passed"), wordings["evidence-says-that-it-passed"], "allowed", [
  ["a task's run that failed", { ...given, passed: false }, { file: "T1.log", ended: "failed" }],
  ["a task's run that does not say", { ...given, passed: null }, { file: "T1.log", ended: "not-told" }],
], [["a task's run that passed", given], ["a walk, whose page says it of each criterion", { ...given, of: "walk", passed: null }]]);

const logged: LogOfARun = { file: "all.log", commit: A, ran: A, passed: false };
cases(ruleOf("log-is-of-the-full-test-run"), wordings["log-is-of-the-full-test-run"], "allowed", [
  ["the log of a run at another commit", { ...logged, commit: B }, { file: "all.log", commit: B, ran: A }],
  ["such a log for a run that passed", { ...logged, commit: B, passed: true }, { file: "all.log", commit: B, ran: A }],
  ["a log of a failed run that names no commit", { ...logged, commit: null }, { file: "all.log", commit: "", ran: A }],
], [["the log of that run", logged], ["a log that names no commit, of a run that passed", { ...logged, commit: null, passed: true }]]);

// ---- earlier failures

const older: EarlierFailure = { test: "tests/pay.test.ts", fullTestRun: { commit: A, failed: ["tests/pay.test.ts"] }, base: { written: "v1", commit: B } };
cases(ruleOf("earlier-failure-follows-a-full-test-run"), wordings["earlier-failure-follows-a-full-test-run"], "never", [["no full test run", { ...older, fullTestRun: null }, { test: older.test }]], [["a full test run", older]]);
cases(ruleOf("earlier-failure-failed-in-the-full-test-run"), wordings["earlier-failure-failed-in-the-full-test-run"], "allowed", [
  ["a test that passed in it", { ...older, test: "tests/tax.test.ts" }, { test: "tests/tax.test.ts", commit: A, failed: ["tests/pay.test.ts"] }],
  ["a run in which none failed", { ...older, fullTestRun: { commit: A, failed: [] } }, { test: older.test, commit: A, failed: [] }],
], [["a test that failed in it", older], ["no full test run, which another rule refuses", { ...older, fullTestRun: null }]]);
cases(ruleOf("commit-the-run-began-from-is-known"), wordings["commit-the-run-began-from-is-known"], "never", [
  ["a plan that names none", { ...older, base: { written: null, commit: null } }, { test: older.test, written: "" }],
  ["one that is no commit here", { ...older, base: { written: "v0", commit: null } }, { test: older.test, written: "v0" }],
], [["a commit", older]]);
const atStart: TestAtTheStart = { test: older.test, base: B, found: "failed" };
cases(ruleOf("earlier-failure-was-there-at-the-start"), wordings["earlier-failure-was-there-at-the-start"], "never",
  [["a test the run wrote", { ...atStart, found: "no-such-test" }, { test: older.test, base: B }]], [["one that was there", atStart], ["one that passed there", { ...atStart, found: "passed" }]]);
cases(ruleOf("earlier-failure-failed-at-the-start"), wordings["earlier-failure-failed-at-the-start"], "allowed", [
  ["a test that passed there", { ...atStart, found: "passed" }, { test: older.test, base: B, found: "passed" }],
  ["a test that was not run there", { ...atStart, found: "not-run" }, { test: older.test, base: B, found: "not-run" }],
], [["one that failed there", atStart]]);

// ---- criteria

const PAYS = { file: "tests/pay.test.ts", title: "PAYS" };
const REFUNDS = { file: "tests/pay.test.ts", title: "REFUNDS" };
const criterion: Criterion = { id: "AC-1.1", tier: "hermetic", shows: "pay a bill → the bill is paid", test: PAYS };

function moment(second: number): Timestamp {
  const at = timestampAt(1_798_800_000 + second);
  if (!at.ok) throw new Error("no moment");
  return at.value;
}
const evidenceOf = (name: EvidenceName, value: string, commit: Evidence["commit"] = A): Evidence => ({ at: moment(1), step: 5, name, value, failed: [], commit, file: "/shop/docs/record/wave-1/x.md" });
const walkOf = (passed: boolean, criteria: readonly string[] = ["AC-1.1"], commit = A): Walk => ({ at: moment(2), criteria, environments: [], commit, passed, file: "/shop/docs/record/wave-1/walk.md" });
const review: Review = {
  at: moment(3), question: "evidence", result: "fail", commit: A, reviewer: null, file: "/shop/docs/record/wave-1/review.md", digest: digestOf("a review"), findings: [], causes: [],
};
const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const waiverOf = (of: string): Extract<CriterionState, { readonly is: "waived" }>["by"] => ({ at: moment(4), of, commit: A, reason: "not this year", direction: yes });

cases(ruleOf("criterion-is-of-the-requirements"), wordings["criterion-is-of-the-requirements"], "never", [
  ["one nobody wrote", { named: ["AC-9.9"], criteria: ["AC-1.1", "AC-1.2"] }, { unknown: ["AC-9.9"], criteria: ["AC-1.1", "AC-1.2"] }],
  ["one of several", { named: ["AC-1.1", "ac-1.2"], criteria: ["AC-1.1", "AC-1.2"] }, { unknown: ["ac-1.2"], criteria: ["AC-1.1", "AC-1.2"] }],
  ["any, where there are none", { named: ["AC-1.1"], criteria: [] }, { unknown: ["AC-1.1"], criteria: [] }],
], [["those it holds", { named: ["AC-1.2"], criteria: ["AC-1.1", "AC-1.2"] }]]);
cases(ruleOf("criterion-stands-refuted-until-answered"), wordings["criterion-stands-refuted-until-answered"], "allowed",
  [["a refuted one", { criterion: "AC-1.1", state: { is: "refuted", by: review } }, { criterion: "AC-1.1", review: review.file, commit: A }]],
  [["one not shown", { criterion: "AC-1.1", state: { is: "not-shown" } }], ["one that failed its walk", { criterion: "AC-1.1", state: { is: "failed", by: walkOf(false) } }]]);
cases(ruleOf("reason-is-given"), wordings["reason-is-given"], "never", [
  ["a waiver with none", { what: "waiver", criterion: "AC-1.1", reason: "" }, { what: "waiver", criterion: "AC-1.1" }],
  ["a correction with blanks", { what: "correction", criterion: "AC-1.1", reason: " \t\n" }, { what: "correction", criterion: "AC-1.1" }],
], [["a reason", { what: "waiver", criterion: "AC-1.1", reason: "not this year" }]]);

const timed: Criterion = { id: "AC-2.1", tier: "measured", shows: "time a start, no more than twice → the start takes at most 1,500 ms", test: null };
const measured = (change: Partial<Record<Measurement["lines"][number]["name"], string>> = {}, more: Measurement["lines"] = []): Measurement => {
  const says = { criterion: "AC-2.1", head: A, target: "at most 1500 ms", measured: "1,200 ms", result: "reached", ...change };
  return { file: "start.md", criterion: timed, lines: [
    { name: "criterion", says: says.criterion }, { name: "head", says: says.head }, { name: "target", says: says.target },
    { name: "measured", says: says.measured }, { name: "result", says: says.result }, ...more,
  ] };
};
const wrong = { criterion: "AC-2.1", file: "start.md", against: "" };
cases(ruleOf("measurement-shows-its-criterion"), wordings["measurement-shows-its-criterion"], "never", [
  ["a line twice", measured({}, [{ name: "measured", says: "900 ms" }]), { ...wrong, fault: "line-twice", says: "measured" }],
  ["a line missing", measured({ head: "" }), { ...wrong, fault: "line-missing", says: "head" }],
  ["a line of a blank that does not break", measured({ head: "\u00a0" }), { ...wrong, fault: "line-missing", says: "head" }],
  ["another criterion's", measured({ criterion: "AC-2.2" }), { ...wrong, fault: "other-criterion", says: "AC-2.2" }],
  ["a target in other words", measured({ target: "fast enough" }), { ...wrong, fault: "target-unclear", says: "fast enough" }],
  ["a target with more beside it", measured({ target: "at most 1500 ms, mostly" }), { ...wrong, fault: "target-unclear", says: "at most 1500 ms, mostly" }],
  ["a criterion with no target", { ...measured(), criterion: { ...timed, shows: "time a start → it is fast" } }, { ...wrong, fault: "no-approved-target", says: "→ it is fast" }],
  ["a criterion with two", { ...measured(), criterion: { ...timed, shows: "→ at most 2 s and at least 1 s" } }, { ...wrong, fault: "no-approved-target", says: "→ at most 2 s and at least 1 s" }],
  ["an easier target than the approved", measured({ target: "at most 9000 ms" }), { ...wrong, fault: "other-target", says: "at most 9000 ms", against: "at most 1500 ms" }],
  ["another bound", measured({ target: "under 1500 ms" }), { ...wrong, fault: "other-target", says: "under 1500 ms", against: "at most 1500 ms" }],
  ["a target less its unit of time", measured({ target: "at most 1500", measured: "1200" }), { ...wrong, fault: "other-target", says: "at most 1500", against: "at most 1500 ms" }],
  ["a figure in another unit", measured({ measured: "1.2 s" }), { ...wrong, fault: "measured-unclear", says: "1.2 s", against: "at most 1500 ms" }],
  ["no figure", measured({ measured: "about the same" }), { ...wrong, fault: "measured-unclear", says: "about the same", against: "at most 1500 ms" }],
  ["a figure that misses, said to reach it", measured({ measured: "1501 ms" }), { ...wrong, fault: "other-result", says: "reached", against: "1501 ms, at most 1500 ms" }],
  ["a figure that reaches it, said to miss", measured({ result: "missed" }), { ...wrong, fault: "other-result", says: "missed", against: "1,200 ms, at most 1500 ms" }],
  ["a figure that misses, and says so", measured({ measured: "1501 ms", result: "missed" }), { ...wrong, fault: "target-missed", says: "1501 ms", against: "at most 1500 ms" }],
], [
  ["a figure that meets it", measured()],
  ["the target in another spelling", measured({ target: "no more than 1,500 ms", result: "pass" })],
  ["a count less the word for what is counted", { ...measured({ target: "at most 3", measured: "3" }), criterion: { ...timed, shows: "→ at most 3 files" } }],
]);

const correction: TestCorrection = { criterion, to: REFUNDS, corrected: false, head: A, there: true };
cases(ruleOf("corrected-criterion-names-a-test"), wordings["corrected-criterion-names-a-test"], "never", [
  ["one a person looks at", { ...correction, criterion: { ...criterion, tier: "human" } }, { criterion: "AC-1.1", tier: "human" }],
  ["one that is measured", { ...correction, criterion: timed }, { criterion: "AC-2.1", tier: "measured" }],
  ["one with no test", { ...correction, criterion: { ...criterion, test: null } }, { criterion: "AC-1.1", tier: "hermetic" }],
], [["one with a test", correction]]);
cases(ruleOf("correction-names-a-test"), wordings["correction-names-a-test"], "never", [
  ["no file", { ...correction, to: { file: " ", title: "REFUNDS" } }, { criterion: "AC-1.1", missing: "file" }],
  ["no title", { ...correction, to: { file: PAYS.file, title: "" } }, { criterion: "AC-1.1", missing: "title" }],
], [["both", correction]]);
cases(ruleOf("correction-names-another-test"), wordings["correction-names-another-test"], "allowed",
  [["the test it has", { ...correction, to: PAYS }, { criterion: "AC-1.1", ...PAYS }]],
  [["another title", correction], ["another file", { ...correction, to: { ...PAYS, file: "tests/tax.test.ts" } }], ["the design's own again, after a correction", { ...correction, to: PAYS, corrected: true }]]);
cases(ruleOf("corrected-test-is-at-the-working-head"), wordings["corrected-test-is-at-the-working-head"], "allowed", [
  ["a test that is not there", { ...correction, there: false }, { criterion: "AC-1.1", ...REFUNDS, head: A }],
  ["a branch with no commit", { ...correction, head: null }, { criterion: "AC-1.1", ...REFUNDS, head: "" }],
], [["a test that is there", correction]]);

describe("figures", () => {
  test("a figure is one number and its unit", () => {
    expect(figureIn("1,234,567 bytes")).toEqual({ figure: 1_234_567, unit: "bytes" });
    expect(["-3", "**4.5** %", "7ms"].map(figureIn)).toEqual([{ figure: -3, unit: "" }, { figure: 4.5, unit: "%" }, { figure: 7, unit: "ms" }]);
    expect(["", "about 3 ms", "3 ms or so", "3.", "1.2.3", "ms"].map(figureIn)).toEqual([null, null, null, null, null, null]);
  });
  test("each spelling of a bound is read as what it means", () => {
    const spelled: readonly (readonly [Bound, string])[] = [
      ["at most", "no more than 5 s"], ["at most", "not longer than 5 s"], ["at most", "at or below 5 s"], ["at most", "up to 5 s"], ["at most", "<= 5 s"], ["at most", "≤ 5 s"],
      ["at most", "5 s or less"], ["at most", "5 s or under"], ["at least", "no fewer than 5 s"], ["at least", "at or over 5 s"], ["at least", ">= 5 s"], ["at least", "5 s or more"],
      ["under", "less than 5 s"], ["under", "below 5 s"], ["over", "more than 5 s"], ["over", "above 5 s"], ["over", "it takes Over `5` s"],
    ];
    expect(spelled.map(([, words]) => targetIn(words))).toEqual(spelled.map(([bound]) => ({ bound, figure: 5, unit: "s" })));
  });
  test("what is not plainly one target is none", () => {
    expect(["it is fast", "version 5", "moreover 5 s", "at most 1.2.3"].map(targetIn)).toEqual(["none", "none", "none", "none"]);
    expect(["never at most 5 s", "at most 5 s, at least 2 s", "not one over 5 s"].map(targetIn)).toEqual(["unclear", "unclear", "unclear"]);
    expect(targetIn("no retry; at most 5 s")).toEqual({ bound: "at most", figure: 5, unit: "s" });
  });
  test("each bound holds on its own side of the figure", () => {
    const sides = (bound: Bound): readonly boolean[] => [4, 5, 6].map((figure) => meets({ bound, figure: 5, unit: "" }, figure));
    expect([sides("at most"), sides("at least"), sides("under"), sides("over")]).toEqual([[true, true, false], [false, true, true], [true, false, false], [false, false, true]]);
  });
});

describe("test-in-force-of-a-criterion", () => {
  const named = { criterion, approved: true, correction: null, confirmed: false };
  const corrected = { ...named, correction: { from: PAYS, to: REFUNDS } };
  test.each([
    ["with no correction the design's", named, { from: "design", test: PAYS }],
    ["a correction that waits: neither", corrected, { from: "nowhere", waits: REFUNDS }],
    ["a confirmed one: the corrected", { ...corrected, confirmed: true }, { from: "correction", test: REFUNDS }],
    ["the design approved with the corrected", { ...corrected, criterion: { ...criterion, test: REFUNDS } }, { from: "design", test: REFUNDS }],
    ["the design approved with a third test", { ...corrected, confirmed: true, criterion: { ...criterion, test: { ...PAYS, title: "TAXES" } } }, { from: "design", test: { ...PAYS, title: "TAXES" } }],
    ["a design changed and not approved changes nothing", { ...corrected, approved: false, criterion: { ...criterion, test: REFUNDS } }, { from: "nowhere", waits: REFUNDS }],
    ["a correction taken back: the design's", { ...corrected, correction: { from: PAYS, to: PAYS } }, { from: "design", test: PAYS }],
  ] as const)("%s", (_, input, expected) => {
    expect(testInForce(input)).toEqual(expected);
    expect(ruleOf("test-in-force-of-a-criterion").decide(input)).toEqual(expected);
  });
});

describe("state-of-a-criterion", () => {
  const COMMAND = "bun run check";
  const proof: SaidOfCriterion = { kind: "evidence", by: evidenceOf("criterion", "AC-1.1") };
  const walked: SaidOfCriterion = { kind: "walk", by: walkOf(true) };
  const failedWalk: SaidOfCriterion = { kind: "walk", by: walkOf(false) };
  const runOf = (passed: boolean, command = COMMAND, commit: Evidence["commit"] = A): SaidOfCriterion => ({ kind: "test-run", by: evidenceOf("full-test-run", "passed", commit), command, passed });
  const ran = runOf(true);
  const waived: SaidOfCriterion = { kind: "waiver", by: waiverOf("AC-1.1") };
  const refuted: SaidOfCriterion = { kind: "refutation", by: review };
  const stateAfter = (said: readonly SaidOfCriterion[], change: Partial<CriterionHistory> = {}): CriterionState =>
    criterionState({ criterion: "AC-1.1", tested: new Set([A]), command: COMMAND, said, ...change });

  test.each([
    ["nothing said", [], "not-shown"],
    ["evidence of it", [proof], "shown"],
    ["evidence of another criterion", [{ kind: "evidence", by: evidenceOf("criterion", "AC-1.2") }], "not-shown"],
    ["evidence of a task that has its name", [{ kind: "evidence", by: evidenceOf("task", "AC-1.1") }], "not-shown"],
    ["a walk that showed it", [walked], "shown"],
    ["a walk of other criteria", [{ kind: "walk", by: walkOf(true, ["AC-1.2"]) }], "not-shown"],
    ["a walk that failed", [failedWalk], "failed"],
    ["a walk that failed after evidence", [proof, failedWalk], "failed"],
    ["evidence after a walk that failed", [failedWalk, proof], "shown"],
    ["a test run", [ran], "shown"],
    ["a test run at another commit", [runOf(true, COMMAND, B)], "not-shown"],
    ["a test run at no commit", [runOf(true, COMMAND, null)], "not-shown"],
    ["a test run by a command that only holds the one named", [runOf(true, `${COMMAND} --only pay`)], "not-shown"],
    ["a test run by a command that is only a part of it", [runOf(true, "bun run")], "not-shown"],
    ["a test run that failed", [runOf(false)], "not-shown"],
    ["a test run that failed after one that passed", [ran, runOf(false)], "not-shown"],
    ["a failed test run at another commit after one that passed", [ran, runOf(false, COMMAND, B)], "shown"],
    ["a test run that failed after evidence of it", [proof, runOf(false)], "shown"],
    ["a test run that passed after a walk that failed", [failedWalk, ran], "shown"],
    ["a waiver", [waived], "waived"],
    ["a waiver of another criterion", [{ kind: "waiver", by: waiverOf("AC-1.2") }], "not-shown"],
    ["a walk that failed after a waiver", [waived, failedWalk], "waived"],
    ["a test run that passed after a waiver", [waived, ran], "waived"],
    ["evidence after a waiver", [waived, proof], "shown"],
    ["a refutation", [proof, refuted], "refuted"],
    ["every kind of evidence after a refutation", [refuted, proof, walked, ran], "refuted"],
    ["a walk that failed after a refutation", [refuted, failedWalk], "refuted"],
    ["a waiver after a refutation", [refuted, waived], "waived"],
    ["a refutation after a waiver", [waived, refuted], "waived"],
    ["evidence after a refutation that a waiver ended", [refuted, waived, proof], "shown"],
    ["a walk that passed after it", [refuted, waived, walked], "shown"],
    ["evidence after a refutation that came after a waiver", [waived, refuted, proof], "shown"],
    ["a walk that passed after it", [waived, refuted, walked], "shown"],
    ["a refutation after evidence that came after a waiver", [refuted, waived, proof, refuted], "refuted"],
  ] as const satisfies readonly (readonly [string, readonly SaidOfCriterion[], CriterionState["is"]])[])("%s", (_, said, expected) => {
    expect(stateAfter(said).is).toBe(expected);
    expect(ruleOf("state-of-a-criterion").decide({ criterion: "AC-1.1", tested: new Set([A]), command: COMMAND, said }).is).toBe(expected);
  });

  test("what was recorded for it goes on showing it when the code changes, and a test run does not", () => {
    const later = { tested: new Set([B]) };
    expect([proof, walked, ran].map((one) => stateAfter([one], later).is)).toEqual(["shown", "shown", "not-shown"]);
  });
  test("where no command runs its test no test run shows it", () => {
    expect([COMMAND, null].map((command) => stateAfter([ran], { command }).is)).toEqual(["shown", "not-shown"]);
  });
  test("the state names what it rests on", () => {
    expect([[proof], [proof, ran], [ran, walked], [failedWalk], [waived], [refuted]].map((said) => stateAfter(said))).toEqual([
      { is: "shown", by: proof.by }, { is: "shown", by: proof.by }, { is: "shown", by: walked.by }, { is: "failed", by: failedWalk.by }, { is: "waived", by: waived.by }, { is: "refuted", by: review },
    ]);
  });
  test("whatever is said, only a waiver ends a refutation, and only evidence of the criterion or a waiver ends its being not shown", () => {
    const all = [proof, walked, failedWalk, ran, runOf(false), runOf(true, "make"), runOf(true, COMMAND, B), waived, refuted];
    const ends = some(39, 2_000, (pick, below) => {
      const before = Array.from({ length: below(8) }, () => pick(all));
      const last = pick(all);
      return { last, from: stateAfter(before).is, to: stateAfter([...before, last]).is };
    });
    const moves = (from: CriterionState["is"]): ReadonlySet<SaidOfCriterion> => new Set(ends.filter((one) => one.from === from && one.to !== from).map(({ last }) => last));
    expect(moves("refuted")).toEqual(new Set([waived]));
    expect(moves("not-shown")).toEqual(new Set([proof, walked, failedWalk, ran, waived, refuted]));
  });
});

// ---- walks

const page = { tables: 1, rows: [{ criterion: "AC-1.1", result: "CONFIRMED" }, { criterion: "AC-1.2", result: "refuted, see 3" }], wholes: ["confirmed — one is open"] };
const walk = (change: Partial<NonNullable<WalkPage["page"]>>): WalkPage => ({ file: "walk.md", page: { ...page, ...change } });
cases(ruleOf("walk-record-has-its-form"), wordings["walk-record-has-its-form"], "never", [
  ["a file that cannot be read", { file: "walk.md", page: null }, { file: "walk.md", fault: "not-read", of: "" }],
  ["no table", walk({ tables: 0, rows: [] }), { file: "walk.md", fault: "no-table", of: "" }],
  ["a criterion with no result", walk({ rows: [{ criterion: "AC-1.1", result: "" }] }), { file: "walk.md", fault: "empty-cell", of: "AC-1.1" }],
  ["a result with no criterion", walk({ rows: [{ criterion: "", result: "confirmed" }] }), { file: "walk.md", fault: "empty-cell", of: "" }],
  ["a result with a blank for its criterion", walk({ rows: [{ criterion: "\u3000", result: "confirmed" }] }), { file: "walk.md", fault: "empty-cell", of: "\u3000" }],
  ["a criterion twice", walk({ rows: [...page.rows, { criterion: "AC-1.1", result: "refuted" }] }), { file: "walk.md", fault: "criterion-twice", of: "AC-1.1" }],
  ["a result in other words", walk({ rows: [{ criterion: "AC-1.1", result: "looks fine" }] }), { file: "walk.md", fault: "no-result", of: "AC-1.1: looks fine" }],
  ["a table with no row", walk({ rows: [] }), { file: "walk.md", fault: "no-row", of: "" }],
  ["no result of the whole", walk({ wholes: [] }), { file: "walk.md", fault: "no-whole-result", of: "" }],
  ["a whole with a blank result", walk({ wholes: [" "] }), { file: "walk.md", fault: "no-whole-result", of: "" }],
  ["two results of one walk", walk({ wholes: ["confirmed", "confirmed"] }), { file: "walk.md", fault: "more-results-than-tables", of: "2" }],
  ["a result of the whole in other words", walk({ wholes: ["done"] }), { file: "walk.md", fault: "no-result", of: "done" }],
], [["a whole page", walk({})], ["a walk done again, with a result for each", walk({ tables: 2, wholes: ["refuted", "confirmed"] })]]);
test.each(["", " ", "\n", "\u00a0", "\u3000"])("a row whose criterion is %j is said to have none", (criterion) => {
  const facts = ruleOf("walk-record-has-its-form").decide(walk({ rows: [{ criterion, result: "confirmed" }] }));
  expect(facts === null ? "" : wordings["walk-record-has-its-form"](facts)).toContain("has a row with no criterion");
});
cases(ruleOf("walk-keeps-what-it-showed"), wordings["walk-keeps-what-it-showed"], "never",
  [["a page that leaves one out", { file: "walk.md", named: ["AC-1.2"], shown: ["AC-1.1", "AC-1.2"], criteria: ["AC-1.1", "AC-1.2"] }, { file: "walk.md", missing: ["AC-1.1"] }]],
  [
    ["a page that grew", { file: "walk.md", named: ["AC-1.1", "AC-1.2"], shown: ["AC-1.1"], criteria: ["AC-1.1", "AC-1.2"] }],
    ["a criterion the requirements no longer hold", { file: "walk.md", named: [], shown: ["AC-1.1"], criteria: ["AC-1.2"] }],
  ]);

// ---- cut tests

const cut: CutLine = { file: "cuts.md", line: 4, is: "cut", test: PAYS, planted: "the sum is left out", caughtBy: REFUNDS, goneWith: null, failed: { log: "cuts/pays.log", shows: "the-failure" } };
const rewrite: CutLine = { ...cut, is: "rewrite", caughtBy: null };
const gone: CutLine = { ...cut, planted: null, caughtBy: null, failed: null, goneWith: "lib/pay.ts:paid" };
const faultAt = <const Fault extends string>(fault: Fault): { readonly file: string; readonly line: number; readonly fault: Fault } => ({ file: "cuts.md", line: 4, fault });
cases(ruleOf("cut-test-names-what-takes-its-place"), wordings["cut-test-names-what-takes-its-place"], "never", [
  ["a line that is neither", { ...cut, is: "other" }, faultAt("neither-cut-nor-rewrite")],
  ["no planted fault and no code it went with", { ...cut, planted: null }, faultAt("no-fault")],
  ["no test", { ...cut, test: null }, faultAt("no-test")],
  ["a file that is no test file", { ...rewrite, test: { ...PAYS, file: "tests/pay.ts" } }, faultAt("no-test")],
  ["a cut that names no test for the fault", { ...cut, caughtBy: null }, faultAt("no-catching-test")],
  ["no log", { ...rewrite, failed: null }, faultAt("no-log")],
  ["a planted fault with no words", { ...rewrite, planted: " " }, faultAt("nothing-planted")],
  ["a log that is no path", { ...cut, failed: { log: "see the log", shows: "the-failure" } }, faultAt("log-is-no-path")],
  ["gone with no test", { ...gone, test: null }, faultAt("no-test")],
  ["gone with what is no code", { ...gone, goneWith: "the old reader" }, faultAt("code-is-no-path")],
], [["a cut", cut], ["a rewrite", rewrite], ["a test that went with its code", gone], ["a test that went with a whole file", { ...gone, goneWith: "lib/pay.ts" }]]);
cases(ruleOf("test-that-takes-its-place-was-seen-to-fail"), wordings["test-that-takes-its-place-was-seen-to-fail"], "never", [
  ["a cut whose log is not there", { ...cut, failed: { log: "cuts/pays.log", shows: "no-such-file" } }, { file: "cuts.md", line: 4, log: "cuts/pays.log", title: "REFUNDS", shows: "no-such-file" }],
  ["a rewrite whose log shows no failure", { ...rewrite, failed: { log: "cuts/pays.log", shows: "no-failure" } }, { file: "cuts.md", line: 4, log: "cuts/pays.log", title: "PAYS", shows: "no-failure" }],
], [["a failure seen", cut], ["a test that went with its code", gone]]);

// ---- the whole

describe("the rules of this part", () => {
  test("each that refuses has a case it refuses and a case it lets pass", () => {
    const first = rules.slice(0, rules.findIndex(({ name }) => name === "test-that-takes-its-place-was-seen-to-fail") + 1);
    expect(first.length).toBeGreaterThan(20);
    expect(first.filter(({ says, name }) => says === "refuse" && !tried.has(name)).map(({ name }) => name)).toEqual([]);
  });
});

describe("the places of the shell", () => {
  const places = readFileSync(join(ROOT, "rules/shell-places/evidence.tsv"), "utf8").split("\n").filter((line) => line !== "").map((line) => {
    const [path, number, fn, , , carriedBy] = line.split("\t");
    if (path === undefined || number === undefined || fn === undefined || carriedBy === undefined) throw new Error(`no place: ${line}`);
    return { at: `${path.split("/").slice(-2).join("/")}:${number}`, fn, line: Number(number), carriedBy };
  });
  const carriers = new Set(places.map(({ carriedBy }) => carriedBy).filter((one) => one !== ""));

  test("what carries a place is a rule of this module or the one of landings that says where the release check is taken from, or gives its reason", () => {
    const names: readonly string[] = [...rules, releaseCheckIsTakenFromTheWorkingBranch].map(({ name }) => name);
    expect(carriers.size).toBeGreaterThan(20);
    expect([...carriers].filter((one) => !names.includes(one) && !/^(?:no-rule \S|difference \d+$)/.test(one))).toEqual([]);
  });
  test("each rule of this part carries a place", () => {
    expect([...tried, "test-in-force-of-a-criterion", "state-of-a-criterion"].filter((name) => !carriers.has(name))).toEqual([]);
  });
  test("no place of this part is left open", () => {
    const own = /^(?:poker_verb_test_place|place_no|waive_criterion|waive_write|criterion_add|criterion_no|refuted_refuse|walk_\w+|proof_verdicts|pf_append|facts_cover|proof_cuts\w*|_proof_read_\w+|_reader_cells_fold)$/;
    const ours = places.filter(({ fn }) => own.test(fn));
    expect(ours.length).toBeGreaterThan(50);
    expect(ours.filter(({ carriedBy }) => carriedBy === "").map(({ at }) => at)).toEqual([]);
  });
});
