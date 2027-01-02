// What a review means: where each of its causes stands, what its result is once they are decided, where its question stands, which
// criteria it still refutes, and what it waits on.
import type { DecisionId, Id, TaskId } from "../../core/ids.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { byBytes } from "../../core/text/order.ts";
import type { Timestamp } from "../../core/time.ts";
import type { Rigor, ReviewQuestion, Scale, Step } from "../plan/types.ts";
import { type Reader, readersAt } from "../plan/readers.ts";
import { SCALE_PROFILES } from "../plan/scales.ts";
import type { EntryOf } from "../run/types.ts";
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { type CriterionResult, isSameTest, type NamedTest } from "./criterion.ts";
import type { ReviewPage, ReviewScope, WrittenCause, WrittenCommit } from "./review-page.ts";
import type { CommitsSince } from "./test-runs.ts";
import type { Cause, CriterionState, Review, ReviewResult, TestTier } from "./types.ts";

// ---- the working branch

/** One commit of the working branch, with what decides whether a review that did not read it still holds. */
export interface BranchCommit {
  readonly commit: Id<"commit">;
  readonly changes: Exclude<CommitsSince, string>[number]["changes"];
  /** Whether a release check that passed was made at it or at a later commit that holds it. */
  readonly checked: boolean;
  /** The landing of a task the principal ordered, or git's own clean merge of the integration branch. */
  readonly is: "ordered-landing" | "clean-merge" | null;
}
/** From the commit the run began from, which is the first, to the head, as git gave them. */
export type Branch = readonly BranchCommit[];

const placeOf = (branch: Branch, commit: Id<"commit">): number => branch.findIndex((one) => one.commit === commit);
/** Whether the later commit holds the earlier. Of one that is none of the branch's it is not known, and then it is not said. */
function holds(branch: Branch, later: Id<"commit">, earlier: Id<"commit">): boolean {
  const at = placeOf(branch, earlier);
  return at >= 0 && at <= placeOf(branch, later);
}
/** What was committed after the one, up to the other, which is the head where none is named. Null where either is none of the branch's. */
function between(branch: Branch, from: Id<"commit">, to = branch.at(-1)?.commit): Branch | null {
  const [first, last] = [placeOf(branch, from), to === undefined ? -1 : placeOf(branch, to)];
  return first < 0 || last < 0 ? null : branch.slice(first + 1, last + 1);
}
/** Whether a review that read up to an earlier commit has nothing to read in this one. A waiver of the question covers what the principal ordered after it too. */
const needsNoReading = ({ changes, checked, is }: BranchCommit, past: "reading" | "waiver"): boolean =>
  changes === "prose" || (changes === "release-documents" && checked) || is === "clean-merge" || (past === "waiver" && is === "ordered-landing");

// ---- a cause

/** A landed task that answers a cause. */
export interface LandedFix {
  readonly task: TaskId;
  readonly commit: Id<"commit">;
  /**
   * `linked`: the orchestrator named the task afterwards, and it answers the cause as the page then told it. Once the page is read again
   * the task is given as one that was made for the cause, which answers only the reading it came after.
   */
  readonly is: "made-for-it" | "linked";
}

/** A cause of a recorded review: what its page says of it and what became of it since. */
export interface RecordedCause extends Cause, WrittenCause {
  /** The cause as it was when it was last decided. Null where that is not known, and the decision is then taken to be about this one. */
  readonly decidedOn: WrittenCause | null;
  /** The open decision that asks the principal about it. */
  readonly asked: DecisionId | null;
  readonly fixes: readonly LandedFix[];
  /** Whether the principal waived every criterion it refutes after it was last decided to fix it. */
  readonly waived: boolean;
}

/** One reading that stands in the record, with what its page says. */
export interface Reading extends Review, Pick<ReviewPage, "scope" | "criterionResults"> {
  readonly from: WrittenCommit;
  readonly causes: readonly RecordedCause[];
}

