// Reviews, what they find and what is decided of it: for each rule what it speaks on and what it lets pass, what a review comes to as its
// causes are decided and fixed, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { ConsultedRule, FactsShape } from "../../../payload/ts/core/rule.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { criterionState, type SaidOfCriterion } from "../../../payload/ts/domain/evidence/criterion.ts";
import { type AskedReview, type ReviewAsRead, reviewPage, type WrittenCause, type WrittenCommit } from "../../../payload/ts/domain/evidence/review-page.ts";
import {
  type Branch, type BranchCommit, causeState, type Diagnosis, dealtQuestions, decisionOn, fullReadings, type JudgedCriterion, type LandedFix, nextForAReview, type NextForAReview, questionNow, questionState,
  type QuestionState, type Reading, type RecordedCause, resultNow, type ReviewLink, reviewLoop, type StandingCause, standingCauses, standingRefutations, type WaitingReview,
  withEarlierDecisions, wordOfTheEvidenceReview, wordOwed,
} from "../../../payload/ts/domain/evidence/reviews.ts";
import { type CauseDecision, type CauseLink, type RecordOfAReviewer, type ReviewedRange, type ReviewRecordedAgain, type ReviewersOfARecord, rules } from "../../../payload/ts/domain/evidence/rules.ts";
import { resultsOfAHead } from "../../../payload/ts/domain/evidence/version-results.ts";
import type { Evidence, Resolution } from "../../../payload/ts/domain/evidence/types.ts";
import { wordings } from "../../../payload/ts/messages/rules/evidence.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, ruleCases } from "../../support/rule-cases.ts";

type Rules = typeof rules;
type Rule<Name extends Rules[number]["name"]> = Extract<Rules[number], { readonly name: Name }>;
const byName: ReadonlyMap<string, Rules[number]> = new Map(rules.map((rule) => [rule.name, rule]));
const isOf = <Name extends Rules[number]["name"]>(name: Name, rule: Rules[number] | undefined): rule is Rule<Name> => rule?.name === name;
function ruleOf<const Name extends Rules[number]["name"]>(name: Name): Rule<Name> {
  const rule = byName.get(name);
  if (!isOf(name, rule)) throw new Error(`there is no rule ${name}`);
  return rule;
}

const { rule: casesOf, tried } = ruleCases();
/** One rule: what it speaks on, with the facts it gives and a part of what is said then, and what it lets pass. What is said is a whole sentence. */
function cases<Input, Facts extends FactsShape>(
  one: ConsultedRule<Input> & { readonly decide: (input: Input) => Facts | null }, words: (facts: Facts) => string,
  speaks: readonly (readonly [string, Input, Facts, string])[], passes: readonly (readonly [string, Input])[],
): void {
  casesOf(one, words, speaks.map(([what, input, facts, part]) => [what, input, facts, [part]] as const), passes);
  test(`${one.name} has a case to speak on and one to let pass, and says whole sentences`, () => {
    expect([speaks.length, passes.length]).not.toContain(0);
    for (const [, , facts] of speaks) {
      expect(words(facts)).toMatch(/^\S.{60,}[.?]$/s);
      expect(words(facts)).not.toMatch(/“”| {2}|[^\w>]\.\.|\.\.[^\w<]/);
    }
  });
}

// ---- what the cases are made of

const commitOf = (letter: string) => idOf("commit", letter.repeat(40));
/** The run began from A, and the head of its branch is F. */
const A = commitOf("a");
const B = commitOf("b");
const C = commitOf("c");
const D = commitOf("d");
const F = commitOf("f");
const ELSEWHERE = commitOf("9");
type Commit = typeof A;
const written = (commit: Commit): WrittenCommit => ({ written: commit.slice(0, 12), commit });
const UNKNOWN: WrittenCommit = { written: "feedbeef", commit: null };
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const T3 = idOf("task", "T3");
const D4 = idOf("decision", "D4");

const code = (commit: Commit, other: Partial<BranchCommit> = {}): BranchCommit => ({ commit, changes: "code", checked: false, is: null, ...other });
/** Every commit changes code. */
const BRANCH: Branch = [A, B, C, D, F].map((commit) => code(commit));
/** The branch as it was when this commit was its head. */
const upTo = (commit: Commit, branch = BRANCH): Branch => branch.slice(0, branch.findIndex((one) => one.commit === commit) + 1);

const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const decided = (resolution: Resolution["resolution"], by: "orchestrator" | "principal" = "orchestrator", task: Resolution["task"] = null): Resolution =>
  ({ at: at(5), review: idOf("digest", "1".repeat(64)), cause: 1, resolution, reason: "it is rare", task, direction: by === "principal" ? PROMPT : null });

const CAUSE: RecordedCause = {
  review: idOf("digest", "1".repeat(64)), cause: 1, severity: "S2", reach: "on", resolution: null, title: "the total is not rounded", sentence: "A bill may be a cent too high", byMistake: false,
  files: ["src/bill.ts"], refutes: [], restates: null, decidedOn: null, asked: null, fixes: [], waived: false,
};
const cause = (other: Partial<RecordedCause> = {}): RecordedCause => ({ ...CAUSE, ...other });
const made = (commit: Commit, task = T1): LandedFix => ({ task, commit, is: "made-for-it" });
const linked = (commit: Commit, task = T1): LandedFix => ({ task, commit, is: "linked" });

const READING: Reading = {
  at: at(10), question: "evidence", commit: B, reviewer: null, file: "/run/T9.md", digest: idOf("digest", "1".repeat(64)), result: "flag", findings: [], causes: [], from: written(A), scope: "piece", criterionResults: [],
};
const reading = (other: Partial<Reading> = {}): Reading => ({ ...READING, ...other });
const link = (one: Partial<Reading> = {}): ReviewLink => ({ is: "reading", reading: reading(one) });
const waiver = (commit: Commit, of = "evidence"): Extract<ReviewLink, { readonly is: "waiver" }> => ({ is: "waiver", by: { at: at(30), of, commit, reason: "not this year", direction: PROMPT } });
/** The reading of a link, where a case needs the very same value twice. */
const standing = (by: Reading, one: RecordedCause, state: StandingCause["state"], waived = false): StandingCause => ({ reading: by, cause: one, state, waived });

const NO_NAMES: readonly string[] = [];

// ---- the page of a review

const PAGE: ReviewAsRead = {
  file: "T9.md", ranges: [{ from: written(A), to: written(B) }],
  head: [{ name: "question", says: "evidence" }, { name: "result", says: "flag" }, { name: "scope", says: "piece" }],
  answers: [], criterionResults: [{ criterion: "AC-1.1", says: "CONFIRMED", test: null }], counts: ["1"],
  causes: [{ cause: "1", severity: "S2", reach: "on", title: "the total is not rounded" }],
  places: [{ cause: "1", place: "src/bill.ts:14", seen: "the sum is returned as it is" }],
  parts: [
    { cause: "1", name: "met-by", says: "whoever pays" }, { cause: "1", name: "by-mistake", says: "no" },
    { cause: "1", name: "sentence", says: "A bill may be a cent too high" }, { cause: "1", name: "shown", says: "bun test bill" },
  ],
  older: [],
};
const CLEAN: Partial<ReviewAsRead> = { counts: ["0"], causes: [], places: [], parts: [] };
type Head = ReviewAsRead["head"][number]["name"];
const says = (other: Partial<Record<Head, string>>): Pick<ReviewAsRead, "head"> => ({ head: PAGE.head.map(({ name, says: own }) => ({ name, says: other[name] ?? own })) });
const EVIDENCE: AskedReview = { question: "evidence", rates: true, checks: [], calls: [] };
const STRUCTURE: AskedReview = { question: "structure", rates: true, checks: ["naming", "layers"], calls: ["R3"] };
const page = (other: Partial<ReviewAsRead> = {}, asked = EVIDENCE) => ({ page: { ...PAGE, ...other }, asked });
const answer = (id: string, given: string, reason = "read it", of: "check" | "call" = "check") => ({ of, id, answer: given, reason });
/** A structure review with these answers, and the result and causes of the page unless the case says otherwise. */
const structure = (answers: ReviewAsRead["answers"], result = "flag", other: Partial<ReviewAsRead> = {}, asked = STRUCTURE) =>
  page({ answers, ...says({ question: "structure", result }), ...other }, asked);
const ANSWERED = [answer("naming", "FLAG"), answer("layers", "PASS"), answer("R3", "PASS", "it is so", "call")];

const fault = <const Why extends string>(why: Why, of = "", said = "", against = "") => ({ file: "T9.md", fault: why, of, says: said, against });
const RESULTS = "pass, flag";
cases(ruleOf("review-record-says-what-it-read"), wordings["review-record-says-what-it-read"], [
  ["no range", page({ ranges: [] }), fault("no-range"), "does not say which commits"],
  ["a last range that names no commits", page({ ranges: [{ from: written(A), to: written(B) }, null] }), fault("no-range"), "reviewed:"],
  ["a later reading that starts elsewhere", page({ ranges: [{ from: written(A), to: written(B) }, { from: written(C), to: written(D) }] }),
    fault("starts-elsewhere", "", "cccccccccccc", "bbbbbbbbbbbb"), "the one before it ended at bbbbbbbbbbbb"],
  ["an earlier pair of readings with a gap", page({ ranges: [{ from: written(A), to: written(B) }, { from: written(C), to: written(D) }, { from: written(D), to: written(F) }] }),
    fault("starts-elsewhere", "", "cccccccccccc", "bbbbbbbbbbbb"), "starts at cccccccccccc"],
  ["a line given twice", page({ head: [...PAGE.head, { name: "result", says: "pass" }] }), fault("line-twice", "result"), "“result” twice"],
  ["a check answered twice", structure([...ANSWERED, answer("naming", "PASS")]), fault("line-twice", "check naming"), "“check naming” twice"],
  ["no question", page(says({ question: " " })), fault("line-missing", "question", "", "evidence, adversarial, structure"), "does not say its question"],
  ["no line for the scope", page({ head: PAGE.head.slice(0, 2) }), fault("line-missing", "scope", "", "piece, whole"), "does not say its scope"],
  ["an unknown question", page(says({ question: "security" })), fault("unknown-word", "question", "security", "evidence, adversarial, structure"), "none of evidence"],
  ["a result in capitals", page(says({ result: "PASS" })), fault("unknown-word", "result", "PASS", RESULTS), "none of pass, flag"],
  ["an unknown scope", page(says({ scope: "all" })), fault("unknown-word", "scope", "all", "piece, whole"), "“scope: all”"],
  ["another question", page(says({ question: "adversarial" })), fault("other-question", "question", "adversarial", "evidence"), "given for evidence"],
], [
  ["a whole page", page()],
  ["a later reading that goes on where the last one ended", page({ ranges: [{ from: written(A), to: written(B) }, { from: written(B), to: written(C) }] })],
  ["a start that git knows no commit by, which another rule refuses", page({ ranges: [{ from: written(A), to: written(B) }, { from: UNKNOWN, to: written(C) }] })],
  ["a review that failed, which its causes decide", page(says({ result: "fail" }))],
]);

