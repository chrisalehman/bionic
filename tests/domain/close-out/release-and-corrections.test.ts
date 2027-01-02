// A release: its values, what is put to the principal with it, its check, the parts of its entry that bionic writes, its pull request and a
// correction of it. For each rule what it speaks on and what it lets pass, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { commandsOf, readOf } from "../../../payload/ts/core/command-words.ts";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import {
  changesSinceAnApproval, type ChangedFile, type CommitSinceApproval, correctionChangesDocumentsAlone, correctionChangesTheEntry, correctionFollowsAnApprovedRelease, correctionRules, correctionStaysInItsEntry,
} from "../../../payload/ts/domain/close-out/correction.ts";
import {
  branchCanTakeAPart, branchOfAPart, listOfChangesRules, partHasItsEntry, partIsWrittenForItsTask, partNeedsNoWriting, partOfAnEntry, type PartToWrite, type PlacedBranch, reviewsPartFollowsTheApproval, reviewsToldWithARelease, type ToldReview,
} from "../../../payload/ts/domain/close-out/list-of-changes.ts";
import {
  factsOfThePullRequest, pullRequestCountsWhatTheRunShows, type PullRequestFacts, pullRequestHasATitle, pullRequestPageIsWhole, pullRequestRules, requestPageIn, requestTemplateIn, templateHasItsSections, textOfThePullRequest, type ToldSection,
} from "../../../payload/ts/domain/close-out/pull-request.ts";
import {
  type CheckedRange, commandOfTheReleaseCheck, releaseChangesItsOwnCheck, releaseCheckLeavesItsCopy, releaseCheckOfAVersion, releaseCheckPassed, releaseCheckReadsOneCommit, releaseCheckRules, resultOfAReleaseCheck, releaseRangeHoldsCommits, startOfTheReleaseRange,
} from "../../../payload/ts/domain/close-out/release-check.ts";
import {
  askedWithARelease, courseOfARelease, criterionNamesItsRequirement, knownLimitsOfARelease, limitsLetStand, pushCanBeMadeAsTheAccount, recommendationIsOfTheRelease, type RecordedRequest, releaseNamesItsBranches, releaseOfARun,
  type ReleasedApproval, type ReleasedCriterion, type ReleasePage, releaseRules, releaseSaysWhatGoesWrong, versionApproved, versionIsThePlans,
} from "../../../payload/ts/domain/close-out/release.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import type { QuestionState, Reading, RecordedCause, ReviewLink, StandingCause } from "../../../payload/ts/domain/evidence/reviews.ts";
import type { ReleasedQuestion } from "../../../payload/ts/domain/evidence/rules.ts";
import { type CommitsSince, type MadeTestRun, type SaidOfHead, shownFailure, testRunsOf } from "../../../payload/ts/domain/evidence/test-runs.ts";
import type { Approval } from "../../../payload/ts/domain/steps/types.ts";
import type { TestRunEntry } from "../../../payload/ts/formats/records/test-runs.ts";
import { OPENINGS, reviewItems, sectionsOfThePullRequest, wordings } from "../../../payload/ts/messages/rules/close-out.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

// ---- what the cases are made of

const commitOf = (letter: string) => idOf("commit", letter.repeat(40));
const [A, B, C, D] = [commitOf("a"), commitOf("b"), commitOf("c"), commitOf("d")];
type Commit = typeof A;
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;

const CAUSE: RecordedCause = {
  review: idOf("digest", "1".repeat(64)), cause: 1, severity: "S2", reach: "on", resolution: null, title: "the total is not rounded", sentence: "A bill may be a cent too high", byMistake: false,
  files: ["src/bill.ts"], refutes: [], restates: null, decidedOn: null, asked: null, fixes: [], waived: false,
};
const READING: Reading = {
  at: at(10), question: "evidence", commit: B, reviewer: null, file: "/run/T9.md", digest: idOf("digest", "1".repeat(64)), result: "pass", findings: [], causes: [], from: { written: "aaaa", commit: A }, scope: "piece", criterionResults:[],
};
const reading = (other: Partial<Reading> = {}): ReviewLink => ({ is: "reading", reading: { ...READING, ...other } });
type Waiver = Extract<ReviewLink, { readonly is: "waiver" }>;
const waiver = (of = "evidence", commit = B): Waiver => ({ is: "waiver", by: { at: at(30), of, commit, reason: "not this year", direction: PROMPT } });
const standing = (number: number, state: StandingCause["state"], other: Partial<RecordedCause> = {}, waived = false): StandingCause => ({ reading: READING, cause: { ...CAUSE, cause: number, ...other }, state, waived });
const LIMIT = standing(1, "deferred");
const SILENT = standing(2, "deferred", { sentence: " " });

const GIVEN = { at: at(40), of: "release", documents: [], commit: null, early: false, direction: PROMPT } as const;
const approval = (is: Approval["is"], of = "release"): Approval => (is === "absent" ? { is, of } : is === "standing" ? { is, of, given: { ...GIVEN, of } } : { is, of, given: { ...GIVEN, of }, changed: [] });

// ---- what is released

test("release-of-a-run: a release is of the head of its branch, with the causes that were left unfixed", () => {
  tried.add("release-of-a-run");
  const run = { version: "3.0.0", branch: "work", into: "main", head: B, causes: [LIMIT, standing(3, "fixed"), SILENT], approval: approval("absent") };
  expect(releaseOfARun.decide(run)).toEqual({ version: "3.0.0", commit: B, branch: "work", into: "main", knownLimits: [LIMIT.cause, SILENT.cause], approval: approval("absent") });
  for (const missing of ["version", "branch", "into", "head"] as const) expect(releaseOfARun.decide({ ...run, [missing]: null })).toBeNull();
});
test("known-limits-of-a-release: each sentence stands once, in the order of the record, and a cause without one is left out", () => {
  tried.add("known-limits-of-a-release");
  const other = standing(4, "deferred", { sentence: "A page opens slowly" });
  expect(knownLimitsOfARelease.decide([other, LIMIT, standing(5, "deferred"), SILENT, standing(6, "to-fix", { sentence: "It stops" })])).toEqual(["A page opens slowly", "A bill may be a cent too high"]);
});

const asked = (version: string | null, planned: string | null, byHand: string | null = null, approved: string | null = null) => ({ asked: version, planned, byHand, approved });
const PULL = "https://code.invalid/shop/pull/7";
rule(versionIsThePlans, wordings["version-is-the-plans"],
  [
    ["another version than the plan's", asked("3.0.1", "3.0.0"), { asked: "3.0.1", planned: "3.0.0", byHand: false, approved: "" }, ["3.0.1", "Ask for 3.0.0", "nothing was pushed"]],
    ["a call that names none", asked(null, "3.0.0", null, "3.0.0"), { asked: "", planned: "3.0.0", byHand: false, approved: "3.0.0" }, ["names no version", "Ask for 3.0.0"]],
    ["a plan that names none", asked("3.0.0", null), { asked: "3.0.0", planned: "", byHand: false, approved: "" }, ["“release:”"]],
    ["neither naming one, with no pull request opened by hand", asked(null, null), { asked: "", planned: "", byHand: false, approved: "" }, ["“release:”"]],
    ["a version for a pull request opened by hand, where the plan names none", asked("3.0.0", null, PULL), { asked: "3.0.0", planned: "", byHand: true, approved: "" }, ["leave the version out"]],
    ["a version of the plan that is not the one the principal approved", asked("3.1.0", "3.1.0", null, "3.0.0"), { asked: "3.1.0", planned: "3.1.0", byHand: false, approved: "3.0.0" }, ["approved 3.0.0", "names 3.1.0 now", "again"]],
    ["a plan that took its version away after the principal approved it", asked(null, null, PULL, "3.0.0"), { asked: "", planned: "", byHand: true, approved: "3.0.0" }, ["approved 3.0.0", "names no version now"]],
  ],
  [
    ["the plan's version", asked("3.0.0", "3.0.0")], ["the plan's version where that is the approved one", asked("3.0.0", "3.0.0", null, "3.0.0")],
    ["a pull request opened by hand for a plan with no version", asked(null, null, PULL)], ["one opened by hand for the plan's version", asked("3.0.0", "3.0.0", PULL)],
  ]);
rule(releaseNamesItsBranches, wordings["release-names-its-branches"],
  [
    ["a plan with no working branch", { branch: null, into: "main", head: null }, { missing: ["working-branch"], empty: "" }, ["“working-branch:”"]],
    ["a plan with no branch to merge into", { branch: "work", into: null, head: B }, { missing: ["integration-branch"], empty: "" }, ["“integration-branch:”"]],
    ["a plan with neither", { branch: null, into: null, head: null }, { missing: ["working-branch", "integration-branch"], empty: "" }, ["“working-branch:”", "“integration-branch:”"]],
    ["a working branch with no commit", { branch: "work", into: "main", head: null }, { missing: [], empty: "work" }, ["working branch work has no commit"]],
  ],
  [["a plan with both", { branch: "work", into: "main", head: B }]]);