/** How a cause is named in the record and to a person. */
export const causeName = ({ file }: Pick<Reading, "file">, { cause }: Pick<WrittenCause, "cause">): string => `${file}#${cause}`;

/** What a person is told of a cause: what goes wrong for somebody, or its title where the review gave no such sentence. */
export const toldAs = ({ sentence, title }: Pick<WrittenCause, "sentence" | "title">): string => (isBlank(sentence) ? title : sentence);

export type CauseState = "undecided" | "asked" | "to-fix" | "deferred" | "refuted" | "fixed";

/** The places of a cause move as the code does, so only its files are compared. */
const isSameCause = (one: WrittenCause, other: WrittenCause): boolean =>
  one.severity === other.severity && one.reach === other.reach && one.byMistake === other.byMistake
  && one.files.length === other.files.length && one.files.every((file) => other.files.includes(file));

/** The principal's decision is given at the permission prompt, which the entry then holds. */
export const isThePrincipals = ({ resolution }: Pick<Cause, "resolution">): boolean => resolution !== null && resolution.direction !== null;

/** Where a cause stands by what was decided of it. */
export const DECIDED = { fix: "to-fix", defer: "deferred", refute: "refuted" } as const satisfies Readonly<Record<NonNullable<Cause["resolution"]>["resolution"], CauseState>>;

/** What the record holds of the cause of this number: an entry names it by its page as that was at one of these readings, and a page that was added to since keeps its causes' numbers. */
export const saidOfACause = <One extends { readonly review: Review["digest"]; readonly cause: number }>(entries: readonly One[], cause: number, readings: ReadonlySet<Review["digest"]>): readonly One[] =>
  entries.filter((one) => one.cause === cause && readings.has(one.review));

/** What was decided of a cause. The orchestrator decides on the cause as it then is, so its word ends when that changes. The principal's stands. */
export function decisionOn(cause: RecordedCause): Exclude<CauseState, "fixed"> {
  if (cause.asked !== null) return "asked";
  if (cause.resolution === null) return "undecided";
  const stands = isThePrincipals(cause) || cause.decidedOn === null || isSameCause(cause.decidedOn, cause);
  return stands ? DECIDED[cause.resolution.resolution] : "undecided";
}

const fixedSince = (cause: RecordedCause, commit: Id<"commit">, branch: Branch): boolean =>
  cause.fixes.some((fix) => fix.is === "linked" || holds(branch, fix.commit, commit));

/** Where a cause stands that was read at this commit. */
export const causeState = (cause: RecordedCause, commit: Id<"commit">, branch: Branch): CauseState =>
  fixedSince(cause, commit, branch) ? "fixed" : decisionOn(cause);

// ---- the result of a reading

/** `undecided`: nobody can say what the review comes to before its causes are decided. */
export type ResultNow = ReviewResult | "undecided";

/** What a cause asks of its review. A task that was made for it says that it was to be fixed, whether or not anybody wrote that down. */
const asksOf = (cause: RecordedCause): Exclude<CauseState, "fixed"> => {
  const decided = decisionOn(cause);
  return (decided === "undecided" || decided === "asked") && cause.fixes.length > 0 ? "to-fix" : decided;
};

/** The reviewer finds causes, and what is decided of them gives the result: it failed while one is to be fixed. One that passed is only ever taken back. */
export function resultNow({ result, causes }: Pick<Reading, "result" | "causes">): ResultNow {
  if (causes.length === 0) return result;
  const asks = causes.map(asksOf);
  if (asks.includes("to-fix")) return "fail";
  if (result === "pass") return "pass";
  return asks.includes("undecided") || asks.includes("asked") ? "undecided" : "flag";
}
const isFailing = (reading: Reading): boolean => ["fail", "undecided"].includes(resultNow(reading));

/**
 * What a failing reading waits on: a fix, a decision of the orchestrator's, a ruling of the principal's, or, once each of its causes is
 * answered, a later reading that passes. One that failed and names no cause waits on a fix: nothing else can answer it.
 */
