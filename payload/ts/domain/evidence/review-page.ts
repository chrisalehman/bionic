// The page a reviewer wrote: what its lines say as they were read, what is wrong with them, and the review they give. The page is read
// again wherever a review is judged, by the file and the digest its entry names: a page with another digest is not that review.
import type { Id } from "../../core/ids.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { CausePart, ReadingLines } from "../../formats/documents/review-page.ts";
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import { testInWords } from "../plan/criteria.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import { type CriterionResult, criterionResultIn, type NamedTest } from "./criterion.ts";
import type { Reach, ReviewResult, Severity } from "./types.ts";

// ---- as it was read

/** A commit as somebody wrote it, and the commit git found under that name. Null where it found none. */
export interface WrittenCommit {
  readonly written: string;
  readonly commit: Id<"commit"> | null;
}
/** A commit is written by the whole of its id or by no fewer letters than these of its beginning. */
export const SHORTEST = 7;
export const isShortOf = (written: string, commit: Id<"commit">): boolean => written.length >= SHORTEST && commit.startsWith(written.toLowerCase());

/** The last reading of a review's page, with what its names stand for. */
export interface ReviewAsRead extends Omit<ReadingLines, "range" | "criterionResults"> {
  readonly file: string;
  /**
   * The ranges that were read, the oldest first. A later reading of the same reviewer's is added below the earlier one and opens with its
   * own range. Null where the line names no range. All that stands below is of the last.
   */
  readonly ranges: readonly ({ readonly from: WrittenCommit; readonly to: WrittenCommit } | null)[];
  /** What it says of each criterion, and the test it names beside that. */
  readonly criterionResults: readonly { readonly criterion: string; readonly says: string; readonly test: NamedTest | null }[];
  /** A cause it restates is given by the file of the earlier review, as its entry names it, a number sign and the number. */
  readonly parts: ReadingLines["parts"];
}

/** What the names on a page stand for, which the page alone does not say. */
export interface NamesOnAPage {
  readonly commitOf: (written: string) => Id<"commit"> | null;
  /** The file of another review, as its entry names it. */
  readonly fileOf: (written: string) => string;
  /** The tests that a criterion may be shown by. */
  readonly tests: readonly NamedTest[];
}

/** Whether a line names this test whole, by its file and its title. A longer title is another test. The marks of code about a word are no part of it. */
function namesWhole(line: string, named: NamedTest): boolean {
  const [words, test] = [line.replaceAll("`", ""), testInWords(named).replaceAll("`", "")];
  return words.split(test).slice(1).some((after) => !/^[A-Za-z0-9_-]/.test(after));
}

/** The readings a page holds, the oldest first, as the last of them. Null where it holds none. */
export function reviewAsRead(file: string, readings: readonly ReadingLines[], { commitOf, fileOf, tests }: NamesOnAPage): ReviewAsRead | null {
  const last = readings.at(-1);
  if (last === undefined) return null;
  const { range: _, criterionResults, parts, ...lines } = last;
  const commit = (written: string): WrittenCommit => ({ written, commit: commitOf(written) });
  return {
    ...lines, file,
    ranges: readings.map(({ range }) => (range === null ? null : { from: commit(range.from), to: commit(range.to) })),
    criterionResults: criterionResults.map(({ criterion, says, line }) => ({ criterion, says, test: tests.find((test) => namesWhole(line, test)) ?? null })),
    parts: parts.map(({ cause, name, says }) => ({ cause, name, says: name === "restates" && says.includes("#") ? `${fileOf(says.slice(0, says.lastIndexOf("#")))}${says.slice(says.lastIndexOf("#"))}` : says })),
  };
}

/** What the reviewer was asked. */
export interface AskedReview {
  readonly question: ReviewQuestion;
  /** Whether it was given the scale of severities. Such a review rates causes, and what becomes of each is decided afterwards. */
  readonly rates: boolean;
  /** The checks of the page on structure, and the calls its brief listed. Only a structure review answers them. */
  readonly checks: readonly string[];
  readonly calls: readonly string[];
}

// ---- what it says

export const REVIEW_RESULTS = ["pass", "flag", "fail"] as const satisfies readonly ReviewResult[];
export const SEVERITIES = ["S1", "S2", "S3", "S4"] as const satisfies readonly Severity[];
export const REACHES = ["on", "off"] as const satisfies readonly Reach[];
/** Whether it read one piece of the work, or the whole from where the run began. */
export const SCOPES = ["piece", "whole"] as const;
export type ReviewScope = (typeof SCOPES)[number];