const OPEN = { file: "T9.md", checks: NO_NAMES, calls: NO_NAMES };
cases(ruleOf("structure-review-answers-every-check"), wordings["structure-review-answers-every-check"], [
  ["checks and a call with no answer", structure([]), { ...OPEN, checks: ["naming", "layers"], calls: ["R3"] }, "its checks naming, layers and the calls R3"],
  ["an answer with no reason", structure([answer("naming", "PASS", " "), ...ANSWERED.slice(1)]), { ...OPEN, checks: ["naming"] }, "its checks naming"],
  ["an unknown answer", structure([answer("naming", "OK"), ...ANSWERED.slice(1)]), { ...OPEN, checks: ["naming"] }, "PASS, FLAG, FAIL or n/a"],
  ["a call that is flagged, which a call cannot be", structure([...ANSWERED.slice(0, 2), answer("R3", "FLAG", "so", "call")]), { ...OPEN, calls: ["R3"] }, "the calls R3"],
  ["a call answered as a check", structure([...ANSWERED.slice(0, 2), answer("R3", "PASS")]), { ...OPEN, calls: ["R3"] }, "the calls R3"],
], [
  ["a review with every answer", structure(ANSWERED)],
  ["a check that does not apply", structure([answer("naming", "n/a"), ...ANSWERED.slice(1)])],
  ["another question, which answers no check", page({}, { ...STRUCTURE, question: "evidence" })],
]);

const parts = (name: string, said: string | null, more: ReviewAsRead["parts"] = []): Partial<ReviewAsRead> =>
  ({ parts: [...PAGE.parts.flatMap((part) => (part.name === name ? (said === null ? [] : [{ ...part, says: said }]) : [part])), ...more] });
const one = { cause: "1", severity: "S2", reach: "on", title: "the total is not rounded" };
cases(ruleOf("review-cause-is-told-whole"), wordings["review-cause-is-told-whole"], [
  ["no count", page({ counts: [] }), fault("no-count"), "how many causes it found"],
  ["two counts", page({ counts: ["1", "2"] }), fault("count-twice", "", "2"), "twice"],
  ["a count in words", page({ counts: ["one"] }), fault("count-is-no-number", "", "one"), "as “one”"],
  ["a priority", page({ older: ["priority: 1 P2"] }), fault("older-line", "", "priority: 1 P2"), "no longer holds"],
  ["a cause with no number", page({ causes: [{ ...one, cause: "0" }] }), fault("no-number", "0", one.title), "without a number of its own"],
  ["two causes of one number", page({ counts: ["2"], causes: [one, one] }), fault("cause-twice", "1"), "two causes 1"],
  ["an unknown severity", page({ causes: [{ ...one, severity: "P1" }] }), fault("no-severity", "1", "P1", "S1, S2, S3, S4"), "“P1”"],
  ["an unknown reach", page({ causes: [{ ...one, reach: "yes" }] }), fault("no-reach", "1", "yes", "on, off"), "the reach “yes”"],
  ["a cause with no words", page({ causes: [{ ...one, title: "" }] }), fault("no-title", "1"), "no words of its own"],
  ["a place of no cause", page({ places: [...PAGE.places, { cause: "2", place: "-", seen: "so" }] }), fault("place-of-no-cause", "2", "-"), "holds no cause of that number"],
  ["a rating where a place belongs", page({ places: [{ cause: "1", place: "S2", seen: "on src/bill.ts:14" }] }), fault("place-is-rated", "1", "S2"), "where its place belongs"],
  ["a place with no line", page({ places: [{ cause: "1", place: "src/bill.ts", seen: "so" }] }), fault("no-place", "1", "src/bill.ts"), "a path, a colon and a line"],
  ["a place where nothing is said to be seen", page({ places: [{ cause: "1", place: "src/bill.ts:14", seen: "" }] }), fault("nothing-seen", "1", "src/bill.ts:14"), "what is seen there"],
  ["a line that says nothing", page(parts("sentence", "")), fault("part-says-nothing", "1", "sentence"), "what goes wrong for a person"],
  ["neither yes nor no", page(parts("by-mistake", "perhaps")), fault("neither-yes-nor-no", "1", "perhaps"), "Write yes or no"],
  ["two sentences", page(parts("", null, [{ cause: "1", name: "sentence", says: "again" }])), fault("part-twice", "1", "sentence"), "twice"],
  ["a count that is not that of its causes", page({ counts: ["2"] }), fault("other-count", "", "2", "1"), "2 causes and holds 1"],
  ["a line of a cause it does not hold", page(parts("", null, [{ cause: "3", name: "refutes", says: "AC-1.1" }])), fault("part-of-no-cause", "3", "refutes"), "cause 3"],
  ["a cause with no place", page({ places: [] }), fault("part-missing", "1", "finding"), "finding: <number>"],
  ["a cause nobody meets", page(parts("met-by", null)), fault("part-missing", "1", "met-by"), "met-by: <number>"],
  ["a cause with no answer on mistakes", page(parts("by-mistake", null)), fault("part-missing", "1", "by-mistake"), "by-mistake: <number>"],
  ["a cause with no sentence", page(parts("sentence", null)), fault("part-missing", "1", "sentence"), "sentence: <number>"],
  ["a cause in a file with no command that shows it", page(parts("shown", null)), fault("part-missing", "1", "shown"), "the command that shows it"],
], [
  ["a cause told whole", page()],
  ["no cause at all", page(CLEAN)],
  ["a cause in no file, with no command", page({ ...parts("shown", null), places: [{ cause: "1", place: "-", seen: "nothing says it" }] })],
  ["a cause in two places, shown by two commands", page({ places: [...PAGE.places, { cause: "1", place: "src/tax.ts:3", seen: "the same" }], ...parts("", null, [{ cause: "1", name: "shown", says: "bun test tax" }]) })],
  ["a review that was given no scale", page({ counts: [] }, { ...EVIDENCE, rates: false })],
]);

const NO_SCALE: AskedReview = { ...STRUCTURE, rates: false };
cases(ruleOf("review-result-follows-from-what-it-found"), wordings["review-result-follows-from-what-it-found"], [
  ["a pass beside a cause", page(says({ result: "pass" })), fault("other-result", "", "pass", "flag"), "it holds a cause"],
  ["a flag beside none", page(CLEAN), fault("other-result", "", "flag", "pass"), "it holds no cause"],
  ["a failure, which the causes decide", page(says({ result: "fail" })), fault("other-result", "", "fail", "flag"), "result: flag"],
  ["a check that fails beside a cause", structure([answer("naming", "FAIL"), ...ANSWERED.slice(1)]), fault("check-fails", "naming", "FAIL", "FLAG"), "write FLAG"],
  ["a check that fails beside none", structure([answer("naming", "FAIL"), ...ANSWERED.slice(1)], "pass", CLEAN), fault("check-fails", "naming", "FAIL", "PASS"), "write PASS"],
  ["a cause no check found", structure([answer("naming", "PASS"), ...ANSWERED.slice(1)]), fault("no-check-flagged"), "none of its checks is flagged"],
  ["a flagged check beside no cause", structure(ANSWERED, "pass", CLEAN), fault("check-flagged-for-nothing", "naming", "FLAG", "PASS"), "flags its check naming"],
  ["with no scale, a pass beside a flagged check", structure(ANSWERED, "pass", {}, NO_SCALE), fault("check-says-worse", "naming", "FLAG", "pass"), "says FLAG"],
  ["with no scale, a flag beside a failed check", structure([answer("naming", "FAIL")], "flag", {}, NO_SCALE), fault("check-says-worse", "naming", "FAIL", "flag"), "says FAIL"],
], [
  ["a flag beside a cause", page()],
  ["a pass beside none", page({ ...CLEAN, ...says({ result: "pass" }) })],
  ["a structure review whose flagged check found its cause", structure(ANSWERED)],
  ["with no scale, a failure beside a failed check", structure([answer("naming", "FAIL")], "fail", {}, NO_SCALE)],
  ["with no scale, a flag beside a flagged check", structure(ANSWERED, "flag", {}, NO_SCALE)],
]);

const REFUTED: Partial<ReviewAsRead> = { criterionResults: [{ criterion: "AC-1.1", says: "REFUTED: a cent too high", test: null }, { criterion: "AC-1.2", says: "confirmed", test: null }] };
cases(ruleOf("refuted-criterion-has-its-cause"), wordings["refuted-criterion-has-its-cause"], [
  ["a refuted criterion no cause shows", page(REFUTED), { file: "T9.md", criteria: ["AC-1.1"] }, "AC-1.1 is refuted"],
  ["one beside a cause that shows another", page({ ...REFUTED, ...parts("", null, [{ cause: "1", name: "refutes", says: "AC-2.1" }]) }), { file: "T9.md", criteria: ["AC-1.1"] }, "AC-1.1 is refuted"],
], [
  ["one that a cause shows", page({ ...REFUTED, ...parts("", null, [{ cause: "1", name: "refutes", says: "AC-2.1" }, { cause: "1", name: "refutes", says: "AC-1.1" }]) })],
  ["a review that refutes none", page()],
  ["a review of another question", page({ ...REFUTED, ...says({ question: "adversarial" }) }, { ...EVIDENCE, question: "adversarial" })],
]);

describe("the review a page gives", () => {
  test("says what the page says", () => {
    const given = reviewPage(page({
      ...REFUTED, places: [...PAGE.places, { cause: "1", place: "src/bill.ts:90", seen: "again" }, { cause: "1", place: "-", seen: "nobody says so" }],
      ...parts("", null, [{ cause: "1", name: "refutes", says: "AC-1.1" }, { cause: "1", name: "refutes", says: "AC-2.1" }, { cause: "1", name: "refutes", says: "AC-1.1" }, { cause: "1", name: "restates", says: "/run/T8.md#3" }]),
    }).page, EVIDENCE);
    expect(given).toEqual({
      question: "evidence", result: "flag", scope: "piece", from: written(A), to: written(B),
      criterionResults: [{ criterion: "AC-1.1", result: "refuted", test: null }, { criterion: "AC-1.2", result: "confirmed", test: null }],
      causes: [{
        cause: 1, severity: "S2", reach: "on", title: "the total is not rounded", sentence: "A bill may be a cent too high", byMistake: false,
        files: ["src/bill.ts"], refutes: ["AC-1.1", "AC-2.1"], restates: { file: "/run/T8.md", cause: 3 },
      }],
    });
  });
  test.each([["no range", page({ ranges: [] })], ["a cause not told whole", page({ places: [] })], ["a result that is not its own", page(CLEAN)]])("is none where the page has %s", (_, { page: read, asked }) => {
    expect(reviewPage(read, asked)).toBeNull();
  });
});

// ---- recording a review

cases(ruleOf("evidence-review-follows-the-walk"), wordings["evidence-review-follows-the-walk"], [
  ["a review of the evidence before a walk", { question: "evidence", walksOwed: [T1, T2] }, { walks: ["T1", "T2"] }, "T1, T2 has no walk"],
], [["the same after them", { question: "evidence", walksOwed: [] }], ["a review of the code before a walk", { question: "structure", walksOwed: [T1] }]]);

const known = (role: ReviewersOfARecord["known"][number]["role"], questions: ReviewersOfARecord["known"][number]["questions"], started = true) => ({ role, questions, started });
const given = (...agents: ReviewersOfARecord["known"]): ReviewersOfARecord => ({ question: "evidence", reviewer: "reader", known: agents });
const dealt = { question: "evidence", reviewer: "reader", role: "" };
cases(ruleOf("review-is-of-the-agent-dealt-it"), wordings["review-is-of-the-agent-dealt-it"], [
  ["a name nobody has", given(), { ...dealt, fault: "unknown" }, "no agent reader was started"],
  ["an agent that writes", given(known("implementor", ["evidence"])), { ...dealt, fault: "no-reviewer", role: "implementor" }, "started as implementor"],
  ["an agent that is none of bionic's", given(known(null, [])), { ...dealt, fault: "no-reviewer" }, "with no role"],
  ["a name that a writer bears too", given(known("critic", ["evidence"]), known("senior-implementor", [])), { ...dealt, fault: "no-reviewer", role: "senior-implementor" }, "no reviewer"],
  ["a reviewer of other questions", given(known("critic", ["structure"])), { ...dealt, fault: "other-question" }, "was not given the question evidence"],
  ["one that never started", given(known("auditor", ["evidence"], false)), { ...dealt, fault: "never-started" }, "never started"],
  ["one that started for another question alone", given(known("auditor", ["evidence"], false), known("auditor", ["structure"])), { ...dealt, fault: "never-started" }, "never started"],
], [["an auditor that was dealt it", given(known("auditor", ["evidence"]))], ["a critic started a second time", given(known("critic", ["evidence"], false), known("critic", ["evidence", "structure"]))]]);