export type Waits = "fix" | "decision" | "ruling" | "confirming-reading";
function waits({ causes, commit }: Reading, branch: Branch): Waits {
  if (causes.length === 0) return "fix";
  const open = causes.filter((cause) => !cause.waived && !fixedSince(cause, commit, branch)).map(asksOf);
  if (open.includes("to-fix")) return "fix";
  if (open.includes("undecided")) return "decision";
  return open.includes("asked") ? "ruling" : "confirming-reading";
}

// ---- where a question stands

/** One thing that bears on a question, in the order of the record: a reading, or the principal's waiver of it. */
export type ReviewLink =
  | { readonly is: "reading"; readonly reading: Reading }
  | { readonly is: "waiver"; readonly by: EntryOf<RunEntry, "waiver-given"> };

export interface ReviewedQuestion {
  readonly question: ReviewQuestion;
  readonly links: readonly ReviewLink[];
  /** Whether the plan asks for a reading of the whole work beside those of its pieces. */
  readonly wholeToo: boolean;
  readonly branch: Branch;
}

export type QuestionState =
  /** No reading of it stands, or none of the whole where that is asked for. */
  | { readonly is: "not-read" }
  | { readonly is: "failing"; readonly by: Reading; readonly waits: Waits }
  /** What was committed after this was read by nobody. Where only documents of the release were, its check alone is owed. */
  | { readonly is: "not-covered"; readonly after: Id<"commit">; readonly owes: "reading" | "release-check" }
  | { readonly is: "covered" };

export const readingsIn = (links: readonly ReviewLink[]): readonly Reading[] => links.flatMap((link) => (link.is === "reading" ? [link.reading] : []));
const madeAt = (link: ReviewLink): string => (link.is === "reading" ? link.reading.at : link.by.at);
/** By when each was made. Of two of one second the one that stood first stays first. */
export const linksInOrder = (links: readonly ReviewLink[]): readonly ReviewLink[] => links.toSorted((one, other) => byBytes(madeAt(one), madeAt(other)));

// ---- a cause that is said again

interface Found {
  readonly reading: Reading;
  readonly cause: RecordedCause;
  /** The scopes its page was read in: a whole reading and a later one of its fixes can stand on one page. */
  readonly scopes: ReadonlySet<ReviewScope>;
}
/** The readings, each page once and as it now is: one that a later reading was added to stands for both. */
const pagesIn = (readings: readonly Reading[]): readonly Reading[] => readings.filter(({ file }, at) => !readings.slice(at + 1).some((later) => later.file === file));
/** The causes of these readings of one question, by default of each page as it now is. */
const foundIn = (readings: readonly Reading[], of = pagesIn(readings)): readonly Found[] => of.flatMap((reading) => {
  const scopes = new Set(readings.filter(({ file }) => file === reading.file).map(({ scope }) => scope));
  return reading.causes.map((cause) => ({ reading, cause, scopes }));
});
/** The cause this one says again: the one of an earlier page that it names, or the latest under its title. Only pages that were read in one scope say what another said. */
function saysAgain(found: readonly Found[], { reading, cause, scopes }: Found): Found | undefined {
  const earlier = found.slice(0, found.findIndex((one) => one.reading === reading)).filter((one) => !one.scopes.isDisjointFrom(scopes));
  const { restates, title } = cause;
  return earlier.findLast((one) => (restates === null ? one.cause.title === title : one.reading.file === restates.file && one.cause.cause === restates.cause));
}
/** The same cause where it was said first. */
function firstSaid(found: readonly Found[], one: Found): Found {
  const earlier = saysAgain(found, one);
  return earlier === undefined ? one : firstSaid(found, earlier);
}
/** Whether a fix landed that the cause's own reading did not see: one of the cause, or of an earlier one that it says again. */
function isFixed(found: readonly Found[], one: Found, branch: Branch): boolean {
  const { commit: seen } = one.reading;
  const isFixedAs = (earlier: Found | undefined): boolean => earlier !== undefined
    && (earlier.cause.fixes.some(({ commit }) => commit !== seen && holds(branch, commit, seen)) || isFixedAs(saysAgain(found, earlier)));
  return fixedSince(one.cause, seen, branch) || isFixedAs(saysAgain(found, one));
}