rule(pushCanBeMadeAsTheAccount, wordings["push-can-be-made-as-the-account"],
  [
    ["a named account with an address that takes none", { account: "shop-bot", address: "git@code.invalid:shop/shop.git", takesAnAccount: false }, { account: "shop-bot", address: "git@code.invalid:shop/shop.git" }, ["shop-bot", "git@code.invalid:shop/shop.git", "“host-account:”"]],
    ["such an address with a password in it, which is covered", { account: "shop-bot", address: "ssh://ada:hunter2@code.invalid/shop", takesAnAccount: false }, { account: "shop-bot", address: "ssh://ada:[masked]@code.invalid/shop" }, ["[masked]"]],
  ],
  [["a named account with an address that takes one", { account: "shop-bot", address: "https://code.invalid/shop/shop.git", takesAnAccount: true }], ["no named account, whatever the address", { account: null, address: "git@code.invalid:shop/shop.git", takesAnAccount: false }]]);

describe("course-of-a-release", () => {
  tried.add("course-of-a-release");
  const recorded: RecordedRequest = { address: PULL, commit: B, branch: "work", into: "main" };
  const RELEASED = { commit: B, branch: "work", into: "main", byHand: null, recorded: null, isMerged: false, open: null };
  const course = (other: Partial<Parameters<typeof courseOfARelease.decide>[0]>) => courseOfARelease.decide({ ...RELEASED, ...other });
  const OTHER = "https://code.invalid/shop/pull/8";
  test("is a push and a new request where there is none", () => expect(course({})).toEqual({ is: "push-and-open" }));
  test("is a push to the one that stands open", () => expect(course({ open: OTHER })).toEqual({ is: "push", address: OTHER }));
  test("is a push to the recorded one once the branch has another commit", () => expect(course({ recorded: { ...recorded, commit: A } })).toEqual({ is: "push", address: PULL }));
  test("is a new one where the recorded one is merged", () => expect(course({ recorded: { ...recorded, commit: A }, isMerged: true })).toEqual({ is: "push-and-open" }));
  test("is nothing but the record where this commit is published, merged or not", () => {
    expect(course({ recorded })).toEqual({ is: "record", address: PULL, isNew: false });
    expect(course({ recorded, isMerged: true })).toEqual({ is: "record", address: PULL, isNew: false });
  });
  test("leaves out a recorded one of other branches", () => {
    expect(course({ recorded: { ...recorded, branch: "before" } })).toEqual({ is: "push-and-open" });
    expect(course({ recorded: { ...recorded, into: "next" }, open: OTHER })).toEqual({ is: "push", address: OTHER });
  });
  test("is the record of one opened by hand, which is new unless it was recorded with this commit", () => {
    expect(course({ byHand: OTHER, recorded })).toEqual({ is: "record", address: OTHER, isNew: true });
    expect(course({ byHand: PULL, recorded: { ...recorded, commit: A } })).toEqual({ is: "record", address: PULL, isNew: true });
    expect(course({ byHand: PULL, recorded })).toEqual({ is: "record", address: PULL, isNew: false });
  });
});

// ---- what is put to the principal with it

const question = (state: QuestionState, causes: readonly StandingCause[] = []): ReleasedQuestion => ({ question: "evidence", state, causes, head: B });
const COVERED = question({ is: "covered" });
const failing = (waits: "fix" | "decision" | "ruling" | "confirming-reading", ...causes: readonly StandingCause[]): ReleasedQuestion => question({ is: "failing", by: READING, waits }, causes);
const SHOWN: ReleasedCriterion = { criterion: "AC-1.1", tier: "unit", state: "shown", isDue: true, owes: "nothing", testWaits: false };
const RELEASE: ReleasedApproval = { approval: approval("absent"), holds: false };
const PAGE: ReleasePage = { questions: [COVERED], criteria: [SHOWN], approvals: [RELEASE], isProven: true, against: [], kept: [] };
const asks = (other: Partial<ReleasePage>) => askedWithARelease.decide({ ...PAGE, approvals: [], ...other });
const NOTHING = { cause: null, sentence: "" } as const;
describe("asked-with-a-release", () => {
  tried.add("asked-with-a-release");
  test("is nothing where all is settled", () => expect(asks({})).toEqual([]));

  const approvals = (...all: readonly ReleasedApproval[]) => askedWithARelease.decide({ ...PAGE, approvals: all }).map(({ key }) => key);
  const MERGE: ReleasedApproval = { approval: approval("standing", "merge"), holds: true };
  test("is the release where its version is proven, and not where it is not", () => {
    expect(askedWithARelease.decide(PAGE)).toEqual([{ asks: "approval", key: "approval:release", of: "release", again: false }]);
    expect(askedWithARelease.decide({ ...PAGE, isProven: false })).toEqual([]);
  });
  test("is the release again where what was approved has changed", () => {
    expect(askedWithARelease.decide({ ...PAGE, approvals: [{ approval: approval("out-of-date"), holds: false }] })).toEqual([{ asks: "approval", key: "approval:release", of: "release", again: true }]);
    expect(approvals({ approval: approval("standing"), holds: false })).toEqual(["approval:release"]);
    expect(approvals({ approval: approval("standing"), holds: true })).toEqual([]);
  });
  test("is the merge where it was not approved, and again only beside a release that is asked for again", () => {
    expect(approvals({ approval: approval("absent", "merge"), holds: false }, RELEASE)).toEqual(["approval:release", "approval:merge"]);
    expect(approvals(RELEASE, { ...MERGE, holds: false })).toEqual(["approval:release"]);
    expect(approvals({ approval: approval("standing"), holds: false }, { ...MERGE, holds: false })).toEqual(["approval:release", "approval:merge"]);
    expect(approvals({ approval: approval("standing"), holds: false }, MERGE)).toEqual(["approval:release"]);
  });
  test("is another approval once", () => {
    expect(approvals({ approval: approval("absent", "price"), holds: false })).toEqual(["approval:price"]);
    expect(approvals({ approval: approval("out-of-date", "price"), holds: false })).toEqual([]);
    expect(approvals({ approval: approval("out-of-date"), holds: false }, { approval: approval("out-of-date", "price"), holds: false })).toEqual(["approval:release"]);
  });

  test("is a known limit where the orchestrator recommends against it", () => {
    const questions = [question({ is: "covered" }, [LIMIT, standing(3, "fixed")])];
    expect(asks({ questions })).toEqual([]);
    expect(asks({ questions, against: ["finding:/run/T9.md#1"], kept: ["finding:/run/T9.md#1"] })).toEqual([]);
    expect(asks({ questions, against: ["finding:/run/T9.md#1", "finding:/run/T9.md#3"] })).toEqual([{ asks: "known-limit", key: "finding:/run/T9.md#1", cause: "/run/T9.md#1", sentence: "A bill may be a cent too high" }]);
  });

  const review = { asks: "review", key: "review:evidence", question: "evidence" } as const;
  test("is a question that nobody read up to the version", () => {
    expect(asks({ questions: [question({ is: "not-read" })] })).toEqual([{ ...review, by: "waiver", ...NOTHING }]);
    expect(asks({ questions: [question({ is: "not-covered", after: A, owes: "reading" })] })).toEqual([{ ...review, by: "waiver", ...NOTHING }]);
    expect(asks({ questions: [question({ is: "not-covered", after: A, owes: "release-check" })] })).toEqual([]);
  });
  test("is a failed review, over which only a decision releases, with its gravest cause", () => {
    const grave = standing(3, "to-fix", { severity: "S2", sentence: "It stops" });
    expect(asks({ questions: [failing("fix", standing(2, "to-fix", { severity: "S3" }), grave, standing(4, "to-fix", { severity: "S1" }, true), standing(5, "fixed", { severity: "S1" }))] }))
      .toEqual([{ ...review, by: "decision", cause: "/run/T9.md#3", sentence: "It stops" }]);
    expect(asks({ questions: [failing("fix")] })).toEqual([{ ...review, by: "decision", ...NOTHING }]);
  });
  test("is a review that is still to be confirmed, and none that waits for a decision", () => {
    expect(asks({ questions: [failing("confirming-reading", standing(1, "fixed"))] })).toEqual([{ ...review, by: "waiver", ...NOTHING }]);
    expect(asks({ questions: [failing("decision", standing(1, "undecided"))] })).toEqual([]);
    expect(asks({ questions: [failing("ruling", standing(1, "asked"))] })).toEqual([]);
  });

  const criterion = (other: Partial<ReleasedCriterion>, ...causes: readonly StandingCause[]) => asks({ criteria: [{ ...SHOWN, ...other }], questions: [question({ is: "covered" }, causes)] });
  const met = { asks: "criterion", key: "criterion:AC-1.1", criterion: "AC-1.1" } as const;
  test("is a criterion that was not shown, and whether only its test waits", () => {
    expect(criterion({ state: "not-shown" })).toEqual([{ ...met, why: "not-shown", ...NOTHING }]);
    expect(criterion({ state: "failed" })).toEqual([{ ...met, why: "not-shown", ...NOTHING }]);
    expect(criterion({ state: "not-shown", testWaits: true })).toEqual([{ ...met, why: "test-not-confirmed", ...NOTHING }]);
  });
  test("is a criterion that was refuted, with the cause that says so", () => {
    expect(criterion({ state: "refuted" })).toEqual([{ ...met, why: "refuted", ...NOTHING }]);
    expect(criterion({ state: "refuted" }, standing(2, "to-fix", { refutes: ["AC-1.1"] }))).toEqual([{ ...met, why: "refuted", cause: "/run/T9.md#2", sentence: "A bill may be a cent too high" }]);
  });
  test("is a criterion that is shown and still owes a word, which for one that people see is the principal's own", () => {
    expect(criterion({ owes: "ruling" })).toEqual([{ ...met, why: "word-owed", ...NOTHING }]);
    expect(criterion({ tier: "human", owes: "ruling" })).toEqual([{ ...met, why: "to-be-confirmed", ...NOTHING }]);
  });
  test("is none that is not due, was waived or owes nothing", () => {
    for (const other of [{ state: "not-shown", isDue: false }, { state: "waived", owes: "ruling" }, { tier: "human" }] as const) expect(criterion(other)).toEqual([]);
  });
  test("is told with the weightiest first", () => {
    const all = askedWithARelease.decide({ ...PAGE, questions: [question({ is: "not-read" }, [LIMIT])], criteria: [{ ...SHOWN, state: "not-shown" }], against: ["finding:/run/T9.md#1"] });
    expect(all.map(({ key }) => key)).toEqual(["approval:release", "finding:/run/T9.md#1", "review:evidence", "criterion:AC-1.1"]);
  });
});

