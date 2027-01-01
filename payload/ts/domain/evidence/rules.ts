// The rules on what has been shown: evidence and what it proves, a criterion with its test and its state, walks, reviews with their
// findings and causes, and what a test run showed.
import type { Id } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { criterionState, isSameTest, type NamedTest, testInForce } from "./criterion.ts";
import { figureIn, isSameTarget, isTargetAlone, meets, targetIn } from "./figures.ts";
import {
  type EndOfShellCall, FAILING_COMMAND, headState, type HeadState, type MadeTestRun, type NamedTestRun, resultOf, showsAFailure, testRunAt, testRunEvidence,
} from "./test-runs.ts";
import type { Criterion, CriterionState, EvidenceName, TestTier } from "./types.ts";

// ---- the file that is given as evidence

/** A file given as evidence, as it was found. */
export interface EvidenceFile {
  /** As it was given. */
  readonly path: string;
  /** One that cannot be read is absent too: nobody can see what it shows. */
  readonly is: "file" | "link" | "absent";
  /** Whether what the path leads to lies in the record folder of a run, as seen on the disk: one folder can be reached under two names. */
  readonly inARecordFolder: boolean;
  /** The folder that holds the record folder of each run. */
  readonly recordFolders: string;
}

const evidenceFileIsThere = refuses({
  name: "evidence-file-is-there",
  decides: "Evidence names a file that is there and can be read.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ path, is }: EvidenceFile): { readonly file: string } | null => (is === "absent" ? { file: path } : null),
});

const evidenceFileIsNoLink = refuses({
  name: "evidence-file-is-no-link",
  decides: "Evidence names a file and no link, for what a link points at can change after the evidence was recorded.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ path, is }: EvidenceFile): { readonly file: string } | null => (is === "link" ? { file: path } : null),
});

const evidenceFileStandsInARecordFolder = refuses({
  name: "evidence-file-stands-in-a-record-folder",
  decides: "A file that is evidence stands in the record folder of a run, where it is kept.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ path, is, inARecordFolder, recordFolders }: EvidenceFile): { readonly file: string; readonly recordFolders: string } | null =>
    is === "absent" || inARecordFolder ? null : { file: path, recordFolders },
});

const releaseCheckEvidenceComesFromItsRun = refuses({
  name: "release-check-evidence-comes-from-its-run",
  decides: "That the release check passed is read from its own run, and is not recorded from a file somebody hands over.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ name, file }: { readonly name: EvidenceName; readonly file: string }): { readonly file: string } | null =>
    name === "release-check" ? { file } : null,
});

// ---- what evidence proves, and at which commit

/** The working branch as the plan names it, and the commit it is at. */
export interface WorkingBranch {
  readonly branch: string | null;
  readonly commit: Id<"commit"> | null;
}

const workingBranchHasACommit = refuses({
  name: "working-branch-has-a-commit",
  decides: "Evidence is recorded only where the plan names a working branch that has a commit, for evidence of no commit proves nothing.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ branch, commit }: WorkingBranch): { readonly branch: string } | null => (branch === null || commit === null ? { branch: branch ?? "" } : null),
});

/** What a record given as evidence says of its own making, held against the commit it is given for. */
export interface GivenEvidence {
  readonly of: "task" | "criterion" | "walk";
  readonly file: string;
  /** The commit it was made at. Null where it names none. */
  readonly commit: Id<"commit"> | null;
  /** The commit it is given for, which is the head of the working branch. */
  readonly head: Id<"commit">;
  /** What lies between the two: no change of the code, a change of it, or no way from the one to the other. */
  readonly between: "no-code" | "code" | "another-branch";
  /** Whether it was made over changes that were not committed. */
  readonly uncommitted: boolean;
  /** Null where it does not say. */
  readonly passed: boolean | null;
}
type CommitFacts = { readonly file: string; readonly commit: string; readonly head: string };