/**
 * The same links, where a cause that is said again has what was decided of it before, until something is decided of it anew. A question to
 * the principal about one of them is about each.
 */
export function withEarlierDecisions(links: readonly ReviewLink[]): readonly ReviewLink[] {
  const found = foundIn(readingsIn(links));
  const decidedBefore = (one: Found): Pick<RecordedCause, "resolution" | "decidedOn"> => {
    const earlier = one.cause.resolution === null ? saysAgain(found, one) : undefined;
    return earlier === undefined ? { resolution: one.cause.resolution, decidedOn: one.cause.decidedOn } : decidedBefore(earlier);
  };
  const known = new Map(found.map((one) => {
    const first = firstSaid(found, one);
    const asked = one.cause.asked ?? found.find((other) => other.cause.asked !== null && firstSaid(found, other) === first)?.cause.asked ?? null;
    return [causeName(one.reading, one.cause), { ...decidedBefore(one), asked }] as const;
  }));
  return links.map((link) => link.is === "waiver" ? link : {
    is: "reading", reading: { ...link.reading, causes: link.reading.causes.map((cause) => ({ ...cause, ...known.get(causeName(link.reading, cause)) })) },
  });
}

/** The pages the principal's last waiver of the question answers: those that were read before it and not since, until a reading fails again. */
function waivedIn(links: readonly ReviewLink[]): readonly Reading[] {
  const since = readingsIn(links.slice(links.findLastIndex(({ is }) => is === "waiver") + 1));
  return since.length === readingsIn(links).length || since.some(isFailing) ? [] : pagesIn(readingsIn(links)).filter((page) => !since.includes(page));
}

/** Whether every fix of the readings that failed had landed in the code this one read. One that landed later was read by nobody. */
const confirms = (reading: Reading, failed: readonly Reading[], branch: Branch): boolean =>
  failed.every(({ causes }) => causes.every(({ fixes }) => fixes.every(({ commit }) => holds(branch, reading.commit, commit) || !holds(branch, commit, reading.commit))));

/**
 * Where a question stands at the head of the branch. The newest link decides: a reading that fails holds it, and a reading or a waiver
 * that does not covers the code up to its own commit, and past it what needs no reading. A passing reading answers an earlier one that
 * failed only where it read the fixes.
 */
export function questionState({ links: recorded, wholeToo, branch }: ReviewedQuestion): QuestionState {
  const links = withEarlierDecisions(recorded);
  const newest = links.at(-1);
  if (newest === undefined) return { is: "not-read" };
  const readings = readingsIn(links);
  const failed = readings.filter(isFailing);
  const failing = (by: Reading): QuestionState => ({ is: "failing", by, waits: waits(by, branch) });

  const lastFailed = failed.at(-1);
  const answered = newest.is === "waiver" || (!isFailing(newest.reading) && confirms(newest.reading, failed, branch));
  if (!answered) return failing(newest.is === "reading" && isFailing(newest.reading) ? newest.reading : lastFailed ?? newest.reading);

  if (wholeToo) {
    const whole = links.findLast((link) => link.is === "waiver" || link.reading.scope === "whole");
    if (whole === undefined) return { is: "not-read" };
    // Once each of its causes is answered, a later reading of the fixes alone confirms a whole one.
    if (whole.is === "reading" && isFailing(whole.reading) && waits(whole.reading, branch) !== "confirming-reading") return failing(whole.reading);
  }

  const after = newest.is === "waiver" ? newest.by.commit : newest.reading.commit;
  const unread = between(branch, after)?.filter((commit) => !needsNoReading(commit, newest.is)) ?? null;
  if (unread?.length === 0) return { is: "covered" };
  return { is: "not-covered", after, owes: unread?.every(({ changes }) => changes === "release-documents") === true ? "release-check" : "reading" };
}

