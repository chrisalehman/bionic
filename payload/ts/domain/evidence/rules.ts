// The rules on what has been shown: evidence and what it proves, a criterion with its test and its state, walks, reviews with their
// findings and causes, and what a test run showed.
import type { Id, TaskId } from "../../core/ids.ts";
import { asks, chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { MEASUREMENT_LINES, type MeasurementLine, type MeasurementSays } from "../../formats/documents/measurement.ts";
import type { Role } from "../agents/types.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import { criterionResultIn, criterionState, isSameTest, type NamedTest, testInForce } from "./criterion.ts";
import { figureIn, isSameTarget, isTargetAlone, meets, targetIn } from "./figures.ts";
import {
  type AskedReview, causeFault, type Fault, headFault, refutedByNoCause, resultFault, type ReviewAsRead, type ReviewScope, unanswered, type WrittenCommit,
} from "./review-page.ts";
import {
  type Branch, causeName, causeState, confirmsTheTest, dealtQuestions, fullReadings, isThePrincipals, type NextForAReview, nextForAReview, passesAreSpent, questionState, type QuestionState,
  type Reading, type RecordedCause, type Refutation, resultNow, type ReviewLoop, standingCauses, type StandingCause, standingRefutations, toldAs, type WaitingReview, type Waits,
  withEarlierDecisions, wordOfTheEvidenceReview, wordOwed,
} from "./reviews.ts";
import {
  type EndOfShellCall, FAILING_COMMAND, headState, type HeadState, isPassedOrReleasedOver, type MadeTestRun, type NamedTestRun, resultOf, showsAFailure, testRunAt, testRunEvidence,
} from "./test-runs.ts";
import type { Criterion, CriterionState, EvidenceName, Resolution, Severity, TestTier } from "./types.ts";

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

export const evidenceFileIsThere = refuses({
  name: "evidence-file-is-there",
  decides: "Evidence names a file that is there and can be read.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ path, is }: EvidenceFile): { readonly file: string } | null => (is === "absent" ? { file: path } : null),
});

export const evidenceFileIsNoLink = refuses({
  name: "evidence-file-is-no-link",
  decides: "Evidence names a file and no link, for what a link points at can change after the evidence was recorded.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ path, is }: EvidenceFile): { readonly file: string } | null => (is === "link" ? { file: path } : null),
});

export const evidenceFileStandsInARecordFolder = refuses({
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

export const workingBranchHasACommit = refuses({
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
  /** The commit it was made at, as it is written where it is none of this repository. Null where it names none. */
  readonly commit: string | null;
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

export const evidenceIsOfTheWorkingBranch = refuses({
  name: "evidence-is-of-the-working-branch",
  decides: "A walk and a measurement count only where the commit they name is one of the working branch.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ of, file, commit, head, between }: GivenEvidence): CommitFacts | null =>
    of !== "task" && commit !== null && between === "another-branch" ? { file, commit, head } : null,
});

export const evidenceOfATaskIsAFileItNames = refuses({
  name: "evidence-of-a-task-is-a-file-it-names",
  decides: "A task is shown by a file that its own row in the plan names, as its artifact or among its files: of any other nobody could say which task's tests have to have passed.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, tasks }: { readonly file: string; /** Those that name it. */ readonly tasks: readonly TaskId[] }): { readonly file: string } | null => (tasks.length === 0 ? { file } : null),
});

/** A walk is recorded at its own commit, so it is not asked here. With the principal's yes the evidence is recorded as made at the head. */
export const evidenceIsOfTheCommitItIsGivenFor = refuses({
  name: "evidence-is-of-the-commit-it-is-given-for",
  decides: "Evidence proves only the commit it was made at: a task's is made at the head of the working branch, and a measurement there or where no code has changed since.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, file, commit, head, between }: GivenEvidence): CommitFacts | null =>
    of === "walk" || commit === head || (of === "criterion" && commit !== null && between === "no-code") ? null : { file, commit: commit ?? "", head },
});

export const evidenceIsOfCommittedWork = refuses({
  name: "evidence-is-of-committed-work",
  decides: "A run over changes that were not committed is no evidence of any commit.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, uncommitted }: Pick<GivenEvidence, "file" | "uncommitted">): { readonly file: string } | null => (uncommitted ? { file } : null),
});

/** What a measurement and a walk came to stands in their own pages, criterion by criterion, and is decided there. */
export const evidenceSaysThatItPassed = refuses({
  name: "evidence-says-that-it-passed",
  decides: "A task is shown by a run that says it passed; one that failed, or that does not say how it ended, shows nothing.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, file, passed }: GivenEvidence): { readonly file: string; readonly ended: "failed" | "not-told" } | null =>
    of !== "task" || passed === true ? null : { file, ended: passed === null ? "not-told" : "failed" },
});

/** A log that is given for the full test run of a commit. */
export interface LogOfARun {
  readonly file: string;
  /** The commit it says it began at. Null where it names none. */
  readonly commit: string | null;
  /** The commit the full test run was made at, as the harness's report of it stands. */
  readonly ran: Id<"commit">;
  readonly passed: boolean;
}
/** That a run passed is told by the harness alone, so its log need not name a commit. What failed is known from the log and from nothing else. */
export const logIsOfTheFullTestRun = refuses({
  name: "log-is-of-the-full-test-run",
  decides: "A log is given for the full test run it was written by: one that names another commit is the log of another run, and would hide what failed in this one.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, commit, ran, passed }: LogOfARun): { readonly file: string; readonly commit: string; readonly ran: string } | null =>
    commit === ran || (commit === null && passed) ? null : { file, commit: commit ?? "", ran },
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

export const earlierFailureFollowsAFullTestRun = refuses({
  name: "earlier-failure-follows-a-full-test-run",
  decides: "A test is recorded as failing since before the run began only after a full test run in which it failed, at the commit of that run.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ test, fullTestRun }: EarlierFailure): { readonly test: string } | null => (fullTestRun === null ? { test } : null),
});

export const earlierFailureFailedInTheFullTestRun = refuses({
  name: "earlier-failure-failed-in-the-full-test-run",
  decides: "Only a test that failed in the latest full test run can be a failure from before the run began.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ test, fullTestRun }: EarlierFailure): { readonly test: string; readonly commit: string; readonly failed: readonly string[] } | null =>
    fullTestRun === null || fullTestRun.failed.includes(test) ? null : { test, commit: fullTestRun.commit, failed: fullTestRun.failed },
});

export const commitTheRunBeganFromIsKnown = refuses({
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

export const earlierFailureWasThereAtTheStart = refuses({
  name: "earlier-failure-was-there-at-the-start",
  decides: "A test that was not there when the run began fails by the run's own work.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ test, base, found }: TestAtTheStart): { readonly test: string; readonly base: string } | null => (found === "no-such-test" ? { test, base } : null),
});

export const earlierFailureFailedAtTheStart = refuses({
  name: "earlier-failure-failed-at-the-start",
  decides: "A test failed before the run began only where it was run at the commit the run began from and failed there; one that passes there was broken since.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ test, base, found }: TestAtTheStart): { readonly test: string; readonly base: string; readonly found: "not-run" | "passed" } | null =>
    found === "not-run" || found === "passed" ? { test, base, found } : null,
});

// ---- a criterion, its test and its state

export const criterionIsOfTheRequirements = refuses({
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

export const criterionStandsRefutedUntilAnswered = refuses({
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

export const reasonIsGiven = refuses({
  name: "reason-is-given",
  decides: "A criterion is waived, and the test it names corrected, only with the reason.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ what, criterion, reason }: Reasoned): { readonly what: Reasoned["what"]; readonly criterion: string } | null => (isBlank(reason) ? { what, criterion } : null),
});

/** A record of what was measured for one criterion, as it was read. */
export interface Measurement {
  readonly file: string;
  readonly criterion: Criterion;
  /** Its lines that begin with one of the five names, in their order. What a line says has no blanks about it. */
  readonly lines: readonly MeasurementSays[];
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
export const measurementShowsItsCriterion = refuses({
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

export const correctedCriterionNamesATest = refuses({
  name: "corrected-criterion-names-a-test",
  decides: "Only a criterion that is shown by a test has a test to correct: one that a person looks at or that is measured is shown as the design says.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ criterion }: TestCorrection): { readonly criterion: string; readonly tier: TestTier } | null =>
    criterion.test === null || BY_NO_TEST.has(criterion.tier) ? { criterion: criterion.id, tier: criterion.tier } : null,
});

export const correctionNamesATest = refuses({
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
export const correctionNamesAnotherTest = refuses({
  name: "correction-names-another-test",
  decides: "A correction names another test than the one the criterion has.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ criterion, to, corrected }: TestCorrection): { readonly criterion: string; readonly file: string; readonly title: string } | null =>
    criterion.test !== null && !corrected && isSameTest(criterion.test, to) ? { criterion: criterion.id, file: to.file, title: to.title } : null,
});

export const correctedTestIsAtTheWorkingHead = refuses({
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

export const walkRecordHasItsForm = refuses({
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
      if (criterionResultIn(result) === null) return fault("no-result", `${criterion}: ${result}`);
      seen.add(criterion);
    }
    if (seen.size === 0) return fault("no-row");
    const last = page.wholes.at(-1) ?? "";
    if (isBlank(last)) return fault("no-whole-result");
    if (page.wholes.length > page.tables) return fault("more-results-than-tables", String(page.wholes.length));
    return criterionResultIn(last) === null ? fault("no-result", last) : null;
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

export const walkKeepsWhatItShowed = refuses({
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

export const cutTestNamesWhatTakesItsPlace = refuses({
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

export const testThatTakesItsPlaceWasSeenToFail = refuses({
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

export const resultOfATestRun = chooses({
  name: "result-of-a-test-run",
  decides: "A test run passed only where the harness reports a completed call in the foreground, and failed only where the command ended by itself with a failing exit code. Any other report is of no result.",
  appliesTo: "tool-call-ended",
  decide: (end: EndOfShellCall) => resultOf(end),
});

export const callThatShowsAFailure = chooses({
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

export const testRunRanToItsEnd = tells({
  name: "test-run-ran-to-its-end",
  decides: "A test run that was not reported to end by itself in the foreground is evidence of nothing.",
  appliesTo: "tool-call-ended",
  decide: (made: MadeTestRun): { readonly commit: string } | null => {
    const evidence = testRunEvidence(made.run, made.shown);
    return evidence.shows === "nothing" && evidence.why === "not-reported" ? { commit: madeAt(made) } : null;
  },
});

export const testRunIsOfCommittedCode = tells({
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

export const passingTestRunNeedsAShownFailure = tells({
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

/** A failure is gone over by the principal's direction, which `state` holds, so there is no override beside it. */
export const headPassesItsFullTestRun = refuses({
  name: "head-passes-its-full-test-run",
  decides: "A version is released only where a full test run passed at its commit, or at an earlier one of the branch since which no code was changed, or where the principal releases over the failure.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ head, state }: TestedHead): HeadFacts | null => {
    if (isPassedOrReleasedOver(state.is)) return null;
    return { head, why: state.is, ran: "run" in state ? state.run.commit : "", changed: state.is === "changed-since" ? state.changed : "" };
  },
});

// ---- the page of a review

/** A page that is given as a review, and what its reviewer was asked. */
export interface GivenReview {
  readonly page: ReviewAsRead;
  readonly asked: AskedReview;
}
type PageFacts<Why extends string> = { readonly file: string; readonly fault: Why; readonly of: string; readonly says: string; readonly against: string };
const pageFacts = <Why extends string>({ file }: ReviewAsRead, found: Fault<Why> | null): PageFacts<Why> | null => (found === null ? null : { file, ...found });

export const reviewRecordSaysWhatItRead = refuses({
  name: "review-record-says-what-it-read",
  decides: "The record of a review says which commits were read, by which question, in which scope and with what result, each once, and a later reading starts where the one before it ended.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ page, asked }: GivenReview) => pageFacts(page, headFault(page, asked)),
});

export const structureReviewAnswersEveryCheck = refuses({
  name: "structure-review-answers-every-check",
  decides: "A structure review answers every check of its page and every call its brief lists, each with the reason.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ page, asked }: GivenReview): { readonly file: string; readonly checks: readonly string[]; readonly calls: readonly string[] } | null => {
    const open = unanswered(page, asked);
    return open.checks.length === 0 && open.calls.length === 0 ? null : { file: page.file, ...open };
  },
});

export const reviewCauseIsToldWhole = refuses({
  name: "review-cause-is-told-whole",
  decides: "A review that rates causes counts them, and tells of each its severity, its reach, where it is seen, who meets it, whether an agent could do it by mistake and what goes wrong for a person.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ page, asked }: GivenReview) => pageFacts(page, asked.rates ? causeFault(page) : null),
});

export const reviewResultFollowsFromWhatItFound = refuses({
  name: "review-result-follows-from-what-it-found",
  decides: "The result of a review is the one its own checks and causes give: one that rates causes flags where it found any and passes where it found none.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ page, asked }: GivenReview) => pageFacts(page, resultFault(page, asked)),
});

export const refutedCriterionHasItsCause = refuses({
  name: "refuted-criterion-has-its-cause",
  decides: "An evidence review that says a criterion is refuted names the cause that shows it, for a criterion is met again only when its cause is fixed.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ page, asked }: GivenReview): { readonly file: string; readonly criteria: readonly string[] } | null => {
    const criteria = refutedByNoCause(page, asked);
    return criteria.length === 0 ? null : { file: page.file, criteria };
  },
});

// ---- recording a review

export const evidenceReviewFollowsTheWalk = refuses({
  name: "evidence-review-follows-the-walk",
  decides: "The evidence of a run is reviewed after its walks, so each walk the plan asks for is recorded first.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ question, walksOwed }: { readonly question: ReviewQuestion; readonly walksOwed: readonly TaskId[] }): { readonly walks: readonly string[] } | null =>
    question === "evidence" && walksOwed.length > 0 ? { walks: walksOwed } : null,
});

/** The agent a review is given for, by everything the lists and the record hold of an agent of that name. */
export interface ReviewersOfARecord {
  readonly question: ReviewQuestion;
  readonly reviewer: string;
  readonly known: readonly {
    readonly role: Role | null;
    readonly questions: readonly ReviewQuestion[];
    /** Whether the harness reported its start. */
    readonly started: boolean;
  }[];
}
/** The roles whose agents review. */
const REVIEWERS: ReadonlySet<Role | null> = new Set<Role>(["auditor", "critic"]);

export const reviewIsOfTheAgentDealtIt = refuses({
  name: "review-is-of-the-agent-dealt-it",
  decides: "A review is recorded for a reviewer that was started and was dealt its question, and never for an agent that writes.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ question, reviewer, known }: ReviewersOfARecord): {
    readonly question: string; readonly reviewer: string; readonly fault: "unknown" | "no-reviewer" | "other-question" | "never-started"; readonly role: string;
  } | null => {
    const facts = { question, reviewer };
    if (known.length === 0) return { ...facts, fault: "unknown", role: "" };
    const other = known.find(({ role }) => !REVIEWERS.has(role));
    if (other !== undefined) return { ...facts, fault: "no-reviewer", role: other.role ?? "" };
    const dealt = known.filter(({ questions }) => questions.includes(question));
    if (dealt.length === 0) return { ...facts, fault: "other-question", role: "" };
    return dealt.some(({ started }) => started) ? null : { ...facts, fault: "never-started", role: "" };
  },
});

/** The record of a review and the files reviewers were told to write. Every path is whole and with its links followed, so one file has one path. */
export interface RecordOfAReviewer {
  readonly file: string;
  readonly reviewer: string;
  readonly task: TaskId | null;
  /** The files its task and its brief name. */
  readonly named: readonly string[];
  /** The agents now at work in a living session, with the files named to each. */
  readonly others: readonly { readonly reviewer: string; readonly task: TaskId | null; readonly named: readonly string[] }[];
}
/** A later reading is written beside the first, under its name with a number from 2 on. */
function isLaterReading(file: string, first: string): boolean {
  const [, name, number] = /^(.+)-([1-9]\d*)\.md$/.exec(file) ?? [];
  return name !== undefined && Number(number) >= 2 && `${name}.md` === first;
}

export const reviewRecordIsItsReviewersOwn = refuses({
  name: "review-record-is-its-reviewers-own",
  decides: "A review is recorded from the file its reviewer was told to write, or from a later reading beside it.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, reviewer, named }: RecordOfAReviewer): { readonly file: string; readonly reviewer: string; readonly named: readonly string[] } | null =>
    named.some((one) => one === file || isLaterReading(file, one)) ? null : { file, reviewer, named },
});

export const reviewRecordIsOneReviewers = refuses({
  name: "review-record-is-one-reviewers",
  decides: "No two reviewers write one record: a file that another agent at work was told to write is not recorded as this one's review.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, reviewer, task, others }: RecordOfAReviewer): { readonly file: string; readonly other: string } | null => {
    const other = others.find((one) => one.reviewer !== reviewer && (task === null || one.task !== task) && one.named.includes(file));
    return other === undefined ? null : { file, other: other.reviewer };
  },
});

/** The range a review read, as git knows it. */
export interface ReviewedRange {
  readonly file: string;
  readonly question: ReviewQuestion;
  readonly scope: ReviewScope;
  readonly from: WrittenCommit;
  readonly to: WrittenCommit;
  /** Whether the head of the working branch holds the last commit read. */
  readonly onTheBranch: boolean;
  /** Whether the last commit read holds the first. */
  readonly ofOneHistory: boolean;
  readonly head: Id<"commit">;
  /** The commit the run began from: as the plan writes it, and the commit that is. */
  readonly base: { readonly written: string | null; readonly commit: Id<"commit"> | null };
  /** The last commit of the newest reading of the question, or the commit of a later waiver. Null where there is neither: the run's start stands for it then. */
  readonly readTo: { readonly is: "review" | "waiver"; readonly commit: Id<"commit"> } | null;
  /** Whether what was read starts at that commit, or before it. */
  readonly startsInTime: boolean;
  /** Whether it starts where the run began, or before that. */
  readonly startsAtTheBase: boolean;
}

export const reviewReadsTheWorkingBranch = refuses({
  name: "review-reads-the-working-branch",
  decides: "A review reads a range of commits of the working branch: both ends are commits, the branch holds the last and the last holds the first.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: ["head"],
  decide: ({ file, from, to, onTheBranch, ofOneHistory, head }: ReviewedRange): {
    readonly file: string; readonly commit: string; readonly fault: "end-unknown" | "end-elsewhere" | "start-unknown" | "start-elsewhere"; readonly head: string;
  } | null => {
    if (to.commit === null) return { file, commit: to.written, fault: "end-unknown", head };
    if (!onTheBranch) return { file, commit: to.commit, fault: "end-elsewhere", head };
    if (from.commit === null) return { file, commit: from.written, fault: "start-unknown", head };
    return ofOneHistory ? null : { file, commit: from.commit, fault: "start-elsewhere", head };
  },
});

export const reviewsStartFromAKnownCommit = refuses({
  name: "reviews-start-from-a-known-commit",
  decides: "The first review of a question, and every review of the whole, is held against the commit the plan says the run began from, which is a commit of this repository.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, question, scope, readTo, base }: ReviewedRange): { readonly file: string; readonly question: string; readonly scope: ReviewScope; readonly written: string } | null =>
    base.commit === null && (readTo === null || scope === "whole") ? { file, question, scope, written: base.written ?? "" } : null,
});

export const reviewLeavesNothingUnread = refuses({
  name: "review-leaves-nothing-unread",
  decides: "A review starts where the last one of its question ended, where the principal last waived the question, or where the run began, or before that, so that nothing between is read by nobody.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, question, from, to, readTo, base, startsInTime }: ReviewedRange): {
    readonly file: string; readonly question: string; readonly from: string; readonly to: string; readonly since: "review" | "waiver" | "start"; readonly commit: string;
  } | null => {
    const since = readTo ?? (base.commit === null ? null : { is: "start" as const, commit: base.commit });
    return since === null || startsInTime ? null : { file, question, from: from.commit ?? from.written, to: to.commit ?? to.written, since: since.is, commit: since.commit };
  },
});

export const wholeReviewReadsFromTheStart = refuses({
  name: "whole-review-reads-from-the-start",
  decides: "A review that says it read the whole starts where the run began, or before that.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, scope, from, base, startsAtTheBase }: ReviewedRange): { readonly file: string; readonly from: string; readonly base: string } | null =>
    scope !== "whole" || base.commit === null || startsAtTheBase ? null : { file, from: from.commit ?? from.written, base: base.commit },
});

/** A page that is recorded, where the record already names its file. */
export interface ReviewRecordedAgain {
  readonly file: string;
  readonly from: WrittenCommit;
  readonly to: Id<"commit">;
  /** The commit the file was last recorded for. Null where it was not. */
  readonly recordedFor: Id<"commit"> | null;
  /** Whether something was decided of one of its causes. */
  readonly decided: boolean;
}

/** What was decided names a cause by the file's digest and its number, so a page that changes under a decision would change what was decided. */
export const reviewGoesOnWhereItEnded = refuses({
  name: "review-goes-on-where-it-ended",
  decides: "A review that is recorded already is recorded again only for a later reading that starts where it ended, and no more for the same commit once one of its causes was decided.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ file, from, to, recordedFor, decided }: ReviewRecordedAgain): {
    readonly file: string; readonly fault: "starts-elsewhere" | "decided-already"; readonly recorded: string; readonly from: string; readonly to: string;
  } | null => {
    const facts = { file, recorded: recordedFor ?? "", from: from.commit ?? from.written, to };
    if (recordedFor !== null && recordedFor !== to) return from.commit === recordedFor ? null : { ...facts, fault: "starts-elsewhere" };
    return decided ? { ...facts, fault: "decided-already" } : null;
  },
});

export const questionIsReadInFullTwice = refuses({
  name: "question-is-read-in-full-twice",
  decides: "A question is read in full twice, and after that over its fixes alone. Each pass the principal grants admits one more full reading.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ question, file, earlier, reading, granted }: {
    readonly question: ReviewQuestion; readonly file: string; readonly granted: number;
    readonly earlier: readonly Pick<Reading, "from" | "commit">[]; readonly reading: Pick<Reading, "from" | "commit">;
  }): { readonly question: string; readonly file: string; readonly made: number; readonly atMost: number } | null => {
    const full = fullReadings(earlier, reading, granted);
    return full === null || full.made <= full.atMost ? null : { question, file, ...full };
  },
});

// ---- a cause and what is decided of it

export const causeIsOfARecordedReview = refuses({
  name: "cause-is-of-a-recorded-review",
  decides: "What is decided of a cause names one that a recorded review holds. A criterion stands in its place only where a review refuted it and named no cause.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, named, recorded, held, laterReading, refuted }: {
    readonly file: string;
    /** The number of the cause, or the criterion. */
    readonly named: number | string;
    /** Whether the record names the file, with the digest it has. */
    readonly recorded: boolean;
    readonly held: readonly number[];
    /** Whether the page holds a later reading that is not recorded. */
    readonly laterReading: boolean;
    /** The criteria the review refutes that still stand refuted, each with the cause that shows it. */
    readonly refuted: readonly { readonly criterion: string; readonly cause: number | null }[];
  }): { readonly file: string; readonly named: string; readonly fault: "not-recorded" | "no-such-cause" | "later-reading" | "not-refuted" | "has-a-cause"; readonly held: readonly string[] } | null => {
    const facts = { file, named: String(named), held: held.map(String) };
    if (!recorded) return { ...facts, fault: "not-recorded" };
    if (typeof named === "number") return held.includes(named) ? null : { ...facts, fault: laterReading ? "later-reading" : "no-such-cause" };
    const refutation = refuted.find(({ criterion }) => criterion === named);
    if (refutation === undefined) return { ...facts, fault: "not-refuted" };
    return refutation.cause === null ? null : { ...facts, fault: "has-a-cause", held: [String(refutation.cause)] };
  },
});

/** What is to be decided of a cause, and by whom. */
export interface CauseDecision {
  readonly reading: Pick<Reading, "file">;
  readonly cause: RecordedCause;
  readonly by: "orchestrator" | "principal";
  readonly to: Resolution["resolution"];
}
type KeptForThePrincipal = {
  readonly cause: string;
  readonly fault: "asked" | "decided" | "gravest" | "by-mistake" | "refutes";
  /** The decision that asks it, the principal's own decision, or the criteria it refutes. */
  readonly of: readonly string[];
};

/** A cause that is fixed harms nobody, so the orchestrator may always have one fixed that the principal has not taken up. */
export const causeIsTheOrchestratorsToDecide = refuses({
  name: "cause-is-the-orchestrators-to-decide",
  decides: "The principal alone decides a cause they were asked about or decided already, and alone leaves one unfixed that is of the gravest severity, that an agent could do by mistake, or that refutes a criterion.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ reading, cause, by, to }: CauseDecision): KeptForThePrincipal | null => {
    const kept = (fault: KeptForThePrincipal["fault"], of: readonly string[] = []): KeptForThePrincipal => ({ cause: causeName(reading, cause), fault, of });
    if (cause.asked !== null) return kept("asked", [cause.asked]);
    if (by === "principal") return null;
    if (cause.resolution !== null && isThePrincipals(cause)) return kept("decided", [cause.resolution.resolution]);
    if (to === "fix") return null;
    if (cause.severity === "S1") return kept("gravest");
    if (cause.byMistake) return kept("by-mistake");
    return cause.refutes.length > 0 ? kept("refutes", cause.refutes) : null;
  },
});

export const refutedCriterionIsThePrincipalsToGiveUp = refuses({
  name: "refuted-criterion-is-the-principals-to-give-up",
  decides: "A criterion that a review refuted without a cause has nothing to fix, so all that can be decided of it is that it ships not met, and the principal decides that.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ file, criterion, by, to }: Pick<CauseDecision, "by" | "to"> & { readonly file: string; readonly criterion: string }): { readonly file: string; readonly criterion: string } | null =>
    by === "principal" && to === "defer" ? null : { file, criterion },
});

/** What is written down for a review, and the words that go with it. */
export interface WordsOfAReview {
  readonly what: "waiver" | "decision" | "sentence" | "diagnosis";
  /** The question or the cause it is for. */
  readonly of: string;
  readonly words: string;
}
export const reviewAnswerHasItsWords = refuses({
  name: "review-answer-has-its-words",
  decides: "A review is waived and a cause decided only with the reason, a known limit is told in a sentence, and a diagnosis says why the last fixes missed.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ what, of, words }: WordsOfAReview): { readonly what: WordsOfAReview["what"]; readonly of: string } | null => (isBlank(words) ? { what, of } : null),
});

/** A task that is linked to a cause by hand. */
export interface CauseLink {
  readonly reading: Pick<Reading, "file">;
  readonly cause: Pick<RecordedCause, "cause">;
  readonly task: TaskId;
  /** The tasks of the plan. */
  readonly tasks: readonly TaskId[];
  /** The landing that settled the cause by itself. Null where none did. */
  readonly settledBy: { readonly task: TaskId; readonly commit: Id<"commit"> } | null;
}
export const linkedTaskIsOfThePlan = refuses({
  name: "linked-task-is-of-the-plan",
  decides: "A cause is fixed only by a task of the plan.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ reading, cause, task, tasks }: CauseLink): { readonly cause: string; readonly task: string } | null =>
    tasks.includes(task) ? null : { cause: causeName(reading, cause), task },
});

export const landedFixIsTakenBackWithAReason = refuses({
  name: "landed-fix-is-taken-back-with-a-reason",
  decides: "A cause that the landing of its task settled is opened again only by a decision with its reason, and by no link and no sentence.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ reading, cause, settledBy }: Pick<CauseLink, "reading" | "cause" | "settledBy">): { readonly cause: string; readonly task: string; readonly commit: string } | null =>
    settledBy === null ? null : { cause: causeName(reading, cause), ...settledBy },
});

/** A release tells its readers of a cause it leaves as it is, so a cause that is to be fixed has no place to be told in. */
export const knownLimitIsOfACauseLeftUnfixed = refuses({
  name: "known-limit-is-of-a-cause-left-unfixed",
  decides: "A sentence for the known limits is given only for a cause that may be released as it is, and for none that is fixed, has its task, or is to be fixed by the principal's direction.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ reading, cause, state }: Pick<StandingCause, "cause" | "state"> & { readonly reading: Pick<Reading, "file"> }): {
    readonly cause: string; readonly fault: "has-its-task" | "the-principal-has-it-fixed" | "fixed";
  } | null => {
    const facts = { cause: causeName(reading, cause) };
    if (cause.resolution?.resolution === "fix" && cause.resolution.task !== null) return { ...facts, fault: "has-its-task" };
    if (cause.resolution?.resolution === "fix" && isThePrincipals(cause)) return { ...facts, fault: "the-principal-has-it-fixed" };
    return state === "fixed" && cause.refutes.length === 0 ? { ...facts, fault: "fixed" } : null;
  },
});

/** One part of what a fix costs at the least, as it was last measured. */
export interface FixCost {
  readonly part: "landing-check" | "full-test-run" | "review";
  /** Null where it was not measured yet, or could not be read. */
  readonly seconds: number | null;
  /** Whether another task already owes it, so that this fix adds nothing. */
  readonly owed: boolean;
}
export const principalsDecisionOnACauseIsAsked = asks({
  name: "principals-decision-on-a-cause-is-asked",
  decides: "What the principal decides of a cause is recorded only on their yes to that very decision, each time.",
  appliesTo: "tool",
  decide: ({ reading, cause, by, to, costs }: CauseDecision & { readonly costs: readonly FixCost[] }): {
    readonly cause: string; readonly severity: Severity; readonly sentence: string; readonly to: Resolution["resolution"]; readonly refutes: readonly string[];
    /** At the least, in seconds, over the parts that were measured. */
    readonly seconds: number;
    readonly notMeasured: readonly FixCost["part"][];
    readonly owedAlready: readonly FixCost["part"][];
  } | null => by !== "principal" ? null : {
    cause: causeName(reading, cause), severity: cause.severity, sentence: toldAs(cause), to, refutes: cause.refutes,
    seconds: costs.reduce((sum, { seconds }) => sum + (seconds ?? 0), 0),
    notMeasured: costs.filter(({ seconds }) => seconds === null).map(({ part }) => part),
    owedAlready: costs.filter(({ owed }) => owed).map(({ part }) => part),
  },
});

// ---- waiving a question, and going round it

/** A question that is to be waived, where it stands and the causes that still count. */
export interface WaivedQuestion {
  readonly question: ReviewQuestion;
  readonly state: QuestionState;
  readonly causes: readonly StandingCause[];
}
const namesOf = (causes: readonly StandingCause[], ...states: readonly StandingCause["state"][]): readonly string[] =>
  causes.filter(({ state, waived }) => !waived && states.includes(state)).map(({ reading, cause }) => causeName(reading, cause));

export const failedReviewIsReleasedOverByADecision = refuses({
  name: "failed-review-is-released-over-by-a-decision",
  decides: "A question whose review found something that is to be fixed is not waived. The principal releases over it, by a decision that shows them what was found.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ question, state, causes }: WaivedQuestion): { readonly question: string; readonly file: string; readonly causes: readonly string[] } | null =>
    state.is === "failing" && state.waits === "fix" ? { question, file: state.by.file, causes: namesOf(causes, "to-fix") } : null,
});

export const waiverSaysWhatItLetsGo = refuses({
  name: "waiver-says-what-it-lets-go",
  decides: "A question is waived only once each cause its reviews found is decided, for until then nobody can say what the waiver lets go.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ question, state, causes }: WaivedQuestion): { readonly question: string; readonly causes: readonly string[] } | null =>
    state.is === "failing" && (state.waits === "decision" || state.waits === "ruling") ? { question, causes: namesOf(causes, "undecided", "asked") } : null,
});

export const diagnosisAnswersARepeatedFailure = refuses({
  name: "diagnosis-answers-a-repeated-failure",
  decides: "A diagnosis is recorded where a question failed again after its fixes, and while the question has a pass left. Past the last one the principal is asked, and a question they waived owes none.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: (loop: ReviewLoop): {
    readonly question: string; readonly fault: "no-repeated-failure" | "waived" | "passes-spent" | "passes-full"; readonly file: string; readonly made: number; readonly atMost: number;
  } | null => {
    const facts = { question: loop.question, file: loop.again?.reading.file ?? "", made: loop.diagnoses, atMost: loop.atMost };
    if (loop.again === null) return { ...facts, fault: "no-repeated-failure" };
    if (passesAreSpent(loop)) return { ...facts, fault: loop.waived ? "waived" : "passes-spent" };
    return loop.diagnoses >= loop.atMost ? { ...facts, fault: "passes-full" } : null;
  },
});

export const reviewWaitsOn = tells({
  name: "review-waits-on",
  decides: "A question whose review has not passed waits on one thing at a time, which its causes, their tasks and its readings give, and the agent is told which.",
  appliesTo: "tool",
  decide: (waiting: WaitingReview & { readonly state: QuestionState }): { readonly question: string; readonly next: NextForAReview["next"]; readonly of: readonly string[] } | null =>
    waiting.state.is === "covered" ? null : { question: waiting.question, ...nextForAReview(waiting) },
});

// ---- what holds a release

/** A question of the reviews, at the version that is to be released. What the principal releases over is their waiver of it, which the state holds. */
export interface ReleasedQuestion extends WaivedQuestion {
  readonly head: Id<"commit">;
}

export const releaseHoldsNothingUnread = refuses({
  name: "release-holds-nothing-unread",
  decides: "A version is released only where each question the plan asks for was read up to it, or waived by the principal.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ question, state, head }: ReleasedQuestion): { readonly question: string; readonly after: string; readonly head: string } | null => {
    if (state.is === "not-read") return { question, after: "", head };
    return state.is === "not-covered" && state.owes === "reading" ? { question, after: state.after, head } : null;
  },
});

export const releaseFollowsNoFailedReview = refuses({
  name: "release-follows-no-failed-review",
  decides: "No version is released while a question's review stands failed: its causes are decided and fixed and a later reading passes, or the principal releases over it by a decision.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ question, state, causes }: ReleasedQuestion): { readonly question: string; readonly file: string; readonly waits: Waits; readonly found: readonly string[] } | null => {
    if (state.is !== "failing") return null;
    const { by, waits } = state;
    // What is to be fixed is told as a person would meet it, and a cause that two readings found is told once.
    const found = waits === "fix"
      ? [...new Set(causes.filter((one) => one.state === "to-fix" && !one.waived).map(({ cause }) => toldAs(cause)))]
      : waits === "confirming-reading" ? [] : namesOf(causes, waits === "decision" ? "undecided" : "asked");
    return { question, file: by.file, waits, found };
  },
});

/** A later reading that is clean decides nothing of an earlier cause and fixes none. What a failed review says of its own causes is not said again. */
export const releaseLeavesNoCauseOpen = refuses({
  name: "release-leaves-no-cause-open",
  decides: "No version is released while a cause a review found is not decided, waits on the principal, or is to be fixed and has no landed fix, whatever a later reading of its question came to.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ question, state, causes }: ReleasedQuestion): { readonly question: string; readonly undecided: readonly string[]; readonly asked: readonly string[]; readonly toFix: readonly string[] } | null => {
    const said = state.is === "failing" ? state.waits : null;
    const open = {
      undecided: said === "decision" ? [] : namesOf(causes, "undecided"),
      asked: said === "ruling" ? [] : namesOf(causes, "asked"),
      toFix: said === "fix" ? [] : namesOf(causes, "to-fix"),
    };
    return open.undecided.length + open.asked.length + open.toFix.length === 0 ? null : { question, ...open };
  },
});

// ---- what a review comes to

const questionsOfTheReviews = chooses({
  name: "questions-of-the-reviews",
  decides: "Three questions are asked of the work. At double rigor the evidence is read by an auditor and the code by a critic, at single rigor all by a critic. Where the scale asks for it the code is read as a whole too.",
  appliesTo: "tool",
  decide: dealtQuestions,
});

const stateOfACause = chooses({
  name: "state-of-a-cause",
  decides: "A cause is fixed once its fix has landed after the reading, asked while a decision puts it to the principal, and otherwise what was last decided of it. The orchestrator's decision ends when the cause changes, the principal's does not.",
  appliesTo: "tool",
  decide: ({ cause, commit, branch }: { readonly cause: RecordedCause; readonly commit: Id<"commit">; readonly branch: Branch }) => causeState(cause, commit, branch),
});

const decisionOnACauseSaidAgain = chooses({
  name: "decision-on-a-cause-said-again",
  decides: "A cause that a later reading says again keeps what was decided of it, until it is decided anew, and a question to the principal about one of them is about each.",
  appliesTo: "tool",
  decide: withEarlierDecisions,
});

const resultOfAReview = chooses({
  name: "result-of-a-review",
  decides: "A review failed while one of its causes is to be fixed, is undecided while one is, and otherwise stands as a flag. One that found no cause keeps the result it gave.",
  appliesTo: "tool",
  decide: (reading: Pick<Reading, "result" | "causes">) => resultNow(reading),
});

const stateOfAReviewQuestion = chooses({
  name: "state-of-a-review-question",
  decides: "The newest reading or waiver of a question decides where it stands. A passing reading answers a failed one only where it read the fixes, and what is committed afterwards is covered only where it needs no reading.",
  appliesTo: "tool",
  decide: questionState,
});

const causesThatStand = chooses({
  name: "causes-that-stand",
  decides: "Every cause of the newest reading of a scope counts, and of an earlier one each that was not said again, fixed, waived or given up as a known limit.",
  appliesTo: "tool",
  decide: standingCauses,
});

const refutationsThatStand = chooses({
  name: "refutations-that-stand",
  decides: "A criterion stays refuted until a later reading, with the fix of each cause that shows it and with code since, answers it. No evidence does, and no decision to leave the cause.",
  appliesTo: "tool",
  decide: ({ readings, branch }: { readonly readings: readonly Reading[]; readonly branch: Branch }) => standingRefutations(readings, branch),
});

const wordOfTheReviewOnACriterion = chooses({
  name: "word-of-the-review-on-a-criterion",
  decides: "Beside the state of a criterion stands what the evidence review says of it at the head: refuted while a refutation is unanswered, and otherwise its newest word. No waiver and no evidence changes that word.",
  appliesTo: "tool",
  decide: ({ criterion, readings, branch, refutes }: {
    readonly criterion: string; readonly readings: readonly Reading[]; readonly branch: Branch; readonly refutes: readonly Refutation[];
  }) => wordOfTheEvidenceReview(criterion, readings, branch, refutes),
});

const wordOwedOnACriterion = chooses({
  name: "word-owed-on-a-criterion",
  decides: "From the reviews on a criterion owes the evidence review's word, and from the release on a word that confirms it, unless the principal waived it or ruled on it. New evidence after a waiver brings the ruling back.",
  appliesTo: "tool",
  decide: wordOwed,
});

const correctionConfirmedByAReview = chooses({
  name: "correction-confirmed-by-a-review",
  decides: "A corrected test may show its criterion once an evidence review found the criterion met and named that very test.",
  appliesTo: "tool",
  decide: confirmsTheTest,
});

export const rules = [
  evidenceFileIsNoLink, evidenceFileIsThere, evidenceFileStandsInARecordFolder, releaseCheckEvidenceComesFromItsRun,
  workingBranchHasACommit, evidenceIsOfTheWorkingBranch, evidenceOfATaskIsAFileItNames, evidenceIsOfTheCommitItIsGivenFor, evidenceIsOfCommittedWork, evidenceSaysThatItPassed, logIsOfTheFullTestRun,
  earlierFailureFollowsAFullTestRun, earlierFailureFailedInTheFullTestRun, commitTheRunBeganFromIsKnown,
  earlierFailureWasThereAtTheStart, earlierFailureFailedAtTheStart,
  criterionIsOfTheRequirements, criterionStandsRefutedUntilAnswered, reasonIsGiven, measurementShowsItsCriterion,
  correctedCriterionNamesATest, correctionNamesATest, correctionNamesAnotherTest, correctedTestIsAtTheWorkingHead,
  testInForceOfACriterion, stateOfACriterion,
  walkRecordHasItsForm, walkKeepsWhatItShowed,
  cutTestNamesWhatTakesItsPlace, testThatTakesItsPlaceWasSeenToFail,
  resultOfATestRun, callThatShowsAFailure, evidenceOfATestRun, testRunOfACommit, stateOfAHead,
  testRunRanToItsEnd, testRunIsOfCommittedCode, passingTestRunNeedsAShownFailure, headPassesItsFullTestRun,
  reviewRecordSaysWhatItRead, structureReviewAnswersEveryCheck, reviewCauseIsToldWhole, reviewResultFollowsFromWhatItFound, refutedCriterionHasItsCause,
  evidenceReviewFollowsTheWalk, reviewIsOfTheAgentDealtIt, reviewRecordIsItsReviewersOwn, reviewRecordIsOneReviewers, reviewReadsTheWorkingBranch,
  reviewsStartFromAKnownCommit, reviewLeavesNothingUnread, wholeReviewReadsFromTheStart, reviewGoesOnWhereItEnded, questionIsReadInFullTwice,
  causeIsOfARecordedReview, causeIsTheOrchestratorsToDecide, refutedCriterionIsThePrincipalsToGiveUp, reviewAnswerHasItsWords, linkedTaskIsOfThePlan,
  landedFixIsTakenBackWithAReason, knownLimitIsOfACauseLeftUnfixed, principalsDecisionOnACauseIsAsked, failedReviewIsReleasedOverByADecision, waiverSaysWhatItLetsGo,
  diagnosisAnswersARepeatedFailure, reviewWaitsOn, releaseHoldsNothingUnread, releaseFollowsNoFailedReview, releaseLeavesNoCauseOpen, questionsOfTheReviews,
  stateOfACause, decisionOnACauseSaidAgain, resultOfAReview, stateOfAReviewQuestion, causesThatStand, refutationsThatStand, wordOfTheReviewOnACriterion, wordOwedOnACriterion,
  correctionConfirmedByAReview,
] as const;