const evidenceIsOfTheWorkingBranch = refuses({
  name: "evidence-is-of-the-working-branch",
  decides: "A walk and a measurement count only where the commit they name is one of the working branch.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ of, file, commit, head, between }: GivenEvidence): CommitFacts | null =>
    of !== "task" && commit !== null && between === "another-branch" ? { file, commit, head } : null,
});

/** A walk is recorded at its own commit, so it is not asked here. With the principal's yes the evidence is recorded as made at the head. */
const evidenceIsOfTheCommitItIsGivenFor = refuses({
  name: "evidence-is-of-the-commit-it-is-given-for",
  decides: "Evidence proves only the commit it was made at: a task's is made at the head of the working branch, and a measurement there or where no code has changed since.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, file, commit, head, between }: GivenEvidence): CommitFacts | null =>
    of === "walk" || commit === head || (of === "criterion" && commit !== null && between === "no-code") ? null : { file, commit: commit ?? "", head },
});

const evidenceIsOfCommittedWork = refuses({
  name: "evidence-is-of-committed-work",
  decides: "A run over changes that were not committed is no evidence of any commit.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, uncommitted }: GivenEvidence): { readonly file: string } | null => (uncommitted ? { file } : null),
});

/** What a measurement and a walk came to stands in their own pages, criterion by criterion, and is decided there. */
const evidenceSaysThatItPassed = refuses({
  name: "evidence-says-that-it-passed",
  decides: "A task is shown by a run that says it passed; one that failed, or that does not say how it ended, shows nothing.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, file, passed }: GivenEvidence): { readonly file: string; readonly ended: "failed" | "not-told" } | null =>
    of !== "task" || passed === true ? null : { file, ended: passed === null ? "not-told" : "failed" },
});

// ---- a test that failed before the run began

/** A test file that is said to have failed already at the commit the run began from. */
export interface EarlierFailure {
  /** As a full test run names it. */
  readonly test: string;
  /** The latest full test run, with the test files that failed in it. Null where there was none. */
  readonly fullTestRun: { readonly commit: Id<"commit">; readonly failed: readonly string[] } | null;
  /** The commit the run began from: as the plan writes it, and the commit that is, where it is one. */
  readonly base: { readonly written: string | null; readonly commit: Id<"commit"> | null };
}

const earlierFailureFollowsAFullTestRun = refuses({
  name: "earlier-failure-follows-a-full-test-run",
  decides: "A test is recorded as failing since before the run began only after a full test run in which it failed, at the commit of that run.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ test, fullTestRun }: EarlierFailure): { readonly test: string } | null => (fullTestRun === null ? { test } : null),
});

const earlierFailureFailedInTheFullTestRun = refuses({
  name: "earlier-failure-failed-in-the-full-test-run",
  decides: "Only a test that failed in the latest full test run can be a failure from before the run began.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ test, fullTestRun }: EarlierFailure): { readonly test: string; readonly commit: string; readonly failed: readonly string[] } | null =>
    fullTestRun === null || fullTestRun.failed.includes(test) ? null : { test, commit: fullTestRun.commit, failed: fullTestRun.failed },
});

const commitTheRunBeganFromIsKnown = refuses({
  name: "commit-the-run-began-from-is-known",
  decides: "Whether a test failed before the run began is tried at the commit the plan says it began from, which is a commit of this repository.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ test, base }: EarlierFailure): { readonly test: string; readonly written: string } | null =>
    base.commit === null ? { test, written: base.written ?? "" } : null,
});

/** What the same test file did at the commit the run began from. */
export interface TestAtTheStart {
  readonly test: string;
  readonly base: Id<"commit">;
  readonly found: "no-such-test" | "not-run" | "passed" | "failed";
}

const earlierFailureWasThereAtTheStart = refuses({
  name: "earlier-failure-was-there-at-the-start",
  decides: "A test that was not there when the run began fails by the run's own work.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ test, base, found }: TestAtTheStart): { readonly test: string; readonly base: string } | null => (found === "no-such-test" ? { test, base } : null),
});