/** A question, and whether nobody can read the page of its newest reading any more. */
export interface QuestionAsRead extends ReviewedQuestion {
  readonly isUnread: boolean;
}
/**
 * Where a question stands for the work that waits on it. What its newest reading came to is said by that one's page with the decisions on
 * its causes, so without the page it is not known, whatever result the record gives it. The principal's waiver answers every page before it.
 */
export const questionNow = (question: QuestionAsRead): QuestionState | { readonly is: "not-known" } =>
  question.isUnread && question.links.at(-1)?.is === "reading" ? { is: "not-known" } : questionState(question);

/** A cause of a question that still counts. Each stands once. */
export interface StandingCause {
  readonly reading: Reading;
  readonly cause: RecordedCause;
  readonly state: CauseState;
  /** Whether the principal's waiver of the question answers it. It does until a reading fails again. */
  readonly waived: boolean;
}

/**
 * A later reading of the same scope takes the place of an earlier one. What the earlier one found still counts, unless the later one says
 * it again, by naming it or under the same title, or it was fixed, waived, or given up as a known limit.
 */
export function standingCauses({ links: recorded, branch }: Pick<ReviewedQuestion, "links" | "branch">): readonly StandingCause[] {
  const links = withEarlierDecisions(recorded);
  const waived = new Set(waivedIn(links));
  const readings = readingsIn(links);
  const found = foundIn(readings);

  const saidAgain = new Set(found.map((one) => saysAgain(found, one)?.cause));

  return found.flatMap((one): readonly StandingCause[] => {
    const { reading, cause, scopes } = one;
    const state = isFixed(found, one, branch) ? "fixed" : decisionOn(cause);
    const replaced = readings.slice(readings.indexOf(reading) + 1).some(({ scope }) => scopes.has(scope));
    // A cause that changed after it was given up is undecided while its page is the newest. Once a later reading does not say it again, it stays given up.
    const givenUp = cause.asked === null && cause.resolution !== null && cause.resolution.resolution !== "fix";
    const settled = state === "fixed" || givenUp || waived.has(reading);
    return replaced && (settled || saidAgain.has(cause)) ? [] : [{ reading, cause, state, waived: waived.has(reading) }];
  });
}

// ---- the criteria a review refutes

export interface Refutation {
  readonly criterion: string;
  readonly by: Reading;
}

/** What a later reading has to hold before it answers what one cause showed. */
interface Answer {
  /** Code has to have come after each of these commits, at which the cause was last seen. */
  readonly past: readonly Id<"commit">[];
  readonly fixes: readonly Id<"commit">[];
}
/** Null while the cause is not fixed where it was said last: a fix after which a reading says it again did not hold. */
function answerTo(found: readonly Found[], cause: Found, branch: Branch): Answer | null {
  const first = firstSaid(found, cause);
  const same = found.filter((one) => firstSaid(found, one) === first);
  const last = same.filter((one) => !same.some((other) => saysAgain(found, other) === one));
  if (!last.every((one) => isFixed(found, one, branch))) return null;
  return { past: last.map(({ reading }) => reading.commit), fixes: same.flatMap((one) => one.cause.fixes.map(({ commit }) => commit)) };
}

/**
 * The criteria that reviews refuted and no later review has answered, by the readings of every question. Evidence answers none. A later
 * reading does where code was committed after the one that refuted, it holds the fix of every cause that refutes the criterion, and it
 * speaks of it: where the review gave the criterion a word of its own, the later one gives it another or passes the whole with no word on
 * any; where only a cause names it, any later reading of the question does. The causes are those the refuting page gave, in each of its
 * readings. Whether one still counts as work to do is not asked: a cause that was given up as a known limit has no fix, and the criterion
 * is then released not met.
 */