const RECORD: RecordOfAReviewer = { file: "/run/T9.md", reviewer: "reader", task: T1, named: ["/run/T9.md"], others: [] };
cases(ruleOf("review-record-is-its-reviewers-own"), wordings["review-record-is-its-reviewers-own"], [
  ["a file nobody named to it", { ...RECORD, file: "/run/T8.md" }, { file: "/run/T8.md", reviewer: "reader", named: ["/run/T9.md"] }, "told to write /run/T9.md"],
  ["a reviewer that was told no file", { ...RECORD, named: [] }, { file: "/run/T9.md", reviewer: "reader", named: [] }, "no file was named"],
  ["a later reading numbered 1", { ...RECORD, file: "/run/T9-1.md" }, { file: "/run/T9-1.md", reviewer: "reader", named: ["/run/T9.md"] }, "a higher number"],
  ["the same name in another folder", { ...RECORD, file: "/old/T9-2.md" }, { file: "/old/T9-2.md", reviewer: "reader", named: ["/run/T9.md"] }, "/run/T9.md"],
], [["its file", RECORD], ["a later reading beside it", { ...RECORD, file: "/run/T9-2.md" }], ["a tenth reading", { ...RECORD, file: "/run/T9-10.md" }]]);

const other = { reviewer: "second", task: T2, named: ["/run/T9.md"] };
cases(ruleOf("review-record-is-one-reviewers"), wordings["review-record-is-one-reviewers"], [
  ["a file another agent was told to write", { ...RECORD, others: [other] }, { file: "/run/T9.md", other: "second" }, "second, which is at work"],
  ["the same where neither has a task", { ...RECORD, task: null, others: [{ ...other, task: null }] }, { file: "/run/T9.md", other: "second" }, "one reviewer's"],
], [
  ["a file of its own", { ...RECORD, others: [{ ...other, named: ["/run/T8.md"] }] }],
  ["the same reviewer", { ...RECORD, others: [{ ...other, reviewer: "reader" }] }],
  ["another agent at the same task", { ...RECORD, others: [{ ...other, task: T1 }] }],
]);

const RANGE: ReviewedRange = {
  file: "T9.md", question: "evidence", scope: "piece", from: written(A), to: written(B), onTheBranch: true, ofOneHistory: true, head: F,
  base: { written: A, commit: A }, readTo: null, startsInTime: true, startsAtTheBase: true,
};
cases(ruleOf("review-reads-the-working-branch"), wordings["review-reads-the-working-branch"], [
  ["an end that is no commit", { ...RANGE, to: UNKNOWN }, { file: "T9.md", commit: "feedbeef", fault: "end-unknown", head: F }, "read up to feedbeef"],
  ["an end on another branch", { ...RANGE, onTheBranch: false }, { file: "T9.md", commit: B, fault: "end-elsewhere", head: F }, "does not hold"],
  ["a start that is no commit", { ...RANGE, from: UNKNOWN }, { file: "T9.md", commit: "feedbeef", fault: "start-unknown", head: F }, "starts at feedbeef"],
  ["a start on another branch", { ...RANGE, ofOneHistory: false }, { file: "T9.md", commit: A, fault: "start-elsewhere", head: F }, "not in the history"],
], [["a range of the branch", RANGE]]);

const NO_BASE = { ...RANGE, base: { written: null, commit: null } };
cases(ruleOf("reviews-start-from-a-known-commit"), wordings["reviews-start-from-a-known-commit"], [
  ["a first review where the plan names no start", NO_BASE, { file: "T9.md", question: "evidence", scope: "piece", written: "" }, "the first review of evidence"],
  ["a start that is no commit here", { ...NO_BASE, base: { written: "HEAD", commit: null } }, { file: "T9.md", question: "evidence", scope: "piece", written: "HEAD" }, "from “HEAD”"],
  ["a later review of the whole", { ...NO_BASE, scope: "whole", readTo: { is: "review", commit: B } }, { file: "T9.md", question: "evidence", scope: "whole", written: "" }, "it read the whole"],
], [["a known start", RANGE], ["a later review of a piece, which goes on from the last", { ...NO_BASE, readTo: { is: "review", commit: B } }]]);

const LATE = { ...RANGE, from: written(C), to: written(D), startsInTime: false };
const unread = { file: "T9.md", question: "evidence", from: C, to: D };
cases(ruleOf("review-leaves-nothing-unread"), wordings["review-leaves-nothing-unread"], [
  ["a start past the last review", { ...LATE, readTo: { is: "review", commit: B } }, { ...unread, since: "review", commit: B }, "the last review of it ended at bbbbbbbbbbbb"],
  ["a start past a waiver", { ...LATE, readTo: { is: "waiver", commit: B } }, { ...unread, since: "waiver", commit: B }, "the principal waived it at"],
  ["a first review that starts late", LATE, { ...unread, since: "start", commit: A }, "the run began from aaaaaaaaaaaa"],
], [["a start in time", RANGE], ["no known start of the run, which another rule refuses", { ...LATE, base: NO_BASE.base }]]);

cases(ruleOf("whole-review-reads-from-the-start"), wordings["whole-review-reads-from-the-start"], [
  ["a review of the whole that starts late", { ...RANGE, scope: "whole", from: written(B), startsAtTheBase: false }, { file: "T9.md", from: B, base: A }, "after aaaaaaaaaaaa"],
], [
  ["one that starts where the run began", { ...RANGE, scope: "whole" }],
  ["a piece that starts late", { ...RANGE, startsAtTheBase: false }],
  ["no known start of the run, which another rule refuses", { ...NO_BASE, scope: "whole", startsAtTheBase: false }],
]);

const AGAIN: ReviewRecordedAgain = { file: "T9.md", from: written(B), to: C, recordedFor: B, decided: false };
cases(ruleOf("review-goes-on-where-it-ended"), wordings["review-goes-on-where-it-ended"], [
  ["a later reading that starts elsewhere", { ...AGAIN, from: written(A) }, { file: "T9.md", fault: "starts-elsewhere", recorded: B, from: A, to: C }, "recorded up to bbbbbbbbbbbb"],
  ["a start that is no commit", { ...AGAIN, from: UNKNOWN }, { file: "T9.md", fault: "starts-elsewhere", recorded: B, from: "feedbeef", to: C }, "starts at feedbeef"],
  ["the same commit after a decision", { ...AGAIN, to: B, decided: true }, { file: "T9.md", fault: "decided-already", recorded: B, from: B, to: B }, "a file of its own"],
], [["a later reading that goes on", { ...AGAIN, decided: true }], ["the same commit again", { ...AGAIN, to: B }], ["a first reading", { ...AGAIN, recordedFor: null }]]);

const span = (from: Commit, commit: Commit) => ({ from: written(from), commit });
const TWICE = { question: "structure", file: "T9.md", granted: 0, earlier: [span(A, B), span(A, C)], reading: span(A, D) } as const;
cases(ruleOf("question-is-read-in-full-twice"), wordings["question-is-read-in-full-twice"], [
  ["a third full reading", TWICE, { question: "structure", file: "T9.md", made: 3, atMost: 2 }, "in full 3 times"],
  ["a fourth after one granted pass", { ...TWICE, granted: 1, earlier: [...TWICE.earlier, span(A, D)], reading: span(A, F) }, { question: "structure", file: "T9.md", made: 4, atMost: 3 }, "it is given 3"],
], [
  ["a second one", { ...TWICE, earlier: [span(A, B)] }],
  ["one that goes on from an earlier reading", { ...TWICE, reading: span(C, D) }],
  ["a third with a granted pass", { ...TWICE, granted: 1 }],
  ["a full one of a commit that was read in full", { ...TWICE, reading: span(A, C) }],
  ["a third where one of the two only went on", { ...TWICE, earlier: [span(A, B), span(B, C)] }],
]);
test("a full reading is counted once for its commit, and one that goes on from another is none", () => {
  expect(fullReadings([span(A, B), span(A, B), span(B, C)], span(A, D), 0)).toEqual({ made: 2, atMost: 2 });
  expect(fullReadings([], { from: UNKNOWN, commit: B }, 2)).toEqual({ made: 1, atMost: 4 });
});

// ---- a cause and what is decided of it

const HELD = { file: "T9.md", named: 1, recorded: true, held: [1, 2], laterReading: false, refuted: [{ criterion: "AC-1.1", cause: null }, { criterion: "AC-1.2", cause: 2 }] };
const names = { file: "T9.md", named: "3", held: ["1", "2"] };
cases(ruleOf("cause-is-of-a-recorded-review"), wordings["cause-is-of-a-recorded-review"], [
  ["a file that is no recorded review", { ...HELD, recorded: false }, { ...names, named: "1", fault: "not-recorded" }, "Record it first"],
  ["a number it does not hold", { ...HELD, named: 3 }, { ...names, fault: "no-such-cause" }, "it holds 1, 2"],
  ["a number where it holds none", { ...HELD, held: [] }, { ...names, named: "1", held: [], fault: "no-such-cause" }, "it holds none"],
  ["a number of a later reading that is not recorded", { ...HELD, named: 3, laterReading: true }, { ...names, fault: "later-reading" }, "a later one that is not"],
  ["a criterion it does not refute", { ...HELD, named: "AC-3.1" }, { ...names, named: "AC-3.1", fault: "not-refuted" }, "does not refute AC-3.1"],
  ["a criterion that one of its causes refutes", { ...HELD, named: "AC-1.2" }, { ...names, named: "AC-1.2", held: ["2"], fault: "has-a-cause" }, "by its cause 2"],
], [["a cause it holds", HELD], ["a criterion it refutes with no cause", { ...HELD, named: "AC-1.1" }]]);

const FILE = { file: "T9.md" };
const decision = (one: Partial<RecordedCause>, to: CauseDecision["to"], by: CauseDecision["by"] = "orchestrator"): CauseDecision => ({ reading: FILE, cause: cause(one), by, to });
const kept = <const Why extends string>(why: Why, of: readonly string[] = []) => ({ cause: "T9.md#1", of, fault: why });
cases(ruleOf("cause-is-the-orchestrators-to-decide"), wordings["cause-is-the-orchestrators-to-decide"], [
  ["a cause the principal was asked about", decision({ asked: D4 }, "fix"), kept("asked", ["D4"]), "the decision D4"],
  ["the same, decided by the principal beside their decision", decision({ asked: D4 }, "defer", "principal"), kept("asked", ["D4"]), "was asked"],
  ["a fix of what the principal left", decision({ resolution: decided("defer", "principal") }, "fix"), kept("decided", ["defer"]), "their word stands"],
  ["leaving one of the gravest", decision({ severity: "S1" }, "defer"), kept("gravest"), "severity S1"],
  ["holding one of the gravest to be none", decision({ severity: "S1" }, "refute"), kept("gravest"), "severity S1"],
  ["leaving what an agent could do by mistake", decision({ byMistake: true }, "defer"), kept("by-mistake"), "by plain mistake"],
  ["leaving what refutes a criterion", decision({ refutes: ["AC-1.1", "AC-2.1"] }, "defer"), kept("refutes", ["AC-1.1", "AC-2.1"]), "AC-1.1, AC-2.1 is not met"],
], [
  ["leaving another", decision({}, "defer")],
  ["a fix of the gravest", decision({ severity: "S1", byMistake: true, refutes: ["AC-1.1"] }, "fix")],
  ["the orchestrator's own decision, made anew", decision({ resolution: decided("fix") }, "defer")],
  ["the principal leaving the gravest", decision({ severity: "S1", byMistake: true, refutes: ["AC-1.1"] }, "defer", "principal")],
  ["the principal changing their mind", decision({ resolution: decided("defer", "principal") }, "fix", "principal")],
]);