const REVIEW_ASKED = asks({ questions: [failing("fix", standing(7, "to-fix", { sentence: "" }))] });
const TOLD_ASKED = asks({ questions: [failing("fix", standing(7, "to-fix"))] });
test("the known limits the principal let stand are those of every release they approved, whatever a later page says of them", () => {
  const put = (...against: readonly string[]) => ({ kind: "release-proposed", version: "3.0.0", commit: A, against }) as const;
  const yes = (of = "release", early = false) => ({ kind: "approval-given", of, documents: [], commit: A, early, direction: PROMPT }) as const;
  expect(limitsLetStand([put("finding:a"), put("finding:b"), yes(), put(), yes(), put("finding:c")])).toEqual(["finding:b"]);
  expect(limitsLetStand([put("finding:a"), yes("plan"), yes("release", true)])).toEqual([]);
});
test("the version that was approved is the one put last before the yes", () => {
  const put = (version: string | null, seconds: number) => ({ at: at(seconds), version, commit: A, against: [] });
  const run = { releasesProposed: [put("1.0.0", 10), put("2.0.0", 40), put("3.0.0", 41)] };
  expect([versionApproved(run, approval("standing")), versionApproved(run, approval("absent")), versionApproved({ releasesProposed: [put("3.0.0", 41)] }, approval("standing"))]).toEqual(["2.0.0", null, null]);
});

rule(releaseSaysWhatGoesWrong, wordings["release-says-what-goes-wrong"],
  [
    ["a known limit with no sentence", { causes: [LIMIT, SILENT], asked: [] }, { limits: ["/run/T9.md#2"], asked: [] }, ["/run/T9.md#2", "known limits"]],
    ["a failed review whose cause has none", { causes: [], asked: REVIEW_ASKED }, { limits: [], asked: ["/run/T9.md#7"] }, ["/run/T9.md#7", "would be asked"]],
  ],
  [["known limits that say it", { causes: [LIMIT], asked: [] }], ["a failed review whose cause says it", { causes: [], asked: TOLD_ASKED }], ["a question without a cause", { causes: [], asked: asks({ questions: [question({ is: "not-read" })] }) }], ["a cause with none that is fixed", { causes: [standing(2, "fixed", { sentence: "" })], asked: [] }]]);
rule(recommendationIsOfTheRelease, wordings["recommendation-is-of-the-release"],
  [
    ["a name that is of nothing", { against: ["review:evidence", "review:evidnce"], asked: TOLD_ASKED, held: [] }, { unknown: ["review:evidnce"], asked: ["review:evidence"] }, ["review:evidnce", "asks for: review:evidence"]],
    ["a name where the release asks for nothing", { against: ["task:T9"], asked: [], held: ["task:T1"] }, { unknown: ["task:T9"], asked: [] }, ["task:T9", "asks for nothing"]],
  ],
  [["what the release asks about", { against: ["review:evidence"], asked: TOLD_ASKED, held: [] }], ["a task of the run", { against: ["task:T1"], asked: [], held: ["task:T1"] }]]);
rule(criterionNamesItsRequirement, wordings["criterion-names-its-requirement"],
  [["a criterion of no requirement", [{ criterion: "AC-1.1", requirement: "R1" }, { criterion: "AC-X", requirement: null }], { criteria: ["AC-X"] }, ["AC-X"]]],
  [["criteria of a requirement each", [{ criterion: "AC-1.1", requirement: "R1" }]], ["a plan with no criterion", []]]);

// ---- the release check

describe("start-of-the-release-range", () => {
  tried.add("start-of-the-release-range");
  const start = (other: Partial<Parameters<typeof startOfTheReleaseRange.decide>[0]>) => startOfTheReleaseRange.decide({ head: D, tags: [], began: A, checksFrom: null, ...other });
  const tag = (name: string, commit: Commit, behind: number | null) => ({ tag: name, commit, behind });
  test("is the nearest tag before the head, and of two as near the first", () => {
    expect(start({ tags: [tag("v1", A, 9), tag("v2", B, 2), tag("v2b", B, 2), tag("v3", C, null), tag("here", D, 0)] })).toEqual({ base: B, from: { is: "tag", tag: "v2" }, release: B });
  });
  test("is the commit the run began from where there is no tag", () => expect(start({ tags: [tag("here", D, 0)] })).toEqual({ base: A, from: { is: "run-start" }, release: A }));
  test("is the commit the principal named, and the last release is told beside it", () => {
    expect(start({ tags: [tag("v1", A, 9)], checksFrom: C })).toEqual({ base: C, from: { is: "named-commit" }, release: A });
    expect(start({ began: null, checksFrom: C })).toEqual({ base: C, from: { is: "named-commit" }, release: null });
    expect(start({ checksFrom: D })).toEqual({ base: A, from: { is: "run-start" }, release: A });
  });
  test("is not known where nothing says it", () => expect(start({ began: null })).toBeNull());
});
const RANGE = { base: A, from: { is: "tag", tag: "v2" }, release: A } as const;
rule(releaseRangeHoldsCommits, wordings["release-range-holds-commits"],
  [
    ["a release that begins nowhere", { into: "main", head: B, range: null, commits: 0 }, { into: "main", base: "", head: B }, ["main has no tag", "“base-sha:”"]],
    ["one whose plan names no branch either", { into: null, head: B, range: null, commits: 0 }, { into: "", base: "", head: B }, ["names no branch"]],
    ["a range with no commit", { into: "main", head: B, range: RANGE, commits: 0 }, { into: "main", base: A, head: B }, ["nothing was committed", A.slice(0, 12), B.slice(0, 12)]],
  ],
  [["a range with one", { into: "main", head: B, range: RANGE, commits: 1 }]]);
rule(releaseCheckReadsOneCommit, wordings["release-check-reads-one-commit"],
  [
    ["a working branch that no folder has checked out", { branch: "work", folder: null, uncommitted: [] }, { branch: "work", folder: "", uncommitted: [] }, ["no folder has the working branch work"]],
    ["a plan with no working branch", { branch: null, folder: null, uncommitted: [] }, { branch: "", folder: "", uncommitted: [] }, ["names no working branch"]],
    ["a folder with a change that is not committed", { branch: "work", folder: "/shop", uncommitted: ["src/bill.ts"] }, { branch: "work", folder: "/shop", uncommitted: ["src/bill.ts"] }, ["/shop", "src/bill.ts"]],
  ],
  [["a clean folder", { branch: "work", folder: "/shop", uncommitted: [] }]]);