export function standingRefutations(readings: readonly Reading[], branch: Branch): readonly Refutation[] {
  const refuted = readings.flatMap((by) =>
    [...new Set([...by.causes.flatMap(({ refutes }) => refutes), ...by.criterionResults.filter(({ result }) => result === "refuted").map(({ criterion }) => criterion)])]
      .map((criterion): Refutation => ({ criterion, by })));
  // Said again by a later reading on the same page it is one refutation, as that page now has it.
  const newest = refuted.filter((one, at) => !refuted.slice(at + 1).some((other) => other.criterion === one.criterion && other.by.file === one.by.file));

  return newest.filter(({ criterion, by }) => {
    const ofQuestion = readings.filter(({ question }) => question === by.question);
    const found = foundIn(ofQuestion, ofQuestion);
    const own = found.filter(({ reading, cause }) => reading.file === by.file && cause.refutes.includes(criterion)).map((cause) => answerTo(found, cause, branch));
    const answers = own.filter((one) => one !== null);
    if (answers.length < own.length) return true;
    const past = [by.commit, ...answers.flatMap((one) => one.past)];
    const fixes = answers.flatMap((one) => one.fixes);
    const hasCodeSince = ({ commit }: Reading, since: Id<"commit">): boolean => between(branch, since, commit)?.some((one) => !needsNoReading(one, "reading")) === true;
    const gaveItAWord = by.criterionResults.some((criterionResult) => criterionResult.criterion === criterion && criterionResult.result === "refuted");
    return !readings.some((later) => {
      const speaks = gaveItAWord
        ? later.criterionResults.some((criterionResult) => criterionResult.criterion === criterion && criterionResult.result !== "refuted")
          || (later.question === by.question && later.result === "pass" && later.scope === "whole" && later.criterionResults.length === 0)
        : later.question === by.question;
      return later !== by && speaks && past.every((since) => hasCodeSince(later, since)) && fixes.every((fix) => holds(branch, later.commit, fix));
    });
  });
}

/**
 * What the evidence reviews say of a criterion at the head of the branch, which stands beside its state. A waiver ends a refutation and
 * evidence shows the criterion again, while the review that refuted it is unanswered: the state alone would hide that. The newest word on
 * the criterion counts, or the result of a later review that gave no criterion a word. Null where no such review covers the head.
 */
export function wordOfTheEvidenceReview(criterion: string, readings: readonly Reading[], branch: Branch, refutes: readonly Refutation[]): CriterionResult | null {
  if (refutes.some((one) => one.criterion === criterion)) return "refuted";
  const covering = readings.filter(({ question, commit }) => question === "evidence" && between(branch, commit)?.every((one) => needsNoReading(one, "reading")) === true);
  const newest = covering.findLast(({ criterionResults }) => criterionResults.length === 0 || criterionResults.some((criterionResult) => criterionResult.criterion === criterion));
  if (newest === undefined) return null;
  const own = newest.criterionResults.findLast((criterionResult) => criterionResult.criterion === criterion);
  if (own !== undefined) return own.result;
  return newest.result === "pass" ? "confirmed" : newest.result === "fail" ? "refuted" : null;
}

/** A criterion, where it stands, and what was said of it beside the evidence. */
export interface JudgedCriterion {
  readonly step: Step;
  readonly rigor: Rigor;
  readonly tier: TestTier;
  readonly state: CriterionState["is"];
  readonly word: CriterionResult | null;
  /** Whether the principal said in answer to a question that they saw it. */
  readonly seenByThePrincipal: boolean;
}

/**
 * What a criterion still waits on beside its evidence. From the step of the reviews on it is the evidence review's word, whatever that
 * is; from the release on, a word that confirms it or the principal's ruling. At single rigor no separate agent reads the evidence.
 */
export function wordOwed({ step, rigor, tier, state, word, seenByThePrincipal }: JudgedCriterion): "nothing" | "word-of-the-review" | "ruling" {
  if (rigor === "single" || step < 6 || state === "waived") return "nothing";
  if (tier === "measured" && state === "shown") return "nothing";
  if (step < 8) return word === null || word === "waived" ? (tier === "human" && seenByThePrincipal ? "nothing" : "word-of-the-review") : "nothing";
  if (tier === "human") return seenByThePrincipal && (word === null || word === "confirmed") ? "nothing" : "ruling";
  return word === "confirmed" ? "nothing" : "ruling";
}