cases(ruleOf("refuted-criterion-is-the-principals-to-give-up"), wordings["refuted-criterion-is-the-principals-to-give-up"], [
  ["the orchestrator giving it up", { file: "T9.md", criterion: "AC-1.1", by: "orchestrator", to: "defer" }, { file: "T9.md", criterion: "AC-1.1" }, "AC-1.1"],
  ["a fix of no cause", { file: "T9.md", criterion: "AC-1.1", by: "principal", to: "fix" }, { file: "T9.md", criterion: "AC-1.1" }, "names no cause"],
], [["the principal giving it up", { file: "T9.md", criterion: "AC-1.1", by: "principal", to: "defer" }]]);

cases(ruleOf("review-answer-has-its-words"), wordings["review-answer-has-its-words"], [
  ["a waiver with no reason", { what: "waiver", of: "structure", words: "" }, { what: "waiver", of: "structure" }, "review of structure is waived only"],
  ["a decision with a blank one", { what: "decision", of: "T9.md#1", words: " \t" }, { what: "decision", of: "T9.md#1" }, "What becomes of T9.md#1"],
  ["a known limit with no sentence", { what: "sentence", of: "T9.md#1", words: "\n" }, { what: "sentence", of: "T9.md#1" }, "one sentence"],
  ["a diagnosis that does not say what was missed", { what: "diagnosis", of: "structure", words: "" }, { what: "diagnosis", of: "structure" }, "missed the cause"],
], [["words", { what: "waiver", of: "structure", words: "a prototype" }], ["a dash, which is a word like any other", { what: "sentence", of: "T9.md#1", words: "-" }]]);

const LINK: CauseLink = { reading: FILE, cause: cause(), task: T1, tasks: [T1, T2], settledBy: null };
cases(ruleOf("linked-task-is-of-the-plan"), wordings["linked-task-is-of-the-plan"],
  [["a task the plan does not have", { ...LINK, task: T3 }, { cause: "T9.md#1", task: "T3" }, "no task T3"]], [["one it has", LINK]]);
cases(ruleOf("landed-fix-is-taken-back-with-a-reason"), wordings["landed-fix-is-taken-back-with-a-reason"],
  [["a cause that a landing settled", { ...LINK, settledBy: { task: T2, commit: C } }, { cause: "T9.md#1", task: "T2", commit: C }, "when T2 landed at cccccccccccc"]], [["another", LINK]]);

const limit = (one: Partial<RecordedCause>, state: StandingCause["state"]) => ({ reading: FILE, cause: cause(one), state });
cases(ruleOf("known-limit-is-of-a-cause-left-unfixed"), wordings["known-limit-is-of-a-cause-left-unfixed"], [
  ["a cause with its task", limit({ resolution: decided("fix", "orchestrator", T1) }, "to-fix"), { cause: "T9.md#1", fault: "has-its-task" }, "has its task"],
  ["a cause the principal has fixed", limit({ resolution: decided("fix", "principal") }, "to-fix"), { cause: "T9.md#1", fault: "the-principal-has-it-fixed" }, "the principal's direction"],
  ["a fixed cause", limit({}, "fixed"), { cause: "T9.md#1", fault: "fixed" }, "T9.md#1 is fixed"],
], [
  ["a cause left as it is", limit({ resolution: decided("defer") }, "deferred")],
  ["one not decided yet", limit({}, "undecided")],
  ["one the principal is asked about", limit({ asked: D4 }, "asked")],
  ["one the orchestrator has fixed", limit({ resolution: decided("fix") }, "to-fix")],
  ["a fixed one that refutes a criterion, whose next review may still refuse it", limit({ refutes: ["AC-1.1"] }, "fixed")],
]);

const COSTS = [{ part: "landing-check", seconds: 40, owed: false }, { part: "full-test-run", seconds: 300, owed: true }, { part: "review", seconds: null, owed: false }] as const;
const asking = { cause: "T9.md#1", severity: "S2", sentence: CAUSE.sentence, to: "defer", refutes: ["AC-1.1"], seconds: 340, notMeasured: ["review"], owedAlready: ["full-test-run"] } as const;
cases(ruleOf("principals-decision-on-a-cause-is-asked"), wordings["principals-decision-on-a-cause-is-asked"], [
  ["leaving a cause in the principal's name", { ...decision({ refutes: ["AC-1.1"] }, "defer", "principal"), costs: COSTS }, asking, "AC-1.1 is released not met"],
  ["a fix in their name, of a cause with no sentence", { ...decision({ sentence: "" }, "fix", "principal"), costs: [] },
    { ...asking, to: "fix", refutes: [], sentence: CAUSE.title, seconds: 0, notMeasured: [], owedAlready: [] }, "It is fixed before the release"],
], [["the orchestrator's own decision", { ...decision({}, "defer"), costs: COSTS }]]);

const ALL_FILES: WrittenCause = { ...CAUSE, files: ["src/tax.ts", "src/bill.ts"] };
describe("where a cause stands", () => {
  const STATES: readonly (readonly [string, Partial<RecordedCause>, StandingCause["state"]])[] = [
    ["nothing decided", {}, "undecided"],
    ["a fix decided", { resolution: decided("fix") }, "to-fix"],
    ["left as a known limit", { resolution: decided("defer") }, "deferred"],
    ["held to be none", { resolution: decided("refute") }, "refuted"],
    ["asked, whatever was decided before", { resolution: decided("defer", "principal"), asked: D4 }, "asked"],
    ["the orchestrator's decision on a cause that is as it was, with its files in another order", { resolution: decided("defer"), files: ["src/bill.ts", "src/tax.ts"], decidedOn: ALL_FILES }, "deferred"],
    ["the orchestrator's decision on a cause that was less grave", { resolution: decided("defer"), decidedOn: { ...CAUSE, severity: "S3" } }, "undecided"],
    ["the same of its reach", { resolution: decided("defer"), decidedOn: { ...CAUSE, reach: "off" } }, "undecided"],
    ["the same of mistakes", { resolution: decided("defer"), decidedOn: { ...CAUSE, byMistake: true } }, "undecided"],
    ["the same of its files", { resolution: decided("defer"), decidedOn: ALL_FILES }, "undecided"],
    ["another file in place of its own", { resolution: decided("defer"), decidedOn: { ...CAUSE, files: ["src/tax.ts"] } }, "undecided"],
    ["the principal's decision on a cause that has changed", { resolution: decided("defer", "principal"), decidedOn: { ...CAUSE, severity: "S3" } }, "deferred"],
    ["a fix that landed after the reading", { resolution: decided("fix"), fixes: [made(C)] }, "fixed"],
    ["a fix that landed before it, which the reading saw", { resolution: decided("fix"), fixes: [made(A)] }, "to-fix"],
    ["a task linked afterwards, wherever it landed", { resolution: decided("fix"), fixes: [linked(A)] }, "fixed"],
    ["a fix that landed elsewhere", { resolution: decided("fix"), fixes: [made(ELSEWHERE)] }, "to-fix"],
    ["a landed fix of a cause that is asked about", { asked: D4, fixes: [made(C)] }, "fixed"],
  ];
  test.each(STATES)("%s", (_, one, state) => {
    expect(causeState(cause(one), B, BRANCH)).toBe(state);
  });
  test("what was decided says nothing of a fix", () => {
    expect(decisionOn(cause({ fixes: [made(C)] }))).toBe("undecided");
  });
});

describe("what a review comes to", () => {
  const RESULTS_NOW: readonly (readonly [string, Parameters<typeof resultNow>[0], ReturnType<typeof resultNow>])[] = [
    ["no cause and a pass", { result: "pass", causes: [] }, "pass"],
    ["no cause and a failure", { result: "fail", causes: [] }, "fail"],
    ["a cause not decided", { result: "flag", causes: [cause()] }, "undecided"],
    ["a cause asked", { result: "flag", causes: [cause({ asked: D4 })] }, "undecided"],
    ["a cause to fix beside one not decided", { result: "flag", causes: [cause(), cause({ resolution: decided("fix") })] }, "fail"],
    ["every cause left", { result: "flag", causes: [cause({ resolution: decided("defer") }), cause({ resolution: decided("refute") })] }, "flag"],
    ["a failure with every cause left", { result: "fail", causes: [cause({ resolution: decided("defer") })] }, "flag"],
    ["a cause not decided whose task has landed", { result: "flag", causes: [cause({ fixes: [made(C)] })] }, "fail"],
    ["a pass beside a cause not decided", { result: "pass", causes: [cause()] }, "pass"],
    ["a pass beside a cause to fix", { result: "pass", causes: [cause({ resolution: decided("fix") })] }, "fail"],
  ];
  test.each(RESULTS_NOW)("%s", (_, one, result) => {
    expect(resultNow(one)).toBe(result);
  });
});

// ---- where a question stands

const TO_FIX = cause({ resolution: decided("fix") });
const OTHER = cause({ cause: 2, title: "the tax is counted twice" });
const FIXED_AT_C = cause({ resolution: decided("fix"), fixes: [made(C)] });
const FAILED = { result: "flag", causes: [FIXED_AT_C] } as const;
const docs = (commit: Commit, checked: boolean) => code(commit, { changes: "release-documents", checked });
type Asked = Omit<Parameters<typeof questionState>[0], "question">;
const asked = (links: readonly ReviewLink[], other: Partial<Asked> = {}): Asked => ({ links, wholeToo: false, branch: upTo(B), ...other });
const failing = (one: Partial<Reading>, waits: Extract<QuestionState, { readonly is: "failing" }>["waits"]): QuestionState => ({ is: "failing", by: reading(one), waits });