/** What a page says of one cause. */
export interface WrittenCause {
  readonly cause: number;
  readonly severity: Severity;
  readonly reach: Reach;
  readonly title: string;
  /** What goes wrong for a person, as the known limits of a release would tell it. */
  readonly sentence: string;
  /** Whether an agent could do this harm by plain mistake. */
  readonly byMistake: boolean;
  /** The files it is seen in, each once. */
  readonly files: readonly string[];
  /** The criteria it shows not to be met. */
  readonly refutes: readonly string[];
  /** The cause of an earlier review that this is again. */
  readonly restates: { readonly file: string; readonly cause: number } | null;
}

export interface ResultOfCriterion {
  readonly criterion: string;
  readonly result: CriterionResult;
  readonly test: NamedTest | null;
}

/** A page with no fault. */
export interface ReviewPage {
  readonly question: ReviewQuestion;
  readonly result: ReviewResult;
  readonly scope: ReviewScope;
  /** The commits it read: from the one, without it, to the other. */
  readonly from: WrittenCommit;
  readonly to: WrittenCommit;
  readonly criterionResults: readonly ResultOfCriterion[];
  readonly causes: readonly WrittenCause[];
}
/** What stands for the page of a reading where nobody can read it any more: what it found is not known, so it passed nothing. */
export const pageNotRead = (question: ReviewQuestion, commit: Id<"commit">): ReviewPage =>
  ({ question, result: "fail", scope: "piece", from: { written: commit, commit }, to: { written: commit, commit }, criterionResults: [], causes: [] });

/** What a review says in one of a few given words. */
type ReviewWord = ReviewQuestion | (typeof REVIEW_RESULTS)[number] | (typeof SCOPES)[number] | Severity | Reach;
/** A word as the one of a list that it is. */
export const oneOf = <One extends ReviewWord>(known: readonly One[], says: string): One | undefined => known.find((one) => one === says);
const isNumber = (words: string): boolean => /^[1-9]\d*$/.test(words);
/** The criteria these lines say are refuted, each once. */
const refutedIn = (parts: ReviewAsRead["parts"]): readonly string[] => [...new Set(parts.filter(({ name }) => name === "refutes").map(({ says }) => says))];
/** The first that stands there again. */
const twiceIn = (names: readonly string[]): string | undefined => names.find((name, at) => names.indexOf(name) !== at);

// ---- what is wrong with it

export type HeadFault = "no-range" | "starts-elsewhere" | "line-twice" | "line-missing" | "unknown-word" | "other-question";
/** `of` is the line the fault is in, `says` what stands there and `against` what it was held against, each empty where there is none. */
export interface Fault<Why extends string> {
  readonly fault: Why;
  readonly of: string;
  readonly says: string;
  readonly against: string;
}
const fault = <Why extends string>(why: Why, of = "", says = "", against = ""): Fault<Why> => ({ fault: why, of, says, against });

const HEAD_LINES = { question: REVIEW_QUESTIONS, result: REVIEW_RESULTS, scope: SCOPES } as const;
/** A review that rates causes never says that it failed: that is for those who decide on the causes. */
const wordsFor = (name: keyof typeof HEAD_LINES, rates: boolean): readonly string[] =>
  name === "result" && rates ? REVIEW_RESULTS.filter((result) => result !== "fail") : HEAD_LINES[name];

/** What stops the page from saying what was read, by which question, and what came of it. */
export function headFault({ ranges, head, answers }: ReviewAsRead, { question, rates }: AskedReview): Fault<HeadFault> | null {
  const last = ranges.at(-1) ?? null;
  if (last === null) return fault("no-range");
  for (const [at, range] of ranges.entries()) {
    const before = ranges[at - 1] ?? null;
    // Of a name git knows no commit by, nothing is said here: that range is refused for the name.
    if (range === null || before === null || range.from.commit === null || before.to.commit === null) continue;
    if (range.from.commit !== before.to.commit) return fault("starts-elsewhere", "", range.from.written, before.to.written);
  }
  const twice = twiceIn([...head.map(({ name }) => name), ...answers.map(({ of, id }) => `${of} ${id}`)]);
  if (twice !== undefined) return fault("line-twice", twice);
  for (const name of ["question", "result", "scope"] as const) {
    const says = head.find((line) => line.name === name)?.says ?? "";
    const known = wordsFor(name, rates);
    if (isBlank(says)) return fault("line-missing", name, "", known.join(", "));
    // A word that a rating review may not use is a word all the same, and is held against what it found.
    if (!HEAD_LINES[name].some((word) => word === says)) return fault("unknown-word", name, says, known.join(", "));
    if (name === "question" && says !== question) return fault("other-question", name, says, question);
  }
  return null;
}