const earlierFailureFailedAtTheStart = refuses({
  name: "earlier-failure-failed-at-the-start",
  decides: "A test failed before the run began only where it was run at the commit the run began from and failed there; one that passes there was broken since.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ test, base, found }: TestAtTheStart): { readonly test: string; readonly base: string; readonly found: "not-run" | "passed" } | null =>
    found === "not-run" || found === "passed" ? { test, base, found } : null,
});

// ---- a criterion, its test and its state

const criterionIsOfTheRequirements = refuses({
  name: "criterion-is-of-the-requirements",
  decides: "Whatever is said of a criterion names one the run's documents hold, spelled as they spell it.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: (
    { named, criteria }: { readonly named: readonly string[]; readonly criteria: readonly string[] },
  ): { readonly unknown: readonly string[]; readonly criteria: readonly string[] } | null => {
    const unknown = named.filter((one) => !criteria.includes(one));
    return unknown.length === 0 ? null : { unknown, criteria };
  },
});

const criterionStandsRefutedUntilAnswered = refuses({
  name: "criterion-stands-refuted-until-answered",
  decides: "Of a criterion a review refuted nothing is recorded, no evidence, no other test and no waiver, until a review after the fix has answered it or the principal says yes.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: (
    { criterion, state }: { readonly criterion: string; readonly state: CriterionState },
  ): { readonly criterion: string; readonly review: string; readonly commit: string } | null =>
    state.is === "refuted" ? { criterion, review: state.by.file, commit: state.by.commit } : null,
});

interface Reasoned {
  readonly what: "waiver" | "correction";
  readonly criterion: string;
  readonly reason: string;
}

const reasonIsGiven = refuses({
  name: "reason-is-given",
  decides: "A criterion is waived, and the test it names corrected, only with the reason.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ what, criterion, reason }: Reasoned): { readonly what: Reasoned["what"]; readonly criterion: string } | null => (isBlank(reason) ? { what, criterion } : null),
});

const MEASUREMENT_LINES = ["criterion", "head", "target", "measured", "result"] as const;
type MeasurementLine = (typeof MEASUREMENT_LINES)[number];

/** A record of what was measured for one criterion, as it was read. */
export interface Measurement {
  readonly file: string;
  readonly criterion: Criterion;
  /** Its lines that begin with one of the five names, in their order. What a line says has no blanks about it. */
  readonly lines: readonly { readonly name: MeasurementLine; readonly says: string }[];
}

type MeasurementFacts = {
  readonly criterion: string;
  readonly file: string;
  readonly fault:
    | "line-twice" | "line-missing" | "other-criterion" | "target-unclear" | "no-approved-target" | "other-target"
    | "measured-unclear" | "other-result" | "target-missed";
  /** What the record, or for its target the design, says where the fault is. */
  readonly says: string;
  /** What that was held against. Empty where it was held against nothing. */
  readonly against: string;
};

const REACHED = /^(?:reached|pass|met)/i;

/** The figures are compared here. What the record says it came to is held against that and never taken from it. */
const measurementShowsItsCriterion = refuses({
  name: "measurement-shows-its-criterion",
  decides: "A measurement shows a criterion only where its record is whole, names that criterion and the target the principal approved, and its own figure meets that target.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, criterion, lines }: Measurement): MeasurementFacts | null => {
    const fault = (why: MeasurementFacts["fault"], says: string, against = ""): MeasurementFacts => ({ criterion: criterion.id, file, fault: why, says, against });
    const said = new Map<MeasurementLine, string>();
    for (const { name, says } of lines) {
      if (said.has(name)) return fault("line-twice", name);
      said.set(name, says);
    }
    const line = (name: MeasurementLine): string => said.get(name) ?? "";
    const missing = MEASUREMENT_LINES.find((name) => isBlank(line(name)));
    if (missing !== undefined) return fault("line-missing", missing);
    if (line("criterion") !== criterion.id) return fault("other-criterion", line("criterion"));

    const given = targetIn(line("target"));
    if (given === "none" || given === "unclear" || !isTargetAlone(line("target"))) return fault("target-unclear", line("target"));
    // What is done may hold figures too, and the target is in what must then be seen.
    const mustBeSeen = trimmed(criterion.shows.slice(Math.max(0, criterion.shows.indexOf(" → "))));
    const approved = targetIn(mustBeSeen);
    if (approved === "none" || approved === "unclear") return fault("no-approved-target", mustBeSeen);
    if (!isSameTarget(given, approved)) return fault("other-target", line("target"), trimmed(`${approved.bound} ${approved.figure} ${approved.unit}`));

    const measured = figureIn(line("measured"));
    if (measured === null || measured.unit !== given.unit) return fault("measured-unclear", line("measured"), line("target"));
    const met = meets(given, measured.figure);
    if (met !== REACHED.test(line("result"))) return fault("other-result", line("result"), `${line("measured")}, ${line("target")}`);
    return met ? null : fault("target-missed", line("measured"), line("target"));
  },
});