const QUESTIONS: readonly (readonly [string, Asked, QuestionState])[] = [
  ["never read", asked([]), { is: "not-read" }],
  ["a pass at the head", asked([link({ result: "pass" })]), { is: "covered" }],
  ["a pass, and code since", asked([link({ result: "pass" })], { branch: BRANCH }), { is: "not-covered", after: B, owes: "reading" }],
  ["a pass, and prose since", asked([link({ result: "pass" })], { branch: [...upTo(B), code(C, { changes: "prose" })] }), { is: "covered" }],
  ["a pass, and a release's documents that were checked", asked([link({ result: "pass" })], { branch: [...upTo(B), docs(C, true)] }), { is: "covered" }],
  ["the same, not checked", asked([link({ result: "pass" })], { branch: [...upTo(B), docs(C, false), code(D, { changes: "prose" })] }), { is: "not-covered", after: B, owes: "release-check" }],
  ["the same beside code", asked([link({ result: "pass" })], { branch: [...upTo(B), docs(C, false), code(D)] }), { is: "not-covered", after: B, owes: "reading" }],
  ["a pass, and a clean merge of the integration branch", asked([link({ result: "pass" })], { branch: [...upTo(B), code(C, { is: "clean-merge" })] }), { is: "covered" }],
  ["a pass, and a task the principal ordered", asked([link({ result: "pass" })], { branch: [...upTo(B), code(C, { is: "ordered-landing" })] }), { is: "not-covered", after: B, owes: "reading" }],
  ["a waiver, and a task the principal ordered", asked([waiver(B)], { branch: [...upTo(B), code(C, { is: "ordered-landing" })] }), { is: "covered" }],
  ["a waiver, and other code", asked([waiver(B)], { branch: BRANCH }), { is: "not-covered", after: B, owes: "reading" }],
  ["a pass of a commit that is none of the branch's", asked([link({ result: "pass", commit: ELSEWHERE })]), { is: "not-covered", after: ELSEWHERE, owes: "reading" }],
  ["a failure with no cause", asked([link({ result: "fail" })]), failing({ result: "fail" }, "fix")],
  ["a cause to fix beside one not decided", asked([link({ causes: [TO_FIX, OTHER] })]), failing({ causes: [TO_FIX, OTHER] }, "fix")],
  ["a cause not decided beside one asked", asked([link({ causes: [cause(), { ...OTHER, asked: D4 }] })]), failing({ causes: [cause(), { ...OTHER, asked: D4 }] }, "decision")],
  ["a cause asked", asked([link({ causes: [cause({ asked: D4 })] })]), failing({ causes: [cause({ asked: D4 })] }, "ruling")],
  ["every cause fixed, and no reading since", asked([link(FAILED)], { branch: BRANCH }), failing(FAILED, "confirming-reading")],
  ["a cause to fix whose criteria are waived", asked([link({ causes: [{ ...TO_FIX, waived: true }] })]), failing({ causes: [{ ...TO_FIX, waived: true }] }, "confirming-reading")],
  ["every cause left as a known limit", asked([link({ causes: [cause({ resolution: decided("defer") })] })]), { is: "covered" }],
  ["fixed, and a pass that read the fix", asked([link(FAILED), link({ commit: C, result: "pass" })], { branch: upTo(C) }), { is: "covered" }],
  ["a pass before the fix landed", asked([link(FAILED), link({ commit: B, file: "/run/T9-2.md", result: "pass" })], { branch: upTo(C) }), failing(FAILED, "confirming-reading")],
  ["a pass after a failure with no fix landed", asked([link({ causes: [TO_FIX] }), link({ commit: C, result: "pass" })], { branch: upTo(C) }), { is: "covered" }],
  ["a waiver after a failure", asked([link({ causes: [TO_FIX] }), waiver(B)]), { is: "covered" }],
  ["a failure after a waiver", asked([waiver(B), link({ causes: [TO_FIX] })]), failing({ causes: [TO_FIX] }, "fix")],
  ["a piece read where the whole is asked for too", asked([link({ result: "pass" })], { wholeToo: true }), { is: "not-read" }],
  ["the whole read", asked([link({ result: "pass", scope: "whole" })], { wholeToo: true }), { is: "covered" }],
  ["the whole read, and a piece after it", asked([link({ result: "pass", scope: "whole" }), link({ result: "pass", commit: C })], { wholeToo: true, branch: upTo(C) }), { is: "covered" }],
  ["a whole that failed, and its fixes read since", asked([link({ ...FAILED, scope: "whole" }), link({ result: "pass", commit: C })], { wholeToo: true, branch: upTo(C) }), { is: "covered" }],
  ["a whole that failed, with no fix, and a piece that passed", asked([link({ causes: [TO_FIX], scope: "whole" }), link({ result: "pass", commit: C })], { wholeToo: true, branch: upTo(C) }),
    failing({ causes: [TO_FIX], scope: "whole" }, "fix")],
  ["a waiver where the whole is asked for too", asked([waiver(B)], { wholeToo: true }), { is: "covered" }],
];
describe("where a question stands", () => {
  test.each(QUESTIONS)("%s", (_, one, state) => {
    expect(questionState({ question: "evidence", ...one })).toEqual(state);
  });
});

describe("where a question stands for the work that waits on it", () => {
  const reading = (second: number, result: Reading["result"]): ReviewLink => ({ is: "reading", reading: { ...READING, at: at(second), result } });
  const waived: ReviewLink = { is: "waiver", by: waiver(B, "evidence").by };
  const now = (isUnread: boolean, ...links: readonly ReviewLink[]) => questionNow({ question: "evidence", links, wholeToo: false, branch: upTo(B), isUnread });
  test("it is not known while nobody can read the page of its newest reading, whatever that one's result", () => {
    for (const result of ["pass", "flag", "fail"] as const) expect(now(true, reading(10, result))).toEqual({ is: "not-known" });
    expect(now(true, waived, reading(20, "pass"))).toEqual({ is: "not-known" });
  });
  test("a waiver after that reading answers it, and where the page is read it stands as the page says", () => {
    expect(now(true, reading(10, "fail"), waived)).toEqual({ is: "covered" });
    expect(now(false, reading(10, "pass"))).toEqual({ is: "covered" });
    expect(now(false)).toEqual({ is: "not-read" });
  });
});

describe("a cause that is said again", () => {
  const first = (one: Partial<RecordedCause>) => link({ file: "/run/one.md", causes: [cause(one)] });
  const second = (one: Partial<RecordedCause> = {}, other: Partial<Reading> = {}) => link({ file: "/run/two.md", commit: C, causes: [cause(one)], ...other });
  /** What was decided of each cause, and what was asked of it. */
  const decisions = (...links: readonly ReviewLink[]) =>
    withEarlierDecisions(links).flatMap((one) => (one.is === "waiver" ? ["waiver"] : one.reading.causes.map(({ resolution, asked: open }) => `${resolution?.resolution ?? "nothing"} ${open ?? "-"}`)));
  const LEFT = { resolution: decided("defer"), decidedOn: CAUSE };
  const AGAIN: readonly (readonly [string, readonly ReviewLink[], readonly string[]])[] = [
    ["keeps what was decided", [first(LEFT), second()], ["defer -", "defer -"]],
    ["keeps it over two readings", [first(LEFT), second(), link({ file: "/run/three.md", causes: [cause()] })], ["defer -", "defer -", "defer -"]],
    ["keeps it where it names the earlier one", [first(LEFT), second({ title: "other", restates: { file: "/run/one.md", cause: 1 } })], ["defer -", "defer -"]],
    ["has what was decided anew", [first(LEFT), second({ resolution: decided("fix") })], ["defer -", "fix -"]],
    ["gives nothing to the earlier one", [first({}), second(LEFT)], ["nothing -", "defer -"]],
    ["is asked about with it", [first({ asked: D4 }), second()], ["nothing D4", "nothing D4"]],
    ["has the earlier one asked about too", [first({}), second({ asked: D4 })], ["nothing D4", "nothing D4"]],
    ["is another cause in another scope", [first(LEFT), second({}, { scope: "whole" })], ["defer -", "nothing -"]],
    ["is another cause under another title", [first(LEFT), second({ title: "other" })], ["defer -", "nothing -"]],
    ["says nothing of a waiver", [first(LEFT), waiver(B), second()], ["defer -", "waiver", "defer -"]],
    ["is another cause on the same page", [link({ causes: [cause(LEFT), cause({ cause: 2 })] })], ["defer -", "nothing -"]],
    ["keeps it on a page that was read in both scopes", [first(LEFT), second({}, { scope: "whole", causes: [] }), second()], ["defer -", "defer -"]],
  ];
  test.each(AGAIN)("%s", (_, links, each) => {
    expect(decisions(...links)).toEqual([...each]);
  });
  test("is undecided all the same where it has grown", () => {
    const again = second({ severity: "S1" });
    expect(standingCauses({ links: [first(LEFT), again], branch: BRANCH }).map(({ state }) => state)).toEqual(["undecided"]);
    expect(questionState({ question: "evidence", links: [first(LEFT), again], wholeToo: false, branch: upTo(C) })).toMatchObject({ is: "failing", waits: "decision" });
    expect(questionState({ question: "evidence", links: [first(LEFT), second()], wholeToo: false, branch: upTo(C) })).toEqual({ is: "covered" });
  });
});

describe("the causes that stand", () => {
  const standsAs = (...links: readonly ReviewLink[]) => standingCauses({ links, branch: BRANCH }).map(({ reading: { file, commit }, cause: { cause: number }, state, waived }) =>
    `${file} ${commit.slice(0, 1)} ${number} ${state}${waived ? " waived" : ""}`);
  const first = { file: "/run/one.md", causes: [cause()] };
  const second = { file: "/run/two.md", commit: C };
  const CAUSES: readonly (readonly [string, readonly ReviewLink[], readonly string[]])[] = [
    ["those of one reading", [link(first)], ["/run/one.md b 1 undecided"]],
    ["one a later reading does not say again", [link(first), link({ ...second, result: "pass" })], ["/run/one.md b 1 undecided"]],
    ["one it says again under the same title", [link(first), link({ ...second, causes: [cause()] })], ["/run/two.md c 1 undecided"]],
    ["one it says again by naming it", [link(first), link({ ...second, causes: [cause({ title: "other", restates: { file: "/run/one.md", cause: 1 } })] })], ["/run/two.md c 1 undecided"]],
    ["one it names wrongly", [link(first), link({ ...second, causes: [cause({ restates: { file: "/run/one.md", cause: 2 } })] })], ["/run/one.md b 1 undecided", "/run/two.md c 1 undecided"]],
    ["one left as a known limit before a later reading", [link({ ...first, causes: [cause({ resolution: decided("defer") })] }), link({ ...second, result: "pass" })], []],
    ["one that changed since it was left, while its page is the newest", [link({ ...first, causes: [cause({ resolution: decided("defer"), decidedOn: { ...CAUSE, severity: "S3" } })] })], ["/run/one.md b 1 undecided"]],
    ["the same once a later reading does not say it again", [link({ ...first, causes: [cause({ resolution: decided("defer"), decidedOn: { ...CAUSE, severity: "S3" } })] }), link({ ...second, result: "pass" })], []],
    ["one left that the principal is asked about", [link({ ...first, causes: [cause({ resolution: decided("defer"), asked: D4 })] }), link({ ...second, result: "pass" })], ["/run/one.md b 1 asked"]],
    ["one fixed before a later reading", [link({ ...first, causes: [FIXED_AT_C] }), link({ ...second, result: "pass" })], []],
    ["one to fix, whatever a later reading came to", [link({ ...first, causes: [TO_FIX] }), link({ ...second, result: "pass" })], ["/run/one.md b 1 to-fix"]],
    ["those of a whole reading beside a later piece", [link({ ...first, scope: "whole", causes: [cause({ resolution: decided("defer") })] }), link(second)], ["/run/one.md b 1 deferred"]],
    ["said again, with the fix of the earlier one landed since", [link({ ...first, causes: [cause({ fixes: [made(D)] })] }), link({ ...second, causes: [cause()] })], ["/run/two.md c 1 fixed"]],
    ["said again after the fix of the earlier one, which did not hold", [link({ ...first, causes: [cause({ fixes: [made(C)] })] }), link({ ...second, causes: [cause()] })], ["/run/two.md c 1 undecided"]],
    ["said again by a reading that held the fix of the earlier one", [link({ ...first, causes: [cause({ fixes: [made(C)] })] }), link({ ...second, commit: D, causes: [cause()] })], ["/run/two.md d 1 undecided"]],
    ["said three times, with the fix of the first landed since", [link({ ...first, causes: [cause({ fixes: [made(D)] })] }), link({ ...second, causes: [cause()] }), link({ file: "/run/three.md", commit: C, causes: [cause()] })],
      ["/run/three.md c 1 fixed"]],
    ["a page that was read again stands once", [link(first), link({ ...first, commit: C, causes: [cause({ cause: 2 })] })], ["/run/one.md c 2 undecided"]],
    ["those of a whole reading, once a later whole one stands on a page that was read again", [link({ ...first, scope: "whole" }), link({ ...second, scope: "whole" }), link({ ...second, commit: D, causes: [cause()] })],
      ["/run/two.md d 1 undecided"]],
    ["a waiver answers those before it", [link(first), waiver(B)], ["/run/one.md b 1 undecided waived"]],
    ["and a page that was read again since is answered no more", [link({ ...first, causes: [] }), waiver(B), link({ ...first, commit: C, result: "pass", causes: [cause()] })], ["/run/one.md c 1 undecided"]],
    ["until a reading fails again", [link(first), waiver(B), link({ ...second, causes: [cause({ title: "other" })] })], ["/run/one.md b 1 undecided", "/run/two.md c 1 undecided"]],
    ["and a clean one is no failure", [link(first), waiver(B), link({ ...second, result: "pass" })], []],
  ];
  test.each(CAUSES)("%s", (_, links, stand) => {
    expect(standsAs(...links)).toEqual([...stand]);
  });
});