const CHECKED: CheckedRange = { project: "/shop", base: A, head: B, tree: "/shop/.worktrees/run", release: A, branch: "work", copy: "/tmp/last", check: "bun run release-check", limits: null };
const GIVEN_NAMES = `BIONIC_CHECK_PROJECT=/shop BIONIC_CHECK_BASE=${A} BIONIC_CHECK_HEAD=${B} BIONIC_CHECK_TREE=/shop/.worktrees/run BIONIC_CHECK_RELEASE=${A} BIONIC_CHECK_BRANCH=work`;
describe("command-of-the-release-check", () => {
  tried.add("command-of-the-release-check");
  const command = (other: Partial<CheckedRange>) => commandOfTheReleaseCheck.decide({ ...CHECKED, ...other });
  test("is the project's own, run in the copy of the last release with each name written in it", () => expect(command({})).toBe(`(cd /tmp/last && ${GIVEN_NAMES} sh -c 'bun run release-check')`));
  test("takes a file of the project's from the copy, and one of another folder from where it is", () => {
    expect(command({ check: "bash  /shop/tools/check.sh /elsewhere/list.txt /shopping/a" })).toBe(`(cd /tmp/last && ${GIVEN_NAMES} sh -c 'bash  /tmp/last/tools/check.sh /elsewhere/list.txt /shopping/a')`);
  });
  test("has limits that are set apart judged by the copy, and the check itself by the version", () => {
    expect(command({ check: "bash /shop/check.sh", limits: "bash /shop/limits.sh" }))
      .toBe(`(cd /tmp/last && ${GIVEN_NAMES} sh -c 'bash /tmp/last/limits.sh') && (cd /shop/.worktrees/run && ${GIVEN_NAMES} sh -c 'bash /shop/.worktrees/run/check.sh')`);
    expect(command({ limits: " " })).toBe(command({}));
  });
  test("leaves out a name that has no value", () => {
    expect(command({ release: null, branch: null })).toBe(`(cd /tmp/last && ${GIVEN_NAMES.replace(/ BIONIC_CHECK_RELEASE.*/, "")} sh -c 'bun run release-check')`);
  });
  test("quotes what the shell would read otherwise", () => {
    expect(command({ project: "/my shop", tree: "/it's", copy: "/tmp/a b", branch: "a;b" })).toBe(
      `(cd '/tmp/a b' && BIONIC_CHECK_PROJECT='/my shop' BIONIC_CHECK_BASE=${A} BIONIC_CHECK_HEAD=${B} BIONIC_CHECK_TREE='/it'\\''s' BIONIC_CHECK_RELEASE=${A} BIONIC_CHECK_BRANCH='a;b' sh -c 'bun run release-check')`);
  });
  test("gives each setting whole to a shell of its own, so that the check is started only where the limits hold, whatever they hold", () => {
    for (const limits of ["limits; true", "limits # not yet", "limits) || (true", "it's || true"]) {
      const { commands, comments } = commandsOf(readOf(command({ check: "check; true #", limits }) ?? ""));
      expect(comments).toEqual([]);
      expect(commands.map((one) => (one.is === "command" ? [one.inside?.end, one.end, ...one.words.map(({ read }) => read.text).filter((word) => !word.startsWith("BIONIC_"))] : one))).toEqual([
        ["and", "and", "cd", "/tmp/last"], ["and", "line", "sh", "-c", limits], ["line", "and", "cd", "/shop/.worktrees/run"], ["line", "line", "sh", "-c", "check; true #"],
      ]);
    }
  });
  test("is none where the project has none", () => { for (const check of [null, " "]) expect(command({ check, limits: "bash limits.sh" })).toBeNull(); });
});
rule(releaseChangesItsOwnCheck, wordings["release-changes-its-own-check"],
  [["a version that changes a file of its check", { base: A, changed: ["tools/check.sh"] }, { base: A, files: ["tools/check.sh"] }, ["tools/check.sh", A.slice(0, 12)]]],
  [["one that leaves them", { base: A, changed: [] }]]);