/** A test that is to be taken for the one a criterion names. */
export interface TestCorrection {
  readonly criterion: Criterion;
  readonly to: NamedTest;
  /** Whether the record holds an earlier correction of this criterion's test. */
  readonly corrected: boolean;
  /** The head of the working branch. Null where it has no commit. */
  readonly head: Id<"commit"> | null;
  /** Whether the file holds the test at that head. */
  readonly there: boolean;
}

/** The tiers at which no test shows a criterion. */
const BY_NO_TEST: ReadonlySet<TestTier> = new Set(["human", "measured"]);

const correctedCriterionNamesATest = refuses({
  name: "corrected-criterion-names-a-test",
  decides: "Only a criterion that is shown by a test has a test to correct: one that a person looks at or that is measured is shown as the design says.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ criterion }: TestCorrection): { readonly criterion: string; readonly tier: TestTier } | null =>
    criterion.test === null || BY_NO_TEST.has(criterion.tier) ? { criterion: criterion.id, tier: criterion.tier } : null,
});

const correctionNamesATest = refuses({
  name: "correction-names-a-test",
  decides: "A correction names both the file of the test and its title.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ criterion, to }: TestCorrection): { readonly criterion: string; readonly missing: "file" | "title" } | null => {
    if (isBlank(to.file)) return { criterion: criterion.id, missing: "file" };
    return isBlank(to.title) ? { criterion: criterion.id, missing: "title" } : null;
  },
});

/** After an earlier correction, naming the design's own test takes that correction back. */
const correctionNamesAnotherTest = refuses({
  name: "correction-names-another-test",
  decides: "A correction names another test than the one the criterion has.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ criterion, to, corrected }: TestCorrection): { readonly criterion: string; readonly file: string; readonly title: string } | null =>
    criterion.test !== null && !corrected && isSameTest(criterion.test, to) ? { criterion: criterion.id, file: to.file, title: to.title } : null,
});

const correctedTestIsAtTheWorkingHead = refuses({
  name: "corrected-test-is-at-the-working-head",
  decides: "A correction names a test that its file holds at the head of the working branch.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ criterion, to, head, there }: TestCorrection): { readonly criterion: string; readonly file: string; readonly title: string; readonly head: string } | null =>
    head !== null && there ? null : { criterion: criterion.id, file: to.file, title: to.title, head: head ?? "" },
});

const testInForceOfACriterion = chooses({
  name: "test-in-force-of-a-criterion",
  decides: "Which test shows a criterion: the design's; a corrected one only once the evidence review has confirmed it; and a design approved after the correction has the last word.",
  appliesTo: "tool",
  decide: testInForce,
});

const stateOfACriterion = chooses({
  name: "state-of-a-criterion",
  decides: "Whether a criterion is shown: by the newest evidence of it, and by a full test run only at a commit tested and by the exact command. A refutation stands against all evidence until a waiver ends it, and a waiver against a failure.",
  appliesTo: "tool",
  decide: criterionState,
});

// ---- the page of a walk

/** What a walk can say of a criterion. */
const WALK_RESULTS: ReadonlySet<string> = new Set(["confirmed", "refuted", "unverifiable", "waived"]);
/** The first word says it, and what stands after it is the walker's to add. */
const isWalkResult = (words: string): boolean => WALK_RESULTS.has(/[a-z]+/i.exec(words)?.[0].toLowerCase() ?? "");