const ANSWERS = { check: ["PASS", "FLAG", "FAIL", "n/a"], call: ["PASS", "FAIL", "n/a"] } as const;

/** The checks and the calls a structure review has not answered with a known answer and its reason. */
export function unanswered({ answers }: ReviewAsRead, { question, checks, calls }: AskedReview): { readonly checks: readonly string[]; readonly calls: readonly string[] } {
  const open = (of: keyof typeof ANSWERS, asked: readonly string[]): readonly string[] =>
    asked.filter((id) => !answers.some((one) => one.of === of && one.id === id && ANSWERS[of].some((answer) => answer === one.answer) && !isBlank(one.reason)));
  return question === "structure" ? { checks: open("check", checks), calls: open("call", calls) } : { checks: [], calls: [] };
}

export type CauseFault =
  | "no-count" | "count-twice" | "count-is-no-number" | "older-line"
  | "no-number" | "cause-twice" | "no-severity" | "no-reach" | "no-title"
  | "place-of-no-cause" | "place-is-rated" | "no-place" | "nothing-seen"
  | "part-says-nothing" | "neither-yes-nor-no" | "part-twice"
  | "other-count" | "part-of-no-cause" | "part-missing";

const PLACE = /^(\S+):\d+$/;
/** What a cause is told by. The command that shows it is asked only of one that is seen in a file. */
const PARTS_OF_A_CAUSE = ["met-by", "by-mistake", "sentence"] as const satisfies readonly CausePart[];
const ONCE: ReadonlySet<CausePart> = new Set(PARTS_OF_A_CAUSE);

/** What stops a cause from being told whole, in a review that rates causes. */
export function causeFault({ counts, causes, places, parts, older }: ReviewAsRead): Fault<CauseFault> | null {
  const [count, again] = counts;
  if (count === undefined) return fault("no-count");
  if (again !== undefined) return fault("count-twice", "", again);
  if (!/^\d+$/.test(count)) return fault("count-is-no-number", "", count);
  const [old] = older;
  if (old !== undefined) return fault("older-line", "", old);

  const known = new Set<string>();
  for (const { cause, severity, reach, title } of causes) {
    if (!isNumber(cause)) return fault("no-number", cause, title);
    if (known.has(cause)) return fault("cause-twice", cause);
    if (oneOf(SEVERITIES, severity) === undefined) return fault("no-severity", cause, severity, SEVERITIES.join(", "));
    if (oneOf(REACHES, reach) === undefined) return fault("no-reach", cause, reach, REACHES.join(", "));
    if (isBlank(title)) return fault("no-title", cause);
    known.add(cause);
  }
  for (const { cause, place, seen } of places) {
    if (!known.has(cause)) return fault("place-of-no-cause", cause, place);
    if (oneOf(SEVERITIES, place) !== undefined) return fault("place-is-rated", cause, place);
    if (place !== "-" && !PLACE.test(place)) return fault("no-place", cause, place);
    if (isBlank(seen)) return fault("nothing-seen", cause, place);
  }
  const told = new Set<string>();
  for (const { cause, name, says } of parts) {
    if (isBlank(says)) return fault("part-says-nothing", cause, name);
    if (name === "by-mistake" && says !== "yes" && says !== "no") return fault("neither-yes-nor-no", cause, says);
    if (ONCE.has(name) && told.has(`${name} ${cause}`)) return fault("part-twice", cause, name);
    told.add(`${name} ${cause}`);
  }
  if (Number(count) !== causes.length) return fault("other-count", "", count, String(causes.length));
  const stray = parts.find(({ cause }) => !known.has(cause));
  if (stray !== undefined) return fault("part-of-no-cause", stray.cause, stray.name);
  for (const { cause } of causes) {
    const seenAt = places.filter((one) => one.cause === cause);
    if (seenAt.length === 0) return fault("part-missing", cause, "finding");
    const missing = [...PARTS_OF_A_CAUSE, ...(seenAt.some(({ place }) => place !== "-") ? ["shown"] as const : [])].find((name) => !told.has(`${name} ${cause}`));
    if (missing !== undefined) return fault("part-missing", cause, missing);
  }
  return null;
}