/** Whether an evidence review found the criterion met and named this test beside it, so that the test may stand for it. */
export const confirmsTheTest = ({ criterion, test, readings }: { readonly criterion: string; readonly test: NamedTest; readonly readings: readonly Reading[] }): boolean =>
  readings.some(({ question, criterionResults }) => question === "evidence"
    && criterionResults.some((criterionResult) => criterionResult.criterion === criterion && criterionResult.result === "confirmed" && criterionResult.test !== null && isSameTest(criterionResult.test, test)));

// ---- how often a question is read

/** A question is read in full this often, and then over its fixes alone. Each pass the principal grants admits one more. */
const FULL_READINGS = 2;
export interface FullReadings {
  readonly made: number;
  readonly atMost: number;
}
/**
 * How often a question will have been read in full, with this reading counted. One that starts where an earlier reading of it ended reads
 * only what came since. Several full readings of one commit are one. Null where this reading adds none.
 */
export function fullReadings(earlier: readonly Pick<Reading, "from" | "commit">[], one: Pick<Reading, "from" | "commit">, granted: number): FullReadings | null {
  const isFull = ({ from }: Pick<Reading, "from">, before: readonly Pick<Reading, "commit">[]): boolean => !before.some(({ commit }) => commit === from.commit);
  const full = new Set(earlier.filter((reading, at) => isFull(reading, earlier.slice(0, at))).map(({ commit }) => commit));
  return isFull(one, earlier) && !full.has(one.commit) ? { made: full.size + 1, atMost: FULL_READINGS + granted } : null;
}

/** Why the last fixes missed, and what the next ones change: written down once a question failed again after its fixes. */
export interface Diagnosis {
  readonly question: ReviewQuestion;
  readonly at: Timestamp;
}
/** So many diagnoses a question has before the principal is asked. Each pass they grant admits one more. */
const DIAGNOSES = 3;

/** How a question goes round between its readings and its fixes. */
export interface ReviewLoop {
  readonly question: ReviewQuestion;
  readonly newest: Reading | null;
  /** The newest reading, where it failed after an earlier one had. Null where the fixes of a first failure are owed, or nothing is. */
  readonly again: { readonly reading: Reading; readonly earlier: Reading } | null;
  /** Whether that reading was followed by a diagnosis. */
  readonly diagnosed: boolean;
  readonly diagnoses: number;
  readonly atMost: number;
  /** Whether the principal waived the question and no reading has failed since. */
  readonly waived: boolean;
}
export function reviewLoop({ question, links: recorded }: Pick<ReviewedQuestion, "question" | "links">, diagnoses: readonly Diagnosis[], granted: number): ReviewLoop {
  const links = withEarlierDecisions(recorded);
  const readings = readingsIn(links);
  const failed = readings.filter((reading) => resultNow(reading) === "fail");
  const newest = readings.at(-1);
  const earlier = newest === failed.at(-1) ? failed.findLast(({ file, commit }) => file !== newest?.file || commit !== newest.commit) : undefined;
  const again = newest === undefined || earlier === undefined ? null : { reading: newest, earlier };
  const own = diagnoses.filter((one) => one.question === question);
  return {
    question, newest: newest ?? null, again, diagnosed: again !== null && own.some(({ at }) => at >= again.reading.at), diagnoses: own.length, atMost: DIAGNOSES + granted,
    waived: waivedIn(links).length > 0,
  };
}
/** Whether only the principal can carry the question on: every pass is used, and the newest failure has no diagnosis. */
export const passesAreSpent = ({ again, diagnosed, diagnoses, atMost }: ReviewLoop): boolean => again !== null && !diagnosed && diagnoses >= atMost;

// ---- what a review waits on