/** The record of a walk, as it was read. */
export interface WalkPage {
  readonly file: string;
  /** Null where the file could not be read. */
  readonly page: {
    /** How many tables of criteria it holds. Each later one is the walk done again. */
    readonly tables: number;
    /** The rows of the latest. */
    readonly rows: readonly { readonly criterion: string; readonly result: string }[];
    /** What each line says that gives the result of a whole walk, in their order. */
    readonly wholes: readonly string[];
  } | null;
}

type WalkFacts = {
  readonly file: string;
  readonly fault: "not-read" | "no-table" | "empty-cell" | "criterion-twice" | "no-result" | "no-row" | "no-whole-result" | "more-results-than-tables";
  /** The criterion or the words the fault is in. Empty where it is in no one place. */
  readonly of: string;
};

const walkRecordHasItsForm = refuses({
  name: "walk-record-has-its-form",
  decides: "The record of a walk gives each criterion once with one of four results, and one result for each whole walk, so that no criterion is counted by a guess.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, page }: WalkPage): WalkFacts | null => {
    const fault = (why: WalkFacts["fault"], of = ""): WalkFacts => ({ file, fault: why, of });
    if (page === null) return fault("not-read");
    if (page.tables === 0) return fault("no-table");
    const seen = new Set<string>();
    for (const { criterion, result } of page.rows) {
      if (isBlank(criterion) || isBlank(result)) return fault("empty-cell", criterion);
      if (seen.has(criterion)) return fault("criterion-twice", criterion);
      if (!isWalkResult(result)) return fault("no-result", `${criterion}: ${result}`);
      seen.add(criterion);
    }
    if (seen.size === 0) return fault("no-row");
    const last = page.wholes.at(-1) ?? "";
    if (isBlank(last)) return fault("no-whole-result");
    if (page.wholes.length > page.tables) return fault("more-results-than-tables", String(page.wholes.length));
    return isWalkResult(last) ? null : fault("no-result", last);
  },
});

/** A walk that is recorded again, and what stands from the one before. */
export interface WalkAgain {
  readonly file: string;
  /** The criteria it names. */
  readonly named: readonly string[];
  /** The criteria that stand as shown by the walk recorded before. */
  readonly shown: readonly string[];
  /** Those of the run's documents. */
  readonly criteria: readonly string[];
}

const walkKeepsWhatItShowed = refuses({
  name: "walk-keeps-what-it-showed",
  decides: "A run has one record of its walk and it only grows: recorded again, it still names every criterion the walk before showed.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, named, shown, criteria }: WalkAgain): { readonly file: string; readonly missing: readonly string[] } | null => {
    const missing = shown.filter((one) => criteria.includes(one) && !named.includes(one));
    return missing.length === 0 ? null : { file, missing };
  },
});

// ---- the record of cut tests

/** A line of the record of cut tests that names a test file, as it was read. A member is null where the line does not have that part. */
export interface CutLine {
  readonly file: string;
  readonly line: number;
  /** `other`: it names a test file and begins as neither. */
  readonly is: "cut" | "rewrite" | "other";
  readonly test: NamedTest | null;
  /** What was planted to see a test fail. */
  readonly planted: string | null;
  /** The test that fails on it now. Only a cut has one. */
  readonly caughtBy: NamedTest | null;
  /** The code the test went with, in place of the three parts about a planted fault. */
  readonly goneWith: string | null;
  readonly failed: { readonly log: string; readonly shows: "no-such-file" | "no-failure" | "the-failure" } | null;
}

type CutFacts = {
  readonly file: string;
  readonly line: number;
  readonly fault: "neither-cut-nor-rewrite" | "no-fault" | "no-test" | "no-catching-test" | "no-log" | "nothing-planted" | "log-is-no-path" | "code-is-no-path";
};

const isTest = (test: NamedTest | null): test is NamedTest => test !== null && /^\S+\.test\.\w+$/.test(test.file) && !isBlank(test.title);
/** A path, and after a colon a function's name. */
const isCode = (words: string): boolean => /^[^\s:]+(?::\w+)?$/.test(words);