export type ResultFault = "other-result" | "check-says-worse" | "check-fails" | "no-check-flagged" | "check-flagged-for-nothing";

/** What its own checks and causes say against the result it gives. */
export function resultFault({ head, answers, causes }: ReviewAsRead, { question, rates }: AskedReview): Fault<ResultFault> | null {
  const result = head.find(({ name }) => name === "result")?.says ?? "";
  const answered = (answer: string): string | undefined => (question === "structure" ? answers.find((one) => one.of === "check" && one.answer === answer)?.id : undefined);
  const [fails, flags] = [answered("FAIL"), answered("FLAG")];
  if (!rates) {
    if (fails !== undefined && result !== "fail") return fault("check-says-worse", fails, "FAIL", result);
    return flags !== undefined && result === "pass" ? fault("check-says-worse", flags, "FLAG", result) : null;
  }
  const found = causes.length > 0;
  const own = found ? "flag" : "pass";
  if (result !== own) return fault("other-result", "", result, own);
  if (question !== "structure") return null;
  if (fails !== undefined) return fault("check-fails", fails, "FAIL", found ? "FLAG" : "PASS");
  if (found) return flags === undefined ? fault("no-check-flagged") : null;
  return flags === undefined ? null : fault("check-flagged-for-nothing", flags, "FLAG", "PASS");
}

/** The criteria that an evidence review says are refuted while none of its causes shows one. */
export function refutedByNoCause({ criterionResults, parts }: ReviewAsRead, { question }: AskedReview): readonly string[] {
  if (question !== "evidence") return [];
  const shown = new Set(refutedIn(parts));
  return [...new Set(criterionResults.filter(({ says }) => criterionResultIn(says) === "refuted").map(({ criterion }) => criterion))].filter((criterion) => !shown.has(criterion));
}

// ---- the review it gives

function restatedIn(says: string | undefined): WrittenCause["restates"] {
  const [, file, cause] = /^(.+)#([1-9]\d*)$/.exec(says ?? "") ?? [];
  return file === undefined ? null : { file, cause: Number(cause) };
}

/** What the page says, and null where it has a fault. */
export function reviewPage(read: ReviewAsRead, asked: AskedReview): ReviewPage | null {
  if (headFault(read, asked) !== null || (asked.rates && causeFault(read) !== null) || resultFault(read, asked) !== null) return null;
  const range = read.ranges.at(-1) ?? null;
  const says = (name: "result" | "scope"): string => read.head.find((line) => line.name === name)?.says ?? "";
  const [result, scope] = [oneOf(REVIEW_RESULTS, says("result")), oneOf(SCOPES, says("scope"))];
  if (range === null || result === undefined || scope === undefined) return null;
  // A review that rated nothing by the scale may hold causes all the same. They count where they are told whole.
  const causes = (causeFault(read) === null ? read.causes : []).flatMap(({ cause, severity, reach, title }): readonly WrittenCause[] => {
    const own = read.parts.filter((part) => part.cause === cause);
    const part = (name: CausePart): string | undefined => own.findLast((one) => one.name === name)?.says;
    const [rated, reached] = [oneOf(SEVERITIES, severity), oneOf(REACHES, reach)];
    if (rated === undefined || reached === undefined) return [];
    const files = read.places.filter((one) => one.cause === cause).flatMap(({ place }) => PLACE.exec(place)?.[1] ?? []);
    return [{
      cause: Number(cause), severity: rated, reach: reached, title, sentence: part("sentence") ?? "", byMistake: part("by-mistake") === "yes",
      files: [...new Set(files)], refutes: refutedIn(own), restates: restatedIn(part("restates")),
    }];
  });
  const criterionResults = read.criterionResults.flatMap(({ criterion, says: words, test }): readonly ResultOfCriterion[] => {
    const found = criterionResultIn(words);
    return found === null ? [] : [{ criterion, result: found, test }];
  });
  return { question: asked.question, result, scope, from: range.from, to: range.to, criterionResults, causes };
}