// ---- the criteria a review refutes

const REFUTES = { refutes: ["AC-1.1"] };
const said = (criterion: string, result: "confirmed" | "refuted" | "unverifiable" | "waived", named: { readonly file: string; readonly title: string } | null = null) => ({ criterion, result, test: named });
/** The refutations that stand over these readings of one question, each as the criterion and the file. */
const refuting = (readings: readonly Reading[], branch = BRANCH) =>
  standingRefutations(readings, branch);
const byCause = (other: Partial<RecordedCause> = {}) => reading({ causes: [cause({ ...REFUTES, ...other })] });
const byWord = reading({ criterionResults: [said("AC-1.1", "refuted"), said("AC-1.2", "confirmed")] });
const later = (other: Partial<Reading>) => reading({ file: "/run/T9-2.md", commit: D, result: "pass", ...other });
const third = (other: Partial<Reading> = {}) => later({ file: "/run/T9-3.md", commit: F, ...other });
/** A cause that refutes the criterion and has its fix, and another beside it. */
const twoCauses = (other: Partial<RecordedCause>) => reading({ causes: [cause({ ...REFUTES, fixes: [made(C)] }), cause({ cause: 2, title: "the tax is counted twice", ...other })] });

describe("the refutations that stand", () => {
  const STAND: readonly (readonly [string, readonly Reading[], readonly string[]])[] = [
    ["a criterion a cause refutes", [byCause()], ["AC-1.1"]],
    ["a criterion the review gives as refuted", [byWord], ["AC-1.1"]],
    ["a cause with no fix, whatever a later reading says", [byCause(), later({})], ["AC-1.1"]],
    ["a cause with its fix and no later reading", [byCause({ fixes: [made(C)] })], ["AC-1.1"]],
    ["a cause with its fix, and a later reading that holds it", [byCause({ fixes: [made(C)] }), later({})], []],
    ["a later reading that does not hold the fix", [byCause({ fixes: [made(D)] }), later({ commit: C, scope: "whole" })], ["AC-1.1"]],
    // A later reading takes the place of the earlier one in what is left to do, and answers no refutation by that.
    ["the same where that reading takes the place of the earlier one", [byCause({ fixes: [made(D)] }), later({ commit: C })], ["AC-1.1"]],
    ["the same, and one after it that holds the fix", [byCause({ fixes: [made(D)] }), later({ commit: C }), third()], []],
    ["a cause with a fix that landed before it was read", [byCause({ fixes: [made(A)] }), later({})], ["AC-1.1"]],
    ["a cause the principal left as a known limit, and a later pass", [byCause({ resolution: decided("defer", "principal") }), later({})], ["AC-1.1"]],
    ["a cause the principal held to be none, and a later pass", [byCause({ resolution: decided("refute", "principal") }), later({})], ["AC-1.1"]],
    ["two causes, one with its fix and one left", [twoCauses({ ...REFUTES, resolution: decided("defer", "principal") }), later({})], ["AC-1.1"]],
    ["two causes, of which the one left refutes nothing", [twoCauses({ resolution: decided("defer") }), later({})], []],
    ["a cause said again after its fix, which did not hold", [byCause({ fixes: [made(C)] }), later({ causes: [cause()] })], ["AC-1.1"]],
    ["the same, and one after it that says no more of it", [byCause({ fixes: [made(C)] }), later({ causes: [cause()] }), third()], ["AC-1.1"]],
    ["a cause said again after its fix where the later one names it under another title", [byCause({ fixes: [made(C)] }), later({ causes: [cause({ title: "other", restates: { file: "/run/T9.md", cause: 1 } })] })], ["AC-1.1"]],
    ["the same, with a fix since and a reading that holds it", [byCause({ fixes: [made(C)] }), later({ causes: [cause({ fixes: [made(F)] })] }), third()], []],
    ["the same, with a fix since and no reading that holds it", [byCause({ fixes: [made(C)] }), later({ commit: C, causes: [cause({ fixes: [made(F)] })] }), third({ commit: D })], ["AC-1.1"]],
    ["a cause said again before its fix landed", [byCause({ fixes: [made(D)] }), later({ commit: C, causes: [cause()] })], ["AC-1.1"]],
    ["the same, and a reading that holds the fix", [byCause({ fixes: [made(D)] }), later({ commit: C, causes: [cause()] }), third()], []],
    ["a cause said again by the one reading that holds the task linked to it", [byCause({ fixes: [linked(C)] }), later({ causes: [cause({ fixes: [linked(C)] })] })], ["AC-1.1"]],
    ["a cause another question says under its title", [byCause({ fixes: [made(C)] }), later({ question: "structure", causes: [cause()] }), third()], []],
    ["its page read again before the fix landed", [byCause({ fixes: [made(D)] }), reading({ commit: C, result: "pass" })], ["AC-1.1"]],
    ["its page read again, which refutes it by another cause that is fixed", [byCause(), reading({ commit: C, causes: [cause({ cause: 2, title: "other", ...REFUTES, fixes: [made(D)] })] }), third()], ["AC-1.1"]],
    ["its page read again with the fix", [byCause({ fixes: [made(C)] }), reading({ commit: D, result: "pass" })], []],
    ["a cause with its fix, and a later page that refutes it by another with none", [byCause({ fixes: [made(C)] }), later({ causes: [cause({ title: "other", ...REFUTES })] }), third()], ["AC-1.1"]],
    ["a later reading of another question", [byCause({ fixes: [made(C)] }), later({ question: "structure" })], ["AC-1.1"]],
    ["a word, and a later one that confirms it", [byWord, later({ criterionResults: [said("AC-1.1", "confirmed")] })], []],
    ["a word, and a later one that does not know", [byWord, later({ criterionResults: [said("AC-1.1", "unverifiable")] })], []],
    ["a word, and a later reading that gives others one", [byWord, later({ criterionResults: [said("AC-1.2", "confirmed")] })], ["AC-1.1"]],
    ["a word, and a later pass of the whole with none", [byWord, later({ scope: "whole" })], []],
    ["a word, and a later pass of a piece with none", [byWord, later({})], ["AC-1.1"]],
    ["a word, and a later flag of the whole", [byWord, later({ scope: "whole", result: "flag" })], ["AC-1.1"]],
    ["a word, and one that confirms it at the same commit", [byWord, later({ commit: B, criterionResults: [said("AC-1.1", "confirmed")] })], ["AC-1.1"]],
    ["a later reading that refutes it again", [byWord, later({ criterionResults: [said("AC-1.1", "refuted")] })], ["AC-1.1", "AC-1.1"]],
  ];
  test.each(STAND)("%s", (_, readings, criteria) => {
    expect(refuting(readings).map(({ criterion }) => criterion)).toEqual([...criteria]);
  });
  test("prose since the refutation is no fix", () => {
    const branch = [...upTo(B), code(C, { changes: "prose" }), code(D, { changes: "prose" })];
    expect(refuting([byWord, later({ criterionResults: [said("AC-1.1", "confirmed")] })], branch).map(({ criterion }) => criterion)).toEqual(["AC-1.1"]);
  });
});

describe("what the evidence review says of a criterion at the head", () => {
  const word = (readings: readonly Reading[], branch = upTo(D)) => wordOfTheEvidenceReview("AC-1.1", readings, branch, []);
  const confirmedAtD = later({ criterionResults: [said("AC-1.1", "confirmed")] });
  test("is its newest word", () => {
    expect(word([confirmedAtD])).toBe("confirmed");
    expect(word([confirmedAtD, later({ criterionResults: [said("AC-1.1", "unverifiable")] })])).toBe("unverifiable");
    expect(word([confirmedAtD, later({ criterionResults: [said("AC-1.2", "refuted")] })])).toBe("confirmed");
  });
  test("is the result of a later review that gave no criterion a word", () => {
    expect(word([later({ criterionResults: [said("AC-1.1", "refuted")] }), later({})])).toBe("confirmed");
    expect(word([confirmedAtD, later({ result: "fail" })])).toBe("refuted");
    expect(word([confirmedAtD, later({ result: "flag" })])).toBeNull();
  });
  test("is none where code was committed since, or another question was read", () => {
    expect(word([confirmedAtD], BRANCH)).toBeNull();
    expect(word([later({ question: "structure" })])).toBeNull();
    expect(word([])).toBeNull();
  });
  test("is that it is refuted while a refutation stands", () => {
    expect(wordOfTheEvidenceReview("AC-1.1", [confirmedAtD], upTo(D), [{ criterion: "AC-1.1", by: byWord }])).toBe("refuted");
    expect(wordOfTheEvidenceReview("AC-1.1", [confirmedAtD], upTo(D), [{ criterion: "AC-1.2", by: byWord }])).toBe("confirmed");
  });
});