/** What is under way for a question whose review has not passed. */
export interface WaitingReview {
  readonly question: ReviewQuestion;
  readonly loop: ReviewLoop;
  /** A page that holds its result and is not in the record. */
  readonly unrecorded: { readonly file: string; readonly reviewer: string } | null;
  /** The causes of its readings that did not pass, with the tasks made for each. A dropped task is none. */
  readonly causes: readonly (StandingCause & { readonly tasks: readonly { readonly task: TaskId; readonly landed: boolean }[] })[];
  /** An open decision that holds the task of the next reading back. */
  readonly heldBy: DecisionId | null;
  /** Whether the plan has full test runs. Without them nothing shows that a landed fix holds. */
  readonly fullTestRuns: boolean;
}

/** What the orchestrator does next for a question. `of` is what it does it to. */
export interface NextForAReview {
  readonly next:
    | "ask-the-principal" | "record-the-reading" | "decide-the-causes" | "diagnose" | "make-fix-tasks" | "wait-for-the-tasks" | "wait-for-a-full-test-run"
    | "wait-for-a-ruling" | "have-it-read-again" | "have-it-read";
  readonly of: readonly string[];
}

const each = (names: readonly string[]): readonly string[] => [...new Set(names)];

export function nextForAReview({ loop, unrecorded, causes, heldBy, fullTestRuns }: WaitingReview): NextForAReview {
  const next = (what: NextForAReview["next"], of: readonly string[] = []): NextForAReview => ({ next: what, of: each(of) });
  if (passesAreSpent(loop)) return next("ask-the-principal");
  if (unrecorded !== null) return next("record-the-reading", [unrecorded.file]);

  const open = causes.filter(({ state }) => state === "undecided" || state === "to-fix");
  const without = open.filter(({ cause, waived, tasks }) => tasks.length === 0 && !waived && !cause.waived);
  const undecided = without.filter(({ state }) => state === "undecided");
  if (undecided.length > 0) return next("decide-the-causes", undecided.map(({ reading, cause }) => causeName(reading, cause)));
  if (without.length > 0) return loop.again !== null && !loop.diagnosed ? next("diagnose") : next("make-fix-tasks", without.slice(0, 1).map(({ reading }) => reading.file));
  const made = open.flatMap(({ tasks }) => tasks);
  const working = made.filter(({ landed }) => !landed);
  if (working.length > 0) return next("wait-for-the-tasks", working.map(({ task }) => task));
  if (made.length > 0) return fullTestRuns ? next("wait-for-a-full-test-run", made.map(({ task }) => task)) : next("ask-the-principal");

  const asked = causes.flatMap(({ cause, state }) => (state === "asked" && cause.asked !== null ? [cause.asked] : []));
  if (asked.length > 0) return next("wait-for-a-ruling", asked.slice(-1));
  const { newest } = loop;
  if (newest === null) return next("have-it-read");
  const answered = !isFailing(newest) || causes.some(({ cause, state, waived }) => state === "fixed" || waived || cause.waived);
  if (!answered) return next("ask-the-principal");
  return heldBy === null ? next("have-it-read-again", [newest.file]) : next("wait-for-a-ruling", [heldBy]);
}

// ---- who reads what

/** One question of the reviews a plan asks for. */
export interface DealtQuestion {
  readonly question: ReviewQuestion;
  readonly role: Reader;
  readonly scopes: readonly ReviewScope[];
}

/** The code is read once more as a whole where the scale asks for it. */
export function dealtQuestions({ rigor, scale }: { readonly rigor: Rigor; readonly scale: Scale }): readonly DealtQuestion[] {
  const ofTheCode: readonly ReviewScope[] = SCALE_PROFILES[scale].wholeReviewed ? ["piece", "whole"] : ["piece"];
  const readers = readersAt(rigor);
  return REVIEW_QUESTIONS.map((question) => ({ question, role: readers[question], scopes: question === "evidence" ? ["piece"] : ofTheCode }));
}