const cutTestNamesWhatTakesItsPlace = refuses({
  name: "cut-test-names-what-takes-its-place",
  decides: "A test that is taken out names the fault it caught and the test that catches it now, or the code it went with; one written anew names the fault it was seen to fail on.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, line, is, test, planted, caughtBy, goneWith, failed }: CutLine): CutFacts | null => {
    const fault = (why: CutFacts["fault"]): CutFacts => ({ file, line, fault: why });
    if (is === "other") return fault("neither-cut-nor-rewrite");
    if (is === "cut" && goneWith !== null) return !isTest(test) ? fault("no-test") : isCode(goneWith) ? null : fault("code-is-no-path");
    if (planted === null) return fault("no-fault");
    if (!isTest(test)) return fault("no-test");
    if (is === "cut" && !isTest(caughtBy)) return fault("no-catching-test");
    if (failed === null) return fault("no-log");
    if (isBlank(planted)) return fault("nothing-planted");
    return /^\S+$/.test(failed.log) ? null : fault("log-is-no-path");
  },
});

const testThatTakesItsPlaceWasSeenToFail = refuses({
  name: "test-that-takes-its-place-was-seen-to-fail",
  decides: "The log that a cut or a rewritten test names shows the test that catches the planted fault failing on it.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: (
    { file, line, is, test, caughtBy, failed }: CutLine,
  ): { readonly file: string; readonly line: number; readonly log: string; readonly title: string; readonly shows: "no-such-file" | "no-failure" } | null =>
    failed === null || failed.shows === "the-failure" ? null : { file, line, log: failed.log, title: (is === "cut" ? caughtBy : test)?.title ?? "", shows: failed.shows },
});

// ---- what a test run showed

const resultOfATestRun = chooses({
  name: "result-of-a-test-run",
  decides: "A test run passed only where the harness reports a completed call in the foreground, and failed only where the command ended by itself with a failing exit code. Any other report is of no result.",
  appliesTo: "tool-call-ended",
  decide: (end: EndOfShellCall) => resultOf(end),
});

const callThatShowsAFailure = chooses({
  name: "call-that-shows-a-failure",
  decides: "The shell of a session has shown that it reports a failure once a command of any kind was reported to end by itself with an exit code from 1 to 127.",
  appliesTo: "shell-command-failed",
  decide: (end: EndOfShellCall) => showsAFailure(end),
});

const evidenceOfATestRun = chooses({
  name: "evidence-of-a-test-run",
  decides: "A test run is evidence of the commit it was made at: that it fails, by the harness's report alone; that it passes, only in a session whose shell has shown that it reports a failure.",
  appliesTo: "tool",
  decide: ({ run, shown }: MadeTestRun) => testRunEvidence(run, shown),
});

const testRunOfACommit = chooses({
  name: "test-run-of-a-commit",
  decides: "What rests on a test run rests on one made at that very commit, by the exact command a tool named, under the configuration as it is approved now. The newest that showed something counts.",
  appliesTo: "tool",
  decide: ({ named, commit, made }: { readonly named: NamedTestRun; readonly commit: Id<"commit">; readonly made: readonly MadeTestRun[] }) => testRunAt(named, commit, made),
});

const stateOfAHead = chooses({
  name: "state-of-a-head",
  decides: "Whether the head of a branch passes its tests: by the newest full test run of a commit in it, for as long as no code was changed since. A failure stands until a later run passes or the principal releases over it.",
  appliesTo: "tool",
  decide: headState,
});

/** The commit the run was made at, and empty where that was not read. */
const madeAt = ({ run }: MadeTestRun): string => run.intended.state?.commit ?? "";

const testRunRanToItsEnd = tells({
  name: "test-run-ran-to-its-end",
  decides: "A test run that was not reported to end by itself in the foreground is evidence of nothing.",
  appliesTo: "tool-call-ended",
  decide: (made: MadeTestRun): { readonly commit: string } | null => {
    const evidence = testRunEvidence(made.run, made.shown);
    return evidence.shows === "nothing" && evidence.why === "not-reported" ? { commit: madeAt(made) } : null;
  },
});