const CHECK = commandOfTheReleaseCheck.decide(CHECKED) ?? "";
const APPROVED = idOf("digest", "1".repeat(64));
interface Ran { readonly command?: string; readonly typed?: string | null; readonly configuration?: typeof APPROVED; readonly on?: Commit; readonly leaves?: Commit; readonly clean?: boolean; readonly as?: "passed" | "failed" | null; readonly failureShown?: boolean }
/** One run of a command in the release's folder, as the two events beside the shell call kept it. */
function ran({ command = CHECK, typed = command, configuration = APPROVED, on = B, leaves = on, clean = true, as = "passed", failureShown = true }: Ran = {}): MadeTestRun {
  const session = idOf("session", "session-own");
  const entry = { core: { pid: 1, startedAt: at(0) }, session, override: null, call: idOf("tool-call", "run") };
  const kept = maskCommand({ raw: command });
  const record: readonly TestRunEntry[] = [
    { ...entry, at: at(1), entry: { kind: "test-run-intended", command: kept, typed: typed === null ? null : digestOf(typed), configuration, state: { commit: on, clean: true } } },
    ...(as === null ? [] : [{ ...entry, at: at(2), entry: { kind: "test-run-reported" as const, ran: kept, state: { commit: leaves, clean }, report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" } } }]),
  ];
  const [run] = testRunsOf(idOf("worktree", "tree-run"), record);
  if (run === undefined) throw new Error("this case holds no run");
  return { run, shown: shownFailure({ session, failureShown: failureShown ? { at: at(0), shellCall: idOf("tool-call", "f"), exitLine: "Exit code 1" } : null, failingCommandReported: null }) };
}
const seen = (...made: readonly MadeTestRun[]) => releaseCheckOfAVersion.decide({ commit: B, command: CHECK, configuration: APPROVED, made });
test("release-check-of-a-version: it is the newest run of that command on that commit, with the command as it is typed", () => {
  tried.add("release-check-of-a-version");
  expect(seen()).toEqual({ commit: B, command: CHECK, showed: null });
  expect(seen(ran({ on: A }), ran({ command: `${CHECK} || true` })).showed).toBeNull();
  expect(seen(ran({ as: "failed" }), ran()).showed?.shows).toBe("passed");
  expect(seen(ran(), ran({ as: "failed" })).showed?.shows).toBe("failed");
});
test("release-check-of-a-version: a check over fewer commits is none, though its text is kept as the same", () => {
  const shorter = commandOfTheReleaseCheck.decide({ ...CHECKED, base: C }) ?? "";
  expect([shorter === CHECK, maskCommand({ raw: shorter }) === maskCommand({ raw: CHECK })]).toEqual([false, true]);
  expect(seen(ran({ command: shorter })).showed).toBeNull();
  // An older record does not say what was typed, so nobody knows over which commits it was.
  expect(seen(ran({ typed: null })).showed).toBeNull();
  expect(seen(ran(), ran({ command: shorter, as: "failed" })).showed?.shows).toBe("passed");
});
const notPassed = <Found extends string>(found: Found) => ({ commit: B, command: CHECK, found });
rule(releaseCheckPassed, wordings["release-check-passed"],
  [
    ["a version whose check nobody ran", seen(), notPassed("not-run"), [CHECK, B.slice(0, 12)]],
    ["one that was checked at another commit", seen(ran({ on: A })), notPassed("not-run"), [CHECK]],
    ["one whose check failed", seen(ran({ as: "failed" })), notPassed("failed"), ["it failed", CHECK]],
    ["one whose check is still running", seen(ran({ as: null })), notPassed("not-reported"), ["not reported"]],
    ["one whose check left a change", seen(ran({ clean: false })), notPassed("uncommitted-change"), ["changes nothing"]],
    ["one whose check moved the branch", seen(ran({ leaves: C })), notPassed("other-commit"), ["moves nothing"]],
    ["one checked under another configuration", seen(ran({ configuration: idOf("digest", "2".repeat(64)) })), notPassed("other-configuration"), ["another configuration"]],
    ["one checked in a session whose shell has shown no failure", seen(ran({ failureShown: false })), notPassed("no-shown-failure"), ["has not yet shown"]],
  ],
  [["a version whose check passed", seen(ran())], ["one whose check passed after it failed", seen(ran({ as: "failed" }), ran())]]);
rule(releaseCheckLeavesItsCopy, wordings["release-check-leaves-its-copy"],
  [
    ["a check that moved the copy", { folder: "/tmp/last", commit: A, now: B, changed: [] }, { folder: "/tmp/last", moved: true, changed: [] }, ["/tmp/last", "another commit"]],
    ["one that changed a file of it", { folder: "/tmp/last", commit: A, now: A, changed: ["a.txt"] }, { folder: "/tmp/last", moved: false, changed: ["a.txt"] }, ["a.txt"]],
    ["one after which the copy cannot be read", { folder: "/tmp/last", commit: A, now: null, changed: [] }, { folder: "/tmp/last", moved: true, changed: [] }, ["/tmp/last"]],
  ],
  [["one that left the copy as it was", { folder: "/tmp/last", commit: A, now: A, changed: [] }]]);
test("result-of-a-release-check: it passed where it was seen to and left its folder as it was, failed where it was seen to or changed that, and is none where nothing was seen", () => {
  tried.add("result-of-a-release-check");
  const resultOf = (check: ReturnType<typeof seen>, leavesItsCopy = true): string | null => resultOfAReleaseCheck.decide({ check, leavesItsCopy });
  expect([resultOf(seen(ran())), resultOf(seen(ran()), false), resultOf(seen(ran({ as: "failed" })))]).toEqual(["passed", "failed", "failed"]);
  expect([resultOf(seen()), resultOf(seen(ran({ as: null }))), resultOf(seen(ran({ clean: false }))), resultOf(seen(), false)]).toEqual([null, null, null, null]);
});

// ---- the parts of the entry

const CHANGELOG = "# Changes\n\n## 3.0.0 — bills\n\nBills.\n\n### The landing numbers\n\n- 4\n\n## 2.0.0 — before\n\nOld.\n";
const LIMITS: PartToWrite = { changelog: CHANGELOG, version: "3.0.0", part: "known-limits", opening: "Known:", items: ["A cent too high"] };
const REVIEWS: PartToWrite = { ...LIMITS, part: "reviews", opening: "Read:", items: ["evidence"] };
const written = (one: PartToWrite): string => {
  const part = partOfAnEntry.decide(one);
  if (part.is !== "to-write") throw new Error(`nothing is written: ${JSON.stringify(part)}`);
  return part.changelog;
};
describe("part-of-an-entry", () => {
  tried.add("part-of-an-entry");
  const LIMITS_PART = "### Known limits\n\nKnown:\n\n- A cent too high\n\n";
  test("stands before the parts that come after it, and moves nothing else", () => expect(written(LIMITS)).toBe(CHANGELOG.replace("### The landing numbers", `${LIMITS_PART}### The landing numbers`)));
  test("stands at the end of an entry that has none of them", () => {
    const bare = CHANGELOG.replace("### The landing numbers\n\n- 4\n\n", "");
    expect(written({ ...LIMITS, changelog: bare })).toBe(bare.replace("## 2.0.0", `${LIMITS_PART}## 2.0.0`));
    const last = "## 3.0.0 — bills\n\nBills.\n";
    expect(written({ ...LIMITS, changelog: last })).toBe(`${last}\n${LIMITS_PART}`);
  });
  test("takes the place of the same part, whatever was written there, and the reviews stand before the limits", () => {
    const byHand = CHANGELOG.replace("### The landing numbers", "### Known limits  \n\nby hand\n\n### The landing numbers");
    expect(written({ ...LIMITS, changelog: byHand })).toBe(written(LIMITS));
    expect(written({ ...REVIEWS, changelog: written(LIMITS) })).toBe(written(LIMITS).replace("### Known limits", "### The reviews\n\nRead:\n\n- evidence\n\n### Known limits"));
  });
  test("leaves the entry with its last limit", () => expect(written({ ...LIMITS, changelog: written(LIMITS), items: [] })).toBe(CHANGELOG));
  test("is in no other entry", () => expect(written({ ...LIMITS, version: "2.0.0" }).split("## 2.0.0")[0]).toBe(CHANGELOG.split("## 2.0.0")[0]));
});
rule(partHasItsEntry, wordings["part-has-its-entry"],
  [
    ["a known limit without an entry", { ...LIMITS, version: "3.1.0" }, { part: "known-limits", version: "3.1.0", items: 1 }, ["1 sentence is owed", "## 3.1.0", "the known limits"]],
    ["known limits without a list of changes", { ...LIMITS, changelog: null, items: ["one", "two"] }, { part: "known-limits", version: "3.0.0", items: 2 }, ["2 sentences are owed"]],
    ["an entry whose heading is the version alone", { ...LIMITS, changelog: "## 3.0.0\n" }, { part: "known-limits", version: "3.0.0", items: 1 }, ["## 3.0.0 …"]],
  ],
  [["a known limit with its entry", LIMITS], ["no limit and no entry", { ...LIMITS, version: "3.1.0", items: [] }], ["reviews with no entry yet, which wait", { ...REVIEWS, version: "3.1.0" }]]);
rule(partNeedsNoWriting, wordings["part-needs-no-writing"],
  [
    ["a plan with no version", { ...LIMITS, version: null }, { part: "known-limits", version: "", why: "no-version" }, ["no version"]],
    ["reviews with no entry yet", { ...REVIEWS, version: "3.1.0" }, { part: "reviews", version: "3.1.0", why: "no-entry" }, ["no entry for 3.1.0", "Ask again"]],
    ["a run with no review", { ...REVIEWS, items: [] }, { part: "reviews", version: "3.0.0", why: "nothing-to-list" }, ["the reviews", "nothing to list"]],
    ["a run with no limit and no entry", { ...LIMITS, version: "3.1.0", items: [] }, { part: "known-limits", version: "3.1.0", why: "nothing-to-list" }, ["nothing to list"]],
    ["an entry that holds the part", { ...LIMITS, changelog: written(LIMITS) }, { part: "known-limits", version: "3.0.0", why: "as-it-is" }, ["3.0.0", "holds it"]],
  ],
  [["a part that is to be written", LIMITS], ["a known limit without its entry, which is refused", { ...LIMITS, version: "3.1.0" }]]);

const forTask = { part: "known-limits", task: "T8", kind: "document", is: "working" } as const;
rule(partIsWrittenForItsTask, wordings["part-is-written-for-its-task"],
  [
    ["a task the plan has not", { ...forTask, kind: null }, { part: "known-limits", task: "T8", kind: "", why: "no-task" }, ["has no task T8"]],
    ["the reviews for the task that writes the entry", { ...forTask, part: "reviews" }, { part: "reviews", task: "T8", kind: "document", why: "other-kind" }, ["“document”", "brings the release together"]],
    ["the limits for a task of code", { ...forTask, kind: "build" }, { part: "known-limits", task: "T8", kind: "build", why: "other-kind" }, ["“build”"]],
    ["a task that landed", { ...forTask, is: "landed" }, { part: "known-limits", task: "T8", kind: "document", why: "over" }, ["T8 is over"]],
    ["a task that was dropped", { ...forTask, is: "dropped" }, { part: "known-limits", task: "T8", kind: "document", why: "over" }, ["T8 is over"]],
  ],
  [["the limits for the task that writes the entry", forTask], ["the reviews for the task that brings the release together", { ...forTask, part: "reviews", kind: "integrate" }], ["the limits for that one", { ...forTask, kind: "integrate" }]]);
const late = { part: "reviews", task: "T8", releaseComesLast: true, approvedAt: null } as const;
rule(reviewsPartFollowsTheApproval, wordings["reviews-part-follows-the-approval"],
  [["the reviews before the release is approved", late, { task: "T8" }, ["T8", "not approved yet"]]],
  [["the reviews after it", { ...late, approvedAt: B }], ["the known limits before it", { ...late, part: "known-limits" }], ["the reviews of a plan that writes its release before it tests", { ...late, releaseComesLast: false }]]);

const placed = (branch: string, commit: Commit | null = B): PlacedBranch => ({ branch, commit, folder: `/${branch}` });
test("branch-of-a-part: the task's own branch comes first, then that of the call, then the working branch", () => {
  tried.add("branch-of-a-part");
  const all = { ofTheTask: placed("task"), ofTheCall: placed("call"), working: placed("work") };
  expect(branchOfAPart.decide(all)).toEqual(placed("task"));
  expect(branchOfAPart.decide({ ...all, ofTheTask: placed("task", null) })).toEqual(placed("call"));
  expect(branchOfAPart.decide({ ...all, ofTheTask: null, ofTheCall: null })).toEqual(placed("work"));
  expect(branchOfAPart.decide({ ofTheTask: null, ofTheCall: null, working: null })).toBeNull();
});
const onWork = { place: placed("work"), checkouts: ["/work"], isChanged: false };
rule(branchCanTakeAPart, wordings["branch-can-take-a-part"],
  [
    ["a plan with no working branch", { ...onWork, place: null }, { branch: "", folders: [], why: "no-commit" }, ["names no working branch"]],
    ["a branch with no commit", { ...onWork, place: placed("work", null) }, { branch: "work", folders: [], why: "no-commit" }, ["work has no commit"]],
    ["a branch in two folders", { ...onWork, checkouts: ["/work", "/other"] }, { branch: "work", folders: ["/work", "/other"], why: "several-folders" }, ["/work, /other"]],
    ["a list of changes that waits to be committed", { ...onWork, isChanged: true }, { branch: "work", folders: ["/work"], why: "uncommitted" }, ["/work", "not committed"]],
  ],
  [["a branch in one folder with nothing waiting", onWork], ["a branch in none", { ...onWork, checkouts: [] }]]);

const told = (links: readonly ReviewLink[], testRuns: readonly Waiver["by"][] = []): readonly ToldReview[] => reviewsToldWithARelease.decide({ links, testRuns });
const FAILED = reading({ result: "fail", at: at(5) });
describe("reviews-told-with-a-release", () => {
  tried.add("reviews-told-with-a-release");
  test("has each review in the order of the record", () => {
    expect(told([FAILED, reading({ question: "structure", scope: "whole" })]).map((one) => (one.is === "reading" ? [one.question, one.scope, one.result, one.commit] : []))).toEqual([["evidence", "piece", "fail", B], ["structure", "whole", "pass", B]]);
  });
  test("says of a waiver whether the newest review it answers had failed", () => {
    const over = (...links: readonly ReviewLink[]) => told(links).flatMap((one) => (one.is === "waiver" ? [one.over] : []));
    expect(over(FAILED, waiver())).toEqual([true]);
    expect(over(reading(), waiver())).toEqual([false]);
    expect(over(FAILED, reading(), waiver())).toEqual([false]);
    expect(over(reading({ question: "structure", result: "fail" }), waiver())).toEqual([false]);
    expect(over(waiver(), FAILED)).toEqual([false]);
  });
  test("has the test runs that are released over after all of them", () => {
    expect(told([FAILED], [waiver("full-test-run").by])[1]).toEqual({ is: "waiver", of: "full-test-run", over: true, commit: B, at: at(30), reason: "not this year" });
  });
  test("is worded as the entry has it", () => {
    const [failed = "", over = "", plain = "", run = ""] = reviewItems(told([reading({ result: "fail", reviewer: idOf("agent", "agent-ada") }), waiver(), waiver("structure")], [waiver("full-test-run").by]));
    expect(failed).toBe(`The review of evidence (piece) failed at ${B.slice(0, 12)}, ${at(10)}, by agent-ada (\`T9.md\`)`);
    expect(over).toBe(`Released over the review of evidence: not this year (at ${B.slice(0, 12)}, ${at(30)})`);
    expect(plain).toBe(`The principal waived the review of structure at ${B.slice(0, 12)}, ${at(30)}: not this year`);
    expect(run).toContain("Released over the full test run: not this year");
    expect(written({ ...REVIEWS, opening: OPENINGS.reviews, items: [failed] })).toContain(`### The reviews\n\n${OPENINGS.reviews}\n\n- ${failed}\n\n`);
  });
});

// ---- the pull request

type Landed = Parameters<typeof factsOfThePullRequest.decide>[0]["tasks"][number];
const landed = (commit: Commit): Landed => ({ is: "landed", landed: { at: at(2), task: idOf("task", "T1"), commit, how: "queue" } });
const prose = (...commits: readonly Commit[]): CommitsSince => commits.map((commit) => ({ commit, changes: "prose" }));
const fullRun = (commit: Commit, seconds: number, since: CommitsSince, passed = true): SaidOfHead => ({ kind: "full-test-run", run: { commit, at: at(seconds), passed }, failedBefore: false, since });
const OWN = { cause: "a gap", belongs: "the design", adds: 5, kept: null };
const decided = (number: string, direction: typeof PROMPT | null) => {
  const decision = idOf("decision", number);
  return [decision, { at: at(3), decision, question: "which?", options: ["a", "b"], recommended: null, ruled: { at: at(4), decision, ruling: "a", direction } }] as const;
};
const instructed = (own: typeof OWN | null) => ({ at: at(5), instruction: idOf("instruction", "I1"), words: "use one", task: null, agent: null, direction: null, own, shownTo: new Set<never>(), settled: null });
const RUN: Parameters<typeof factsOfThePullRequest.decide>[0] = {
  run: {
    begunAt: at(0), decisions: new Map([decided("D1", null), decided("D2", null), decided("D3", PROMPT)]), instructions: [instructed(OWN), instructed(null)], instructionsTakenBack: [],
    diagnoses: [{ at: at(6), question: "structure", missed: "the cause", cause: "a gap", belongs: "the design", adds: 5, kept: null, decided: "one owner" }],
  },
  said: [fullRun(A, -5, prose(B, C, D)), fullRun(A, 1, prose(B, C, D), false), fullRun(B, 2, prose(C, D))],
  tasks: [landed(C), landed(D), { is: "pending" }, { is: "dropped", dropped: { at: at(3), task: idOf("task", "T2"), reason: "no need", direction: null } }], ownTasks: ["T7"],
  criteria: [SHOWN, { ...SHOWN, owes: "ruling" }, { ...SHOWN, state: "waived" }, { ...SHOWN, tier: "human" }],
  reviews: told([FAILED, reading({ question: "structure" }), waiver()], [waiver("full-test-run").by]), causes: [LIMIT, SILENT], decisionRecords: ["adr-001-bills.md"],
};
const factsOf = (other: Partial<typeof RUN> = {}): PullRequestFacts => factsOfThePullRequest.decide({ ...RUN, ...other });
const linesOf = (facts: PullRequestFacts, heading: ToldSection["heading"]): readonly string[] => sectionsOfThePullRequest(facts).filter((one) => one.heading === heading).flatMap(({ lines }) => lines.map(({ text }) => text));
describe("facts-of-the-pull-request", () => {
  tried.add("facts-of-the-pull-request");
  test("count the tasks that landed and the criteria that were met, those for a person apart", () => {
    expect(factsOf()).toMatchObject({ landed: 2, tasks: 4, criteria: { met: 1, of: 3, waived: 1 }, ofThePrincipal: { met: 1, of: 1, waived: 0 }, calls: [{ kind: "decision", count: 2 }, { kind: "diagnosis", count: 1 }, { kind: "ruling", count: 1 }], knownLimits: ["A bill may be a cent too high"] });
  });
  test("have the full test run that stands for the version, with what landed since, and count those of the run that had a result", () => {
    const standing = (...said: readonly SaidOfHead[]) => factsOf({ said }).fullTestRun;
    expect(factsOf()).toMatchObject({ fullTestRun: { run: { commit: B }, landedSince: 2 }, fullTestRuns: 2 });
    expect(standing(fullRun(C, 2, prose(D), false))).toEqual({ run: { commit: C, at: at(2), passed: false }, landedSince: 1 });
    expect(standing(fullRun(C, 2, "not-read", false))?.landedSince).toBeNull();
    expect(standing(fullRun(C, 2, prose(D), false), { kind: "released-over", commit: C, since: prose(D) })).toMatchObject({ run: { commit: C, passed: false }, landedSince: 1 });
  });
  test("have none where code was committed since the last that passed, and where none was made", () => {
    expect(factsOf({ said: [fullRun(B, 2, [{ commit: C, changes: "code" }])] }).fullTestRun).toBeNull();
    expect(factsOf({ said: [] }).fullTestRun).toBeNull();
  });
  test("count what was decided and then taken back", () => {
    expect(factsOf({ run: { ...RUN.run, decisions: new Map(), instructions: [], diagnoses: [], instructionsTakenBack: [{ ...instructed(OWN), withdrawn: { at: at(9), instruction: idOf("instruction", "I1"), how: "withdrawn", home: null, direction: null } }] } }).calls).toEqual([{ kind: "ruling", count: 1 }]);
  });
  test("have the newest of each question, and what is released over beside it", () => {
    const { reviews, releasedOver } = factsOf();
    expect(reviews.map((one) => (one.is === "reading" ? [one.question, one.result] : [one.of, "waived"]))).toEqual([["evidence", "waived"], ["structure", "pass"]]);
    expect(releasedOver.map((one) => one.is === "waiver" && one.of)).toEqual(["evidence", "full-test-run"]);
  });
  test("release over nothing that a later review passed, and over none that was waived unread", () => {
    expect(factsOf({ reviews: told([FAILED, waiver(), reading({ at: at(50) })]) }).releasedOver).toEqual([]);
    expect(factsOf({ reviews: told([waiver()]) }).releasedOver).toEqual([]);
  });
  test("are worded in four sections", () => {
    expect(linesOf(factsOf(), "Testing")).toEqual([
      `The full test run at ${B.slice(0, 12)}, with 2 landings since: it passed.`, "Tasks: 2 of 4 landed.", "Added by the orchestrator itself: T7.", "Full test runs in all: 2.",
      "Criteria: 1 of 3 met, 1 waived.", "Criteria for a person to see: 1 of 1 met, 0 waived.", "Decided by the orchestrator itself: 2 decisions, 1 reason why a review failed again, 1 ruling for an agent.",
    ]);
    expect(linesOf(factsOf(), "Review")).toEqual(["evidence: waived by the principal", "structure: passed, T9.md", "Released over the review of evidence: not this year", "Released over the full test run: not this year"]);
    expect(linesOf(factsOf(), "Known limits")).toEqual(["A bill may be a cent too high"]);
    expect(linesOf(factsOf(), "Decision records")).toEqual(["adr-001-bills.md"]);
  });
  test("say what of them is not known", () => {
    const lines = linesOf(factsOf({ ownTasks: null, said: [fullRun(C, 2, "not-read", false)] }), "Testing");
    expect(lines[0]).toBe(`The full test run at ${C.slice(0, 12)}, and what landed since could not be read: it failed.`);
    expect(lines[2]).toBe("Added by the orchestrator itself: not known, for a plan that was approved is not there any more.");
  });
  test("say of each kind that there is nothing of it", () => {
    const empty = factsOf({ run: { begunAt: at(0), decisions: new Map(), instructions: [], instructionsTakenBack: [], diagnoses: [] }, said: [], tasks: [], ownTasks: [], criteria: [], reviews: [], causes: [], decisionRecords: [] });
    expect(linesOf(empty, "Testing")).toEqual(["No full test run of this version has a result.", "Tasks: 0 of 0 landed.", "Full test runs in all: 0.", "Decided by the orchestrator itself: nothing."]);
    for (const heading of ["Review", "Known limits", "Decision records"] as const) expect(sectionsOfThePullRequest(empty).find((one) => one.heading === heading)?.lines.map(({ is }) => is)).toEqual(["none"]);
  });
});

describe("the page people write", () => {
  test("has its title, what stands above its first section, and each section once", () => {
    expect(requestPageIn("# Bills are right \n\nAbove.\n\n## Summary\n\nOne.\n\n## What changed\n\nTwo.\n## Summary\nThree.\n")).toEqual({
      title: "Bills are right", before: "Above.", sections: [{ heading: "Summary", text: "One.\n\nThree." }, { heading: "What changed", text: "Two." }],
    });
  });
  test("has no title where its first line gives none", () => {
    expect(requestPageIn("Bills\n\n# Later\n")).toEqual({ title: null, before: "Bills\n\n# Later", sections: [] });
    expect(requestPageIn("#  \n").title).toBeNull();
    expect(requestPageIn("")).toEqual({ title: null, before: "", sections: [] });
  });
});
const TABLE = ["| What | Shown |", "| --- | --- |"] as const;
const TEMPLATE = `Say why.\n\n## Why\n\n## Proof\n\n${TABLE.join("\n")}\n| x | y |\n\n## Risks \n`;
describe("the project's template", () => {
  test("has its headings, whether it opens with text, and the table of its proof", () => {
    expect(requestTemplateIn(TEMPLATE)).toEqual({ headings: ["Why", "Proof", "Risks"], opens: true, table: [...TABLE] });
    expect(requestTemplateIn(`## Why\n${TABLE.join("\n")}\n## Proof\n- a\n`)?.table).toBeNull();
    expect(requestTemplateIn("## Why\r\n## Proof\r\n- a\r\n")).toEqual({ headings: ["Why", "Proof"], opens: false, table: null });
  });
  test("is the first block of a guide that has a heading, and the guide's own headings are none", () => {
    expect(requestTemplateIn("# Guide\n\n## How to\n\n```sh\nls\n```\n\n~~~markdown\n## Why\n~~~\n\n## More\n")).toEqual({ headings: ["Why"], opens: false, table: null });
  });
  test("is none without a heading", () => expect(requestTemplateIn("Write well.\n")).toBeNull());
});
rule(templateHasItsSections, wordings["template-has-its-sections"],
  [
    ["a template that cannot be read", { template: "docs/pr.md", text: null }, { template: "docs/pr.md", isRead: false }, ["docs/pr.md", "cannot be read"]],
    ["a template with no heading", { template: "docs/pr.md", text: "Write well.\n" }, { template: "docs/pr.md", isRead: true }, ["has no heading"]],
  ],
  [["a template with one", { template: "docs/pr.md", text: TEMPLATE }]]);

const PAGE_TEXT = "# Bills are right\n\n## Summary\n\nOne.\n\n## What changed\n\nTwo.\n\n## Upgrade notes\n\nNone.\n";
const file = "record/pr.md";
const byOwn = (text: string | null) => ({ file, page: text === null ? null : requestPageIn(text), template: null });
const byTemplate = (text: string, template = TEMPLATE) => ({ file, page: requestPageIn(text), template: requestTemplateIn(template) });
const SECTIONS = ["Summary", "What changed", "Upgrade notes"];
const pageFault = <Fault extends string>(fault: Fault, of: readonly string[] = [], sections: readonly string[] = SECTIONS) => ({ file, fault, of, sections });
rule(pullRequestPageIsWhole, wordings["pull-request-page-is-whole"],
  [
    ["no page", byOwn(null), pageFault("no-page"), [file, "“## Summary”, “## What changed”, “## Upgrade notes”"]],
    ["a page with a section left empty", byOwn(PAGE_TEXT.replace("Two.", "")), pageFault("section-missing", ["What changed"]), ["“## What changed”"]],
    ["a page with a section of another name", byOwn(`${PAGE_TEXT}\n## Testing\n\nAll.\n`), pageFault("other-section", ["Testing"]), ["“## Testing”"]],
    ["a page that says nothing of the template's sections", byTemplate("# Bills\n"), pageFault("nothing-written", [], ["Why", "Risks"]), ["at least one", "“## Why”, “## Risks”"]],
    ["a page that fills the proof itself", byTemplate("# Bills\n\n## Proof\n\nIt works.\n"), pageFault("filled-section", ["Proof"], ["Why", "Risks"]), ["“## Proof”", "Leave it out"]],
    ["a page with a section the template has not", byTemplate("# Bills\n\n## Why\n\nSo.\n\n## Summary\n\nOne.\n"), pageFault("other-section", ["Summary"], ["Why", "Risks"]), ["“## Summary”"]],
  ],
  [["a page with each section", byOwn(PAGE_TEXT)], ["a page with one section of the template", byTemplate("# Bills\n\n## Why\n\nSo.\n")], ["a page for a template that is a proof alone", byTemplate("# Bills\n", "## Proof\n")]]);
rule(pullRequestHasATitle, wordings["pull-request-has-a-title"],
  [
    ["a page with no title", byOwn(PAGE_TEXT.slice(2)), { file, length: 0, atMost: 72 }, [file, "has no title"]],
    ["a title of 73 letters", byOwn(`# ${"é".repeat(73)}\n`), { file, length: 73, atMost: 72 }, ["73 characters"]],
  ],
  [["a title of 72 letters", byOwn(`# ${"é".repeat(72)}\n`)]]);

const TOLD = sectionsOfThePullRequest(factsOf());
const requested = (text: string, template: string | null = null, sections = TOLD) => ({ file, page: requestPageIn(text), template: template === null ? null : requestTemplateIn(template), told: sections });
rule(pullRequestCountsWhatTheRunShows, wordings["pull-request-counts-what-the-run-shows"],
  [
    ["a count that no fact gives", requested(PAGE_TEXT.replace("One.", "4 of 4 tasks, 3 of 4 criteria, 4 of 4 again.")), { file, counts: ["3 of 4", "4 of 4"] }, [file, "“3 of 4”, “4 of 4”"]],
    ["one in a section of the template", requested("# Bills\n\n## Why\n\n9 of 9.\n", TEMPLATE), { file, counts: ["9 of 9"] }, ["“9 of 9”"]],
  ],
  [["a count that the facts give", requested(PAGE_TEXT.replace("One.", "2 of 4 tasks landed."))], ["a page with no count", requested(PAGE_TEXT)]]);

describe("text-of-the-pull-request", () => {
  tried.add("text-of-the-pull-request");
  const textOf = (...given: Parameters<typeof requested>) => textOfThePullRequest.decide(requested(...given));
  test("is what people wrote, and then what the run shows", () => {
    const { title, sections } = textOf(PAGE_TEXT);
    expect(String(title)).toBe("Bills are right");
    expect(sections.map(({ heading }) => String(heading))).toEqual([...SECTIONS, "Testing", "Review", "Known limits", "Decision records"]);
    expect(String(sections[0]?.text)).toBe("One.");
    expect(String(sections[5]?.text)).toBe("- A bill may be a cent too high");
  });
  test("has the template's sections in their order, the proof in its own table, and no section left empty", () => {
    const { sections } = textOf("# Bills\n\nAbove.\n\n## Why\n\n## Risks\n\nFew | none.\n", TEMPLATE);
    expect(sections.map(({ heading }) => String(heading))).toEqual(["", "Proof", "Risks"]);
    expect(String(sections[0]?.text)).toBe("Above.");
    const rows = String(sections[1]?.text).split("\n");
    expect(rows.slice(0, 2)).toEqual([...TABLE]);
    expect(rows).toContain("| Testing: Tasks | 2 of 4 landed |");
    expect(rows).toContain("| Review: evidence | waived by the principal |");
    expect(rows).toContain("| Known limits | A bill may be a cent too high |");
    expect(rows.join("\n")).not.toContain("adr-001");
  });
  test("has the proof as a list where the template has no table", () => {
    const [, proof] = textOf("# Bills\n\n## Why\n\nSo.\n", "## Why\n\n## Proof\n").sections;
    expect(String(proof?.text).split("\n")).toContain("- Known limits: A bill may be a cent too high");
    expect(String(proof?.text).split("\n")).toContain("- Tasks: 2 of 4 landed.");
  });
  test("keeps a mark of the table's own out of a cell", () => {
    const sections = sectionsOfThePullRequest(factsOf({ causes: [standing(1, "deferred", { sentence: "a | b" })] }));
    expect(String(textOf("# Bills\n", TEMPLATE, sections).sections[0]?.text)).toContain("| Known limits | a / b |");
  });
  test("tells what is released over and known to be wrong by a template with no proof, and nothing else", () => {
    const { sections } = textOf("# Bills\n\n## Why\n\nSo.\n", "## Why\n");
    expect(sections.map(({ heading, text }) => [heading, String(text)])).toEqual([
      ["Why", "So."], ["Review", "- Released over the review of evidence: not this year\n- Released over the full test run: not this year"], ["Known limits", "- A bill may be a cent too high"],
    ]);
    const none = sectionsOfThePullRequest(factsOf({ reviews: [], causes: [] }));
    expect(textOf("# Bills\n\n## Why\n\nSo.\n", "## Why\n", none).sections.map(({ heading }) => String(heading))).toEqual(["Why"]);
  });
  test("covers each mail address, in the title, in a heading and in a line on who wrote a commit, for it goes to the code host", () => {
    const { title, sections } = textOf("# Bills for ada@shop.example\n\n## Why ada@shop.example asks\n\nSo.\n\nCo-Authored-By: Ada <ada@shop.example>\n", "## Why ada@shop.example asks\n");
    expect(String(title)).toBe("Bills for [masked]");
    expect(sections.slice(0, 1).map(({ heading, text }) => [String(heading), String(text)])).toEqual([["Why [masked] asks", "So.\n\nCo-Authored-By: Ada <[masked]>"]]);
  });
  test("covers each known secret, in the title and in a heading too", () => {
    const { title, sections } = textOf(PAGE_TEXT.replace("Bills are right", "password=hunter2").replace("One.", "token=hunter2"));
    expect(String(title)).toBe("password=[masked]");
    expect(String(sections[0]?.text)).toBe("token=[masked]");
    const ofTheProject = textOf("# Bills\n\n## Why token=hunter2\n\nSo.\n", "## Why token=hunter2\n\n## Proof\n").sections;
    expect(ofTheProject.map(({ heading }) => String(heading))).toEqual(["Why token=[masked]", "Proof"]);
    expect(String(ofTheProject[0]?.text)).toBe("So.");
  });
});

// ---- a correction

const corrected = { version: "3.0.0", approved: A, head: B, isPast: true };
rule(correctionFollowsAnApprovedRelease, wordings["correction-follows-an-approved-release"],
  [
    ["a plan with no version", { ...corrected, version: null }, { version: "", approved: A, head: B }, ["names no version"]],
    ["a release that was not approved", { ...corrected, approved: null }, { version: "3.0.0", approved: "", head: B }, ["not approved"]],
    ["a working branch with no commit", { ...corrected, head: null, isPast: false }, { version: "3.0.0", approved: A, head: "" }, ["has no commit"]],
    ["a working branch at the approved commit", { ...corrected, head: A }, { version: "3.0.0", approved: A, head: A }, ["does not come after"]],
    ["a working branch that left it", { ...corrected, isPast: false }, { version: "3.0.0", approved: A, head: B }, [A.slice(0, 12), B.slice(0, 12)]],
  ],
  [["a commit after the approved one", corrected]]);
const ENTRY: ChangedFile = { path: "CHANGELOG.md", isProse: false, isOfTheRelease: true };
const GUIDE: ChangedFile = { path: "docs/guide.md", isProse: true, isOfTheRelease: false };
const CODE: ChangedFile = { path: "src/bill.ts", isProse: false, isOfTheRelease: false };
const VERSION_FILE: ChangedFile = { path: "plugin.json", isProse: false, isOfTheRelease: true };
rule(correctionChangesDocumentsAlone, wordings["correction-changes-documents-alone"],
  [["code, and a document that carries the version", { approved: A, files: [ENTRY, CODE, GUIDE, VERSION_FILE] }, { approved: A, files: ["src/bill.ts", "plugin.json"] }, ["src/bill.ts, plugin.json", "Put the release to the principal again"]]],
  [["the entry and other prose", { approved: A, files: [ENTRY, GUIDE] }]]);

const entryChanged = { version: "3.0.0", approved: A, before: CHANGELOG, after: CHANGELOG.replace("Bills.", "Bills!") } as const;
rule(correctionChangesTheEntry, wordings["correction-changes-the-entry"],
  [["a list of changes as it was approved", { ...entryChanged, after: CHANGELOG }, { version: "3.0.0", approved: A }, ["nothing to correct", "3.0.0"]]],
  [["a list of changes with another word", entryChanged]]);
const line = (from: string, to: string) => ({ ...entryChanged, after: entryChanged.after.replace(from, to) });
rule(correctionStaysInItsEntry, wordings["correction-stays-in-its-entry"],
  [
    ["a line of an older entry", line("Old.", "Older."), { version: "3.0.0", approved: A, line: 13, side: "corrected" }, ["Line 13", "is now"]],
    ["the heading of the next entry", line("## 2", "## 1"), { version: "3.0.0", approved: A, line: 11, side: "corrected" }, ["Line 11", "is now"]],
    ["a line of an older entry where the entry is longer now", { ...entryChanged, after: entryChanged.after.replace("Old.", "Older.").replace("Bills!", "Bills!\n\nMore.") }, { version: "3.0.0", approved: A, line: 15, side: "corrected" }, ["Line 15"]],
    ["a line above the entry", line("# Changes", "# All changes"), { version: "3.0.0", approved: A, line: 1, side: "corrected" }, ["Line 1"]],
    ["a line that an older entry has no more", line("Old.\n", ""), { version: "3.0.0", approved: A, line: 13, side: "approved" }, ["Line 13", A.slice(0, 12)]],
    ["a line more at the end of the list", { ...entryChanged, after: `${CHANGELOG}\nOldest.\n` }, { version: "3.0.0", approved: A, line: 14, side: "corrected" }, ["Line 14"]],
    ["a list that was not there when the release was approved", { ...entryChanged, before: null }, { version: "3.0.0", approved: A, line: 1, side: "corrected" }, ["Line 1"]],
    ["a list that is gone", { ...entryChanged, after: null }, { version: "3.0.0", approved: A, line: 1, side: "approved" }, ["Line 1"]],
  ],
  [["a line of the entry", entryChanged], ["its heading, and a line more at its end", { ...entryChanged, after: CHANGELOG.replace("## 3.0.0 — bills", "## 3.0.0 — all bills").replace("\n## 2", "\nMore.\n\n## 2") }],
    ["the entry of a version whose name another begins with", { ...entryChanged, version: "2", before: "## 2.1\n\na\n\n## 2\n\nb\n", after: "## 2.1\n\na\n\n## 2\n\nc\n" }]]);

describe("changes-since-an-approval", () => {
  tried.add("changes-since-an-approval");
  const made = (commit: Commit, files: readonly ChangedFile[], isReviewsPart = false): CommitSinceApproval =>
    ({ commit, changes: files.some((one) => one === CODE) ? "code" : files.some(({ isOfTheRelease }) => isOfTheRelease) ? "release-documents" : "prose", files, isReviewsPart });
  const CORRECTION = { approved: A, corrected: B, files: ["CHANGELOG.md"] };
  const changes = (since: readonly CommitSinceApproval[], correction: typeof CORRECTION | null = CORRECTION) => {
    const left = changesSinceAnApproval.decide({ approved: A, since, correction });
    return typeof left === "string" ? left : left.map((one) => one.changes);
  };
  test("has a change of the entry up to the correction as prose, and a later one as it is", () => expect(changes([made(B, [ENTRY]), made(C, [ENTRY])])).toEqual(["prose", "release-documents"]));
  test("has each change of the entry as it is without a correction of this approval", () => {
    expect(changes([made(B, [ENTRY])], null)).toEqual(["release-documents"]);
    expect(changes([made(B, [ENTRY])], { ...CORRECTION, approved: C })).toEqual(["release-documents"]);
    expect(changes([made(C, [ENTRY])])).toEqual(["release-documents"]);
  });
  test("has code and another document of the release as they are, whatever was corrected", () => expect(changes([made(C, [CODE]), made(D, [VERSION_FILE, ENTRY]), made(B, [ENTRY])])).toEqual(["code", "release-documents", "prose"]));
  test("has the reviews that bionic wrote last as prose, and not where another commit follows or another file is in it", () => {
    expect(changes([made(B, [ENTRY], true)], null)).toEqual(["prose"]);
    expect(changes([made(B, [ENTRY], true), made(C, [GUIDE])], null)).toEqual(["release-documents", "prose"]);
    expect(changes([made(B, [ENTRY, VERSION_FILE], true)], null)).toEqual(["release-documents"]);
  });
  test("hands on what git could not say", () => expect(changesSinceAnApproval.decide({ approved: A, since: "not-read", correction: CORRECTION })).toBe("not-read"));
});

// ---- all of them

const OF_A_RELEASE = [...releaseRules, ...releaseCheckRules, ...listOfChangesRules, ...pullRequestRules, ...correctionRules];
test("every rule of this part has its cases", () => expect(OF_A_RELEASE.map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));

describe("the places of the shell", () => {
  const all = placesOf("close-out");
  test("each of this part has what carries it", () => {
    expect(all.length).toBeGreaterThan(100);
    expect(faultsIn(all, allRules)).toEqual([]);
  });
  test("one that is carried by nothing, or by what is no rule, would be told", () => {
    const [place] = all;
    if (place === undefined) throw new Error("the list has no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