const JUDGED: JudgedCriterion = { step: 8, rigor: "double", tier: "unit", state: "shown", word: "confirmed", seenByThePrincipal: false };
const OWED: readonly (readonly [string, Partial<JudgedCriterion>, ReturnType<typeof wordOwed>])[] = [
  ["before the reviews nothing", { step: 5, word: null }, "nothing"],
  ["at the reviews a word", { step: 6, word: null }, "word-of-the-review"],
  ["at the reviews any word does, also that it is refuted", { step: 7, word: "refuted" }, "nothing"],
  ["at the reviews a word that the walk waived it is none", { step: 7, word: "waived" }, "word-of-the-review"],
  ["at the release one that refutes needs a ruling", { word: "refuted" }, "ruling"],
  ["at the release no word needs one", { word: null }, "ruling"],
  ["at the release one that confirms does", {}, "nothing"],
  ["after the release too", { step: 9, word: "unverifiable" }, "ruling"],
  ["a waiver is a ruling", { state: "waived", word: "refuted" }, "nothing"],
  ["at single rigor no word is asked for", { rigor: "single", word: "refuted" }, "nothing"],
  ["a measurement that shows it needs no word", { tier: "measured", word: null }, "nothing"],
  ["one that shows nothing does", { tier: "measured", state: "refuted", word: "refuted" }, "ruling"],
  ["what a person looks at needs the principal's word at the release", { tier: "human" }, "ruling"],
  ["with their word it is done", { tier: "human", seenByThePrincipal: true }, "nothing"],
  ["with their word and no review's", { tier: "human", seenByThePrincipal: true, word: null }, "nothing"],
  ["with their word against a review's", { tier: "human", seenByThePrincipal: true, word: "refuted" }, "ruling"],
  ["at the reviews their word does", { step: 6, tier: "human", seenByThePrincipal: true, word: null }, "nothing"],
];
describe("what a criterion still waits on beside its evidence", () => {
  test.each(OWED)("%s", (_, one, owes) => {
    expect(wordOwed({ ...JUDGED, ...one })).toBe(owes);
  });

  test("the ruling, where the principal left the cause that refutes it and a later review passed", () => {
    const readings = [byCause({ resolution: decided("defer", "principal") }), later({})];
    const word = wordOfTheEvidenceReview("AC-1.1", readings, upTo(D), refuting(readings, upTo(D)));
    expect(word).toBe("refuted");
    expect([wordOwed({ ...JUDGED, word }), wordOwed({ ...JUDGED, word, state: "waived" }), wordOwed({ ...JUDGED, word, rigor: "single" })]).toEqual(["ruling", "nothing", "nothing"]);
  });

  const evidence: Evidence = { at: at(40), step: 5, name: "criterion", value: "AC-1.1", failed: [], file: "/run/AC-1.1.md", commit: B };
  const WAIVER: SaidOfCriterion = { kind: "waiver", by: waiver(B, "AC-1.1").by };
  const REFUTATION: SaidOfCriterion = { kind: "refutation", by: byWord };
  test.each([["a refutation and then a waiver", [REFUTATION, WAIVER]], ["a waiver and then a refutation", [WAIVER, REFUTATION]]] as const)("after %s, new evidence shows the criterion and the ruling is owed all the same", (_, order) => {
    const history = { criterion: "AC-1.1", tested: new Set<Commit>(), command: null };
    const waived = criterionState({ ...history, said: order });
    const shown = criterionState({ ...history, said: [...order, { kind: "evidence", by: evidence }] });
    expect([waived.is, shown.is]).toEqual(["waived", "shown"]);
    const word = wordOfTheEvidenceReview("AC-1.1", [byWord], upTo(B), []);
    expect(word).toBe("refuted");
    expect([waived, shown].map(({ is }) => wordOwed({ ...JUDGED, state: is, word }))).toEqual(["nothing", "ruling"]);
  });
});

// ---- waiving a question, and going round it

const undecidedReading = reading({ causes: [cause()] });
const stateOf = (waits: Extract<QuestionState, { readonly is: "failing" }>["waits"]): QuestionState => ({ is: "failing", by: READING, waits });
const question = (state: QuestionState, ...causes: readonly StandingCause[]) => ({ question: "evidence", state, causes, head: F }) as const;
const UNDECIDED = standing(READING, cause(), "undecided");
const ASKED = standing(READING, cause({ cause: 2, asked: D4 }), "asked");
const FIXING = standing(READING, cause({ cause: 3, resolution: decided("fix") }), "to-fix");

cases(ruleOf("failed-review-is-released-over-by-a-decision"), wordings["failed-review-is-released-over-by-a-decision"], [
  ["a question with something to fix", question(stateOf("fix"), FIXING), { question: "evidence", file: "/run/T9.md", causes: ["/run/T9.md#3"] }, "/run/T9.md#3 is to be fixed"],
  ["one that failed with no cause", question(stateOf("fix")), { question: "evidence", file: "/run/T9.md", causes: [] }, "no waiver goes over that"],
], [["one with every cause fixed", question(stateOf("confirming-reading"))], ["one not read", question({ is: "not-read" })], ["one with a cause not decided, which another rule refuses", question(stateOf("decision"), UNDECIDED)]]);

cases(ruleOf("waiver-says-what-it-lets-go"), wordings["waiver-says-what-it-lets-go"], [
  ["a cause not decided", question(stateOf("decision"), UNDECIDED, ASKED), { question: "evidence", causes: ["/run/T9.md#1", "/run/T9.md#2"] }, "/run/T9.md#1, /run/T9.md#2 is not decided"],
  ["a cause the principal has not ruled on", question(stateOf("ruling"), ASKED), { question: "evidence", causes: ["/run/T9.md#2"] }, "is not decided yet"],
], [["every cause decided", question(stateOf("confirming-reading"))], ["a question not read", question({ is: "not-read" })], ["a question that stands", question({ is: "covered" })]]);

const failedAt = (second: number, commit: Commit, file = "/run/T9.md"): ReviewLink => link({ at: at(second), commit, file, causes: [TO_FIX] });
const diagnosed = (...seconds: readonly number[]): readonly Diagnosis[] => seconds.map((second) => ({ question: "evidence", at: at(second) }));
const loop = (links: readonly ReviewLink[], diagnoses: readonly Diagnosis[] = [], granted = 0) => reviewLoop({ question: "evidence", links }, diagnoses, granted);
const TWO = [failedAt(10, B), failedAt(20, C, "/run/T9-2.md")];
const loopFacts = { question: "evidence", file: "/run/T9-2.md", made: 3, atMost: 3 };
cases(ruleOf("diagnosis-answers-a-repeated-failure"), wordings["diagnosis-answers-a-repeated-failure"], [
  ["a first failure", loop([failedAt(10, B)]), { ...loopFacts, fault: "no-repeated-failure", file: "", made: 0 }, "fixed directly"],
  ["a pass after a failure", loop([failedAt(10, B), link({ at: at(20), commit: C, result: "pass" })]), { ...loopFacts, fault: "no-repeated-failure", file: "", made: 0 }, "did not fail"],
  ["the same reading recorded again", loop([failedAt(10, B), failedAt(20, B)]), { ...loopFacts, fault: "no-repeated-failure", file: "", made: 0 }, "did not fail"],
  ["a failure past the last pass", loop(TWO, diagnosed(1, 2, 3)), { ...loopFacts, fault: "passes-spent" }, "grants more passes"],
  ["the same after a waiver", loop([...TWO, waiver(C)], diagnosed(1, 2, 3)), { ...loopFacts, fault: "waived" }, "The principal waived evidence"],
  ["a failure that has the last diagnosis", loop(TWO, diagnosed(1, 2, 25)), { ...loopFacts, fault: "passes-full" }, "Make the fix tasks"],
  ["a failure past the passes granted", loop(TWO, diagnosed(1, 2, 3, 4), 1), { ...loopFacts, fault: "passes-spent", made: 4, atMost: 4 }, "4 diagnoses"],
], [
  ["a second failure", loop(TWO)],
  ["the same page, read again at a later commit", loop([failedAt(10, B), failedAt(20, C)])],
  ["a second diagnosis of the same failure", loop(TWO, diagnosed(25))],
  ["a failure with a granted pass", loop(TWO, diagnosed(1, 2, 3), 1)],
  ["three diagnoses of another question", loop(TWO, diagnosed(1, 2, 3).map((one) => ({ ...one, question: "structure" })))],
  ["a waived question with passes left", loop([...TWO, waiver(C)])],
]);

const WAITING: WaitingReview = { question: "evidence", loop: loop([failedAt(10, B)]), unrecorded: null, causes: [], heldBy: null, fullTestRuns: true };
const task = (one: StandingCause, ...tasks: readonly { readonly task: typeof T1; readonly landed: boolean }[]) => ({ ...one, tasks });
const FIXED = standing(READING, FIXED_AT_C, "fixed");
const PASSED = link({ result: "pass" });
const NEXT: readonly (readonly [string, Partial<WaitingReview>, NextForAReview["next"], readonly string[]])[] = [
  ["its passes are spent", { loop: loop(TWO, diagnosed(1, 2, 3)), unrecorded: { file: "/run/T9-3.md", reviewer: "reader" } }, "ask-the-principal", []],
  ["a page is not recorded", { unrecorded: { file: "/run/T9-3.md", reviewer: "reader" }, causes: [task(UNDECIDED)] }, "record-the-reading", ["/run/T9-3.md"]],
  ["a cause is not decided, whatever else waits", { causes: [task(FIXING), task(UNDECIDED)] }, "decide-the-causes", ["/run/T9.md#1"]],
  ["a cause has no task", { causes: [task(FIXING), task(standing(READING, TO_FIX, "to-fix"), { task: T1, landed: false })] }, "make-fix-tasks", ["/run/T9.md"]],
  ["the same after it failed again", { loop: loop(TWO), causes: [task(FIXING)] }, "diagnose", []],
  ["the same with its diagnosis", { loop: loop(TWO, diagnosed(25)), causes: [task(FIXING)] }, "make-fix-tasks", ["/run/T9.md"]],
  ["a task is at work", { causes: [task(FIXING, { task: T1, landed: false }, { task: T2, landed: true }), task(UNDECIDED, { task: T1, landed: false })] }, "wait-for-the-tasks", ["T1"]],
  ["every task has landed", { causes: [task(FIXING, { task: T1, landed: true })] }, "wait-for-a-full-test-run", ["T1"]],
  ["the same where the plan has no full test run", { causes: [task(FIXING, { task: T1, landed: true })], fullTestRuns: false }, "ask-the-principal", []],
  ["the principal was asked", { causes: [task(ASKED)] }, "wait-for-a-ruling", ["D4"]],
  ["it was never read", { loop: loop([]) }, "have-it-read", []],
  ["every cause is fixed", { causes: [task(FIXED)] }, "have-it-read-again", ["/run/T9.md"]],
  ["the newest passed", { loop: loop([PASSED]) }, "have-it-read-again", ["/run/T9.md"]],
  ["the same while a decision holds its task", { loop: loop([PASSED]), heldBy: D4 }, "wait-for-a-ruling", ["D4"]],
  ["it failed and named no cause", { loop: loop([link({ result: "fail" })]) }, "ask-the-principal", []],
  ["its causes are waived", { causes: [task({ ...FIXING, waived: true })] }, "have-it-read-again", ["/run/T9.md"]],
  ["the criteria of its cause are waived", { causes: [task(standing(READING, cause({ waived: true }), "undecided"))], loop: loop([link({ causes: [cause()] })]) }, "have-it-read-again", ["/run/T9.md"]],
];
describe("what is next for a question", () => {
  test.each(NEXT)("where %s", (_, one, next, of) => {
    expect(nextForAReview({ ...WAITING, ...one })).toEqual({ next, of });
  });
});
cases(ruleOf("review-waits-on"), wordings["review-waits-on"],
  NEXT.map(([what, one, next, of]) => [`a question where ${what}`, { ...WAITING, ...one, state: stateOf("fix") }, { question: "evidence", next, of }, of.at(-1) ?? "It waits on"] as const),
  [["a question that stands", { ...WAITING, state: { is: "covered" } }]]);

// ---- what holds a release

cases(ruleOf("release-holds-nothing-unread"), wordings["release-holds-nothing-unread"], [
  ["a question not read", question({ is: "not-read" }), { question: "evidence", after: "", head: F }, "no review has asked evidence of it"],
  ["code nobody read", question({ is: "not-covered", after: B, owes: "reading" }), { question: "evidence", after: B, head: F }, "no review of evidence has read bbbbbbbbbbbb"],
], [["a question that stands", question({ is: "covered" })], ["one that waits on the release check alone", question({ is: "not-covered", after: B, owes: "release-check" })], ["a failed one, which another rule refuses", question(stateOf("fix"))]]);