const testRunIsOfCommittedCode = tells({
  name: "test-run-is-of-committed-code",
  decides: "A test run is evidence only where the worktree held no uncommitted change before it and after it, an untracked file among them, and stood at one commit throughout.",
  appliesTo: "tool-call-ended",
  decide: (made: MadeTestRun) => {
    const evidence = testRunEvidence(made.run, made.shown);
    if (evidence.shows !== "nothing") return null;
    const { why } = evidence;
    return why === "state-not-read" || why === "uncommitted-change" || why === "other-commit" ? { commit: madeAt(made), found: why } : null;
  },
});

const passingTestRunNeedsAShownFailure = tells({
  name: "passing-test-run-needs-a-shown-failure",
  decides: "A test run that passed counts only in a session whose shell has shown that it reports a failure, before the run or after it.",
  appliesTo: "tool-call-ended",
  decide: (made: MadeTestRun): { readonly commit: string; readonly type: string; readonly shell: "not-shown" | "loses-a-failure" } | null => {
    const evidence = testRunEvidence(made.run, made.shown);
    if (evidence.shows !== "nothing" || (evidence.why !== "no-shown-failure" && evidence.why !== "failing-command-passed")) return null;
    return { commit: madeAt(made), type: FAILING_COMMAND, shell: evidence.why === "no-shown-failure" ? "not-shown" : "loses-a-failure" };
  },
});

/** A head, and where it stands by the full test runs made so far. */
export interface TestedHead {
  readonly head: Id<"commit">;
  readonly state: HeadState;
}
type HeadFacts = {
  readonly head: string;
  readonly why: Exclude<HeadState["is"], "passed" | "released-over">;
  /** The commit the full test run was made at. Empty where there was none. */
  readonly ran: string;
  /** The first commit after it that changes code. Empty where none is known. */
  readonly changed: string;
};

/** A failure is gone over by the principal's word, which `state` holds, so there is no override beside it. */
const headPassesItsFullTestRun = refuses({
  name: "head-passes-its-full-test-run",
  decides: "A version is released only where a full test run passed at its commit, or at an earlier one of the branch since which no code was changed, or where the principal releases over the failure.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ head, state }: TestedHead): HeadFacts | null => {
    if (state.is === "passed" || state.is === "released-over") return null;
    return { head, why: state.is, ran: "run" in state ? state.run.commit : "", changed: state.is === "changed-since" ? state.changed : "" };
  },
});

export const rules = [
  evidenceFileIsNoLink, evidenceFileIsThere, evidenceFileStandsInARecordFolder, releaseCheckEvidenceComesFromItsRun,
  workingBranchHasACommit, evidenceIsOfTheWorkingBranch, evidenceIsOfTheCommitItIsGivenFor, evidenceIsOfCommittedWork, evidenceSaysThatItPassed,
  earlierFailureFollowsAFullTestRun, earlierFailureFailedInTheFullTestRun, commitTheRunBeganFromIsKnown,
  earlierFailureWasThereAtTheStart, earlierFailureFailedAtTheStart,
  criterionIsOfTheRequirements, criterionStandsRefutedUntilAnswered, reasonIsGiven, measurementShowsItsCriterion,
  correctedCriterionNamesATest, correctionNamesATest, correctionNamesAnotherTest, correctedTestIsAtTheWorkingHead,
  testInForceOfACriterion, stateOfACriterion,
  walkRecordHasItsForm, walkKeepsWhatItShowed,
  cutTestNamesWhatTakesItsPlace, testThatTakesItsPlaceWasSeenToFail,
  resultOfATestRun, callThatShowsAFailure, evidenceOfATestRun, testRunOfACommit, stateOfAHead,
  testRunRanToItsEnd, testRunIsOfCommittedCode, passingTestRunNeedsAShownFailure, headPassesItsFullTestRun,
] as const;