const same = standing(later({}), cause({ resolution: decided("fix") }), "to-fix");
cases(ruleOf("release-follows-no-failed-review"), wordings["release-follows-no-failed-review"], [
  ["a cause two readings found, told once", question(stateOf("fix"), FIXING, same, UNDECIDED), { question: "evidence", file: "/run/T9.md", waits: "fix", found: [CAUSE.sentence] }, "A bill may be a cent too high"],
  ["a cause with no sentence", question(stateOf("fix"), standing(READING, cause({ sentence: " " }), "to-fix")), { question: "evidence", file: "/run/T9.md", waits: "fix", found: [CAUSE.title] }, CAUSE.title],
  ["no cause to fix", question(stateOf("fix")), { question: "evidence", file: "/run/T9.md", waits: "fix", found: [] }, "names no cause"],
  ["a cause not decided", question(stateOf("decision"), UNDECIDED, ASKED), { question: "evidence", file: "/run/T9.md", waits: "decision", found: ["/run/T9.md#1"] }, "/run/T9.md#1 is not decided"],
  ["a cause asked", question(stateOf("ruling"), ASKED), { question: "evidence", file: "/run/T9.md", waits: "ruling", found: ["/run/T9.md#2"] }, "has not ruled on /run/T9.md#2"],
  ["every cause answered and no reading since", question(stateOf("confirming-reading")), { question: "evidence", file: "/run/T9.md", waits: "confirming-reading", found: [] }, "no reading has passed since"],
], [["a question that stands", question({ is: "covered" }, FIXING)], ["one not read, which another rule refuses", question({ is: "not-read" })]]);

const open = { question: "evidence", undecided: NO_NAMES, asked: NO_NAMES, toFix: NO_NAMES };
cases(ruleOf("release-leaves-no-cause-open"), wordings["release-leaves-no-cause-open"], [
  ["open causes behind a clean later reading", question({ is: "covered" }, UNDECIDED, ASKED, FIXING), { ...open, undecided: ["/run/T9.md#1"], asked: ["/run/T9.md#2"], toFix: ["/run/T9.md#3"] }, "Not decided: /run/T9.md#1"],
  ["those a failed review does not tell of", question(stateOf("fix"), UNDECIDED, FIXING), { ...open, undecided: ["/run/T9.md#1"] }, "/run/T9.md#1"],
  ["a cause asked beside one not decided", question(stateOf("decision"), UNDECIDED, ASKED), { ...open, asked: ["/run/T9.md#2"] }, "the principal's ruling: /run/T9.md#2"],
  ["a cause to fix beside one asked", question(stateOf("ruling"), ASKED, FIXING), { ...open, toFix: ["/run/T9.md#3"] }, "no landed fix: /run/T9.md#3"],
], [
  ["no cause", question({ is: "covered" })],
  ["causes fixed or left as they are", question({ is: "covered" }, FIXED, standing(READING, cause({ resolution: decided("defer") }), "deferred"))],
  ["causes a waiver answers", question({ is: "covered" }, { ...UNDECIDED, waived: true }, { ...FIXING, waived: true })],
  ["what the failed review tells of itself", question(stateOf("fix"), FIXING)],
]);

describe("an unanswered fault holds a release whatever state the question is in", () => {
  const STATES: readonly QuestionState[] = [{ is: "not-read" }, { is: "covered" }, { is: "not-covered", after: B, owes: "release-check" }, stateOf("fix"), stateOf("decision"), stateOf("ruling"), stateOf("confirming-reading")];
  test.each([["not decided", UNDECIDED], ["asked", ASKED], ["to be fixed", FIXING]] as const)("a cause %s", (_, one) => {
    for (const state of STATES) {
      const released = question(state, one);
      const spoken = ([ "release-follows-no-failed-review", "release-leaves-no-cause-open"] as const).map((name) => ruleOf(name).decide(released)).filter((facts) => facts !== null);
      expect(JSON.stringify(spoken)).toMatch(/T9\.md#|a cent too high/);
      expect(JSON.stringify(spoken).match(/T9\.md#\d|a cent too high/g)).toHaveLength(1);
    }
  });
});

describe("what a version has to show before its release", () => {
  const ran = (passed: boolean) => ({ kind: "full-test-run", run: { commit: F, at: at(1), passed }, failedBefore: false, since: [] }) as const;
  const asRead = (isUnread: boolean, ...links: readonly ReviewLink[]) => ({ question: "evidence", links, wholeToo: false, branch: BRANCH, isUnread }) as const;
  const read = (...causes: readonly RecordedCause[]): ReviewLink => link({ commit: F, result: causes.length === 0 ? "pass" : "fail", causes });
  const shown = (passed: boolean | null, ...questions: readonly ReturnType<typeof asRead>[]) => resultsOfAHead({ head: F, said: passed === null ? [] : [ran(passed)], questions });
  test("a failed test run and a review with a cause to fix are bad, each with what was found", () => {
    expect(shown(false, asRead(false, read(cause({ resolution: decided("fix") }))))).toEqual({ bad: [{ of: "full-test-run", ran: F }, { of: "evidence", found: [CAUSE.sentence] }], missing: [] });
  });
  test("what nobody ran, read or decided is missing, and a page nobody can read is no good result", () => {
    expect(shown(null, asRead(false))).toEqual({ bad: [], missing: ["full-test-run", "evidence"] });
    expect(shown(true, asRead(true, read()))).toEqual({ bad: [], missing: ["evidence"] });
    expect(shown(true, asRead(false, read(CAUSE)))).toEqual({ bad: [], missing: ["evidence"] });
  });
  test("a version with all its results good has neither", () => {
    expect(shown(true, asRead(false, read()))).toEqual({ bad: [], missing: [] });
  });
});

// ---- the whole

const CHOOSING = {
  "questions-of-the-reviews": () => {
    const dealt = (rigor: "single" | "double", scale: "task" | "wave" | "epic") => ruleOf("questions-of-the-reviews").decide({ rigor, scale }).map(({ question: one, role, scopes }) => `${one} ${role} ${scopes.join("+")}`);
    expect(dealt("double", "wave")).toEqual(["evidence auditor piece", "adversarial critic piece+whole", "structure critic piece+whole"]);
    expect(dealt("single", "task")).toEqual(["evidence critic piece", "adversarial critic piece", "structure critic piece"]);
    expect(dealt("double", "epic")).toEqual(["evidence auditor piece", "adversarial critic piece", "structure critic piece"]);
    expect(ruleOf("questions-of-the-reviews").decide({ rigor: "single", scale: "wave" })).toEqual(dealtQuestions({ rigor: "single", scale: "wave" }));
  },
  "state-of-a-cause": () => expect(ruleOf("state-of-a-cause").decide({ cause: FIXED_AT_C, commit: B, branch: BRANCH })).toBe("fixed"),
  "decision-on-a-cause-said-again": () => {
    const links = [link({ file: "/run/one.md", causes: [cause({ asked: D4 })] }), link({ causes: [CAUSE] })];
    expect(ruleOf("decision-on-a-cause-said-again").decide(links)).toEqual(withEarlierDecisions(links));
  },
  "result-of-a-review": () => expect(ruleOf("result-of-a-review").decide(undecidedReading)).toBe("undecided"),
  "state-of-a-review-question": () => {
    for (const [, one, state] of QUESTIONS) expect(ruleOf("state-of-a-review-question").decide({ question: "evidence", ...one })).toEqual(state);
  },
  "causes-that-stand": () => expect(ruleOf("causes-that-stand").decide({ links: [link({ causes: [CAUSE] })], branch: BRANCH })).toEqual([standing(reading({ causes: [CAUSE] }), CAUSE, "undecided")]),
  "refutations-that-stand": () => expect(ruleOf("refutations-that-stand").decide({ readings: [byWord], branch: BRANCH })).toEqual([{ criterion: "AC-1.1", by: byWord }]),
  "word-of-the-review-on-a-criterion": () => expect(ruleOf("word-of-the-review-on-a-criterion").decide({ criterion: "AC-1.2", readings: [byWord], branch: upTo(B), refutes: [] })).toBe("confirmed"),
  "word-owed-on-a-criterion": () => {
    for (const [, one, owes] of OWED) expect(ruleOf("word-owed-on-a-criterion").decide({ ...JUDGED, ...one })).toBe(owes);
  },
  "correction-confirmed-by-a-review": () => {
    const own = { file: "tests/bill.test.ts", title: "rounds a bill" };
    const confirmed = (result: "confirmed" | "refuted", named: typeof own | null, asks: Reading["question"] = "evidence") =>
      ruleOf("correction-confirmed-by-a-review").decide({ criterion: "AC-1.1", test: own, readings: [reading({ question: asks, criterionResults: [said("AC-1.1", result, named)] })] });
    expect(confirmed("confirmed", own)).toBe(true);
    expect([confirmed("confirmed", null), confirmed("confirmed", { ...own, title: "rounds" }), confirmed("refuted", own), confirmed("confirmed", own, "structure")]).toEqual([false, false, false, false]);
  },
} as const;
describe("the rules that choose", () => {
  test.each(Object.entries(CHOOSING))("%s", (_, holds) => holds());
});

/** The rules of this part that the principal's yes does not open. */
const NEVER = [
  "review-record-says-what-it-read", "structure-review-answers-every-check", "review-cause-is-told-whole", "review-result-follows-from-what-it-found", "review-is-of-the-agent-dealt-it",
  "cause-is-of-a-recorded-review", "refuted-criterion-is-the-principals-to-give-up", "review-answer-has-its-words", "failed-review-is-released-over-by-a-decision",
  "release-holds-nothing-unread", "release-follows-no-failed-review", "release-leaves-no-cause-open",
];
const first = rules.findIndex(({ name }) => name === "review-record-says-what-it-read");
describe("the rules of this part", () => {
  const own = rules.slice(first);
  test("each that speaks has a case it speaks on and one it lets pass, and each that chooses its own", () => {
    expect(own.filter(({ says: does }) => does !== "nothing").flatMap(({ name }): readonly string[] => (tried.has(name) ? [] : [name]))).toEqual([]);
    expect(own.filter(({ says: does }) => does === "nothing").map(({ name }): string => name).sort()).toEqual(Object.keys(CHOOSING).sort());
  });
  test("no yes opens those that guard what the record means", () => {
    expect(own.flatMap((rule): readonly string[] => ("override" in rule && rule.override === "never" ? [rule.name] : []))).toEqual(NEVER);
  });
});

describe("the places of the shell", () => {
  /** Those that say where a pull request stands, and the one commit a landing check starts from: neither is about what was shown of the work. */
  const NOT_OURS = new Set(["line_pr_state", "line_merge_seen", "_line_merge_ask"]);
  const isOfLanding = ({ file, line, fn }: Place): boolean => fn === "poker_verb_check_from" || (file === "hooks/session-poker.sh" && line === 594);
  const places = placesOf("evidence");
  const isOurs = (place: Place): boolean => !NOT_OURS.has(place.fn) && !isOfLanding(place);
  test("each of this module is carried, and the others are left empty", () => {
    expect(faultsIn(places.filter(isOurs), rules)).toEqual([]);
    expect(places.filter(({ fn }) => NOT_OURS.has(fn)).map(({ carriedBy }) => carriedBy)).toEqual(Array.from({ length: 17 }, () => ""));
    expect(places.filter(isOfLanding)).toHaveLength(3);
    expect(faultsIn(places.filter(isOfLanding), allRules)).toEqual([]);
  });
  test("every rule of this part that refuses carries one, but for those the shell has under another name", () => {
    const carriers = new Set(places.map(({ carriedBy }) => carriedBy));
    expect(rules.slice(first).filter(({ name, says: does }) => does !== "nothing" && !carriers.has(name)).map(({ name }) => name)).toEqual([]);
  });
});
