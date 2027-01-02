// What the record, the pages of its reviews and git say of the questions a plan has reviewed, gathered for the rules that judge where each
// stands. A page that is not there, or is no longer the one that was recorded, makes its reading one that failed: what it found is then
// not known, and a question is never taken for answered on a page nobody can read.
import { consult } from "../core/consult.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { type Digest, digestOf } from "../core/text/digest.ts";
import { byBytes } from "../core/text/order.ts";
import type { NamedTest } from "../domain/evidence/criterion.ts";
import { type AskedReview, type NamesOnAPage, oneOf, pageNotRead, REACHES, REVIEW_RESULTS, type ReviewPage, reviewAsRead, reviewPage, SEVERITIES, type WrittenCause } from "../domain/evidence/review-page.ts";
import { type Branch, type BranchCommit, dealtQuestions, type LandedFix, type Reading, type RecordedCause, type QuestionAsRead, type ReviewLink, saidOfACause } from "../domain/evidence/reviews.ts";
import { refutedCriterionHasItsCause, reviewCauseIsToldWhole, reviewRecordSaysWhatItRead, reviewResultFollowsFromWhatItFound, structureReviewAnswersEveryCheck } from "../domain/evidence/rules.ts";
import type { CommitsSince } from "../domain/evidence/test-runs.ts";
import type { Finding } from "../domain/evidence/types.ts";
import { testNamedIn } from "../domain/plan/criteria.ts";
import type { Plan, ReviewQuestion, Task } from "../domain/plan/types.ts";
import { approvalsNamedBy } from "../domain/plan/waits.ts";
import type { EntryOf, PutDecision, RunState } from "../domain/run/types.ts";
import { type ReadingLines, readingsIn, readReviewPage } from "../formats/documents/review-page.ts";
import { REVIEW_QUESTIONS } from "../formats/documents/tasks-table.ts";
import { sectionsNamed } from "../formats/documents/written-document.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { readBytes } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { resolved } from "../system/paths.ts";
import { type Called, not, openedIn, type ToolAnswer } from "./caller.ts";
import { known } from "./checkout.ts";
import { textsOf } from "./context-pages.ts";
import { ask, tipOfIntegration } from "./git-answers.ts";
import { tried } from "./kept.ts";
import { documentOf, pointedFrom } from "./plan-written.ts";

export interface AskedReviews {
  readonly run: RunState;
  readonly plan: Plan;
  /** The folder of the main checkout. */
  readonly main: string;
  /** The commit the run began from, and what came on the working branch since, the oldest first. Null where git did not say, and then no reading covers any code. */
  readonly branch: { readonly base: Commit; readonly since: Exclude<CommitsSince, string> } | null;
  /** The tests that a criterion may be shown by, as the design names them. */
  readonly tests: readonly NamedTest[];
}

/** Each question the plan asks for, in the order they are dealt, with all that bears on it. */
export async function questionsReviewed(asked: AskedReviews): Promise<readonly QuestionAsRead[]> {
  const { run, plan: { header: { rigor, scale } } } = asked;
  const [branch, readings] = await Promise.all([branchOf(asked), readingsOf(asked)]);
  // What the plan does not say is taken for the most that it could ask.
  return dealtQuestions({ rigor: rigor ?? "double", scale: scale ?? "wave" }).map(({ question, scopes }) => ({
    question, branch, wholeToo: scopes.includes("whole"), links: linksOf(question, readings.map(({ reading }) => reading), run),
    isUnread: readings.findLast(({ reading }) => reading.question === question)?.isRead === false,
  }));
}

function linksOf(question: ReviewQuestion, readings: readonly Reading[], { waivers }: RunState): readonly ReviewLink[] {
  // Of a reading and a waiver of one second the reading counts as the newer, as everywhere a question is judged.
  const links: readonly ReviewLink[] = [
    ...waivers.filter(({ of }) => of === question || of === "all").map((by) => ({ is: "waiver", by }) as const),
    ...readings.filter((reading) => reading.question === question).map((reading) => ({ is: "reading", reading }) as const),
  ];
  const at = (link: ReviewLink): string => (link.is === "reading" ? link.reading.at : link.by.at);
  return links.toSorted((one, other) => byBytes(at(one), at(other)));
}

// ---- the working branch

/** The branch with what takes the need of a reading from a commit. What cannot be told is left out, and the commit is then to be read. */
async function branchOf({ run, plan, main, branch }: AskedReviews): Promise<Branch> {
  if (branch === null) return [];
  const { base, since } = branch;
  const all = [{ commit: base, changes: "prose" as const }, ...since];
  const head = all.at(-1)?.commit ?? base;
  const merges = since.some(({ changes }) => changes !== "prose") ? await cleanMerges({ main, base, head, integration: plan.header.integrationBranch }) : new Set();
  const ordered = orderedLandings(run, plan);
  const passed = releaseChecksIn(run);
  const lastChecked = all.findLastIndex(({ commit }) => passed.get(commit) === true);
  return all.map(({ commit, changes }, at): BranchCommit => ({ commit, changes, checked: at <= lastChecked, is: ordered.has(commit) ? "ordered-landing" : merges.has(commit) ? "clean-merge" : null }));
}

/** Each commit the release check was made at, and whether the last one made there passed. */
export const releaseChecksIn = ({ evidence }: RunState): ReadonlyMap<Commit, boolean> =>
  new Map(evidence.flatMap(({ name, commit, value }) => (name === "release-check" && commit !== null ? [[commit, value === "passed"] as const] : [])));

/** The landings of the tasks that wait on a decision the principal ruled. A ruling of the orchestrator's own orders nothing, and neither does a no. */
function orderedLandings({ tasks, decisions }: RunState, plan: Plan): ReadonlySet<Commit> {
  const ruled = new Set([...decisions.values()].flatMap(({ decision, ruled: by }) => (by !== null && by.direction !== null && by.ruling !== "no" ? [String(decision)] : [])));
  const isOrdered = (task: Task): boolean => approvalsNamedBy(task).some((name) => ruled.has(name));
  return new Set([...plan.tasks.values()].filter(isOrdered).flatMap(({ id }) => landedOf(tasks, id) ?? []));
}
export function landedOf(tasks: RunState["tasks"], task: Task["id"]): Commit | null {
  return landingOf(tasks, task)?.commit ?? null;
}
function landingOf(tasks: RunState["tasks"], task: Task["id"]): EntryOf<RunEntry, "landed"> | null {
  const state = tasks.get(task);
  return state?.is === "landed" ? state.landed : null;
}

/** The merges of the integration branch that hold just what git makes of the two by itself, so that nobody wrote anything in them. */
async function cleanMerges({ main, base, head, integration }: { readonly main: string; readonly base: Commit; readonly head: Commit; readonly integration: string | null }): Promise<ReadonlySet<Commit>> {
  if (integration === null) return new Set();
  const own = await ask(COMMANDS.lineage(main, { from: head, since: base }));
  const merges = own?.filter(({ parents }) => parents.length === 2) ?? [];
  if (merges.length === 0) return new Set();
  // Whether anybody wrote in a merge is asked of git's own making of it, and that is the same for the local branch. So that one counts where the
  // branch of `origin` was never fetched.
  const tip = await tried(tipOfIntegration(main, { branch: integration, neverFetched: "the-local-branch" }));
  const line = !tip.ok || tip.value === null ? null : await ask(COMMANDS.lineage(main, { from: tip.value, since: base }));
  const isOfTheLine = new Set(line?.map(({ commit }) => commit));
  const clean = await Promise.all(merges.map(async ({ commit, tree, parents: [into, from] }): Promise<readonly Commit[]> => {
    if (into === undefined || from === undefined || !isOfTheLine.has(from)) return [];
    return (await ask(COMMANDS.mergedTree(main, { into, commit: from }))) === tree ? [commit] : [];
  }));
  return new Set(clean.flat());
}

// ---- the pages

type Recorded = EntryOf<RunEntry, "review-recorded">;
/** One entry of a review, and what its page said when it was recorded, with the result that was recorded. */
interface ReadEntry {
  readonly entry: Recorded;
  readonly page: ReviewPage;
  /** Whether the page could be read. Where it could not, what stands for it says so of a reading that failed. */
  readonly isRead: boolean;
}
interface ReadReading extends Pick<ReadEntry, "isRead"> {
  readonly reading: Reading;
}

export async function readingsOf(asked: AskedReviews): Promise<readonly ReadReading[]> {
  const { run: { reviews } } = asked;
  const files = [...new Set(reviews.map(({ file }) => file))];
  const pages = new Map(await Promise.all(files.map(async (file) => [file, await versionsOf(file, reviews.filter((one) => one.file === file))] as const)));
  const commitOf = await commitsNamed([...pages.values()].flatMap((versions) => [...versions.values()].flatMap((lines) => lines ?? [])), asked);
  const names: NamesOnAPage = { commitOf, fileOf: (written) => pointedFrom(written, asked), tests: testsOf(asked) };
  const read = reviews.flatMap((entry): readonly ReadEntry[] => {
    // An entry with a question nobody is dealt says nothing of any.
    const question = oneOf(REVIEW_QUESTIONS, entry.question);
    const page = question === undefined ? null : pageOf(entry, question, pages.get(entry.file)?.get(entry) ?? [], names);
    return question === undefined ? [] : [{ entry, page: page ?? pageNotRead(question, entry.commit), isRead: page !== null }];
  });
  return read.map((one) => ({ isRead: one.isRead, reading: readingOf(one, read, asked.run) }));
}

/** The tests of the criteria as they are and as they once were: a review may have been written before the test was corrected. */
export function testsOf({ run, tests }: Pick<AskedReviews, "run" | "tests">): readonly NamedTest[] {
  return [...tests, ...run.criterionTests.flatMap(({ from, to }) => [testNamedIn(from) ?? [], testNamedIn(to) ?? []].flat())];
}

/**
 * What a page held at each entry of it. The file holds the readings as they were added, so the text of an earlier entry is most often the
 * beginning of it. Where an earlier reading was put right since, and the page recorded again, the earlier entry has what the newer text
 * says up to the commit that entry names.
 */
async function versionsOf(file: string, entries: readonly Recorded[]): Promise<ReadonlyMap<Recorded, readonly ReadingLines[] | null>> {
  const contents = await readBytes(file);
  const own = entries.map(({ digest }): readonly ReadingLines[] | null => {
    const page = readReviewPage(contents, digest);
    return page.ok && page.value.found ? page.value.value : null;
  });
  return new Map(entries.map((entry, at) => {
    const later = own.slice(at).find((lines) => lines !== null) ?? null;
    if (own[at] !== null || later === null) return [entry, own[at] ?? null];
    const last = later.findLastIndex(({ range }) => range !== null && isShortOf(range.to, entry.commit));
    return [entry, last < 0 ? null : later.slice(0, last + 1)];
  }));
}

/** A commit is written by the whole of its id or by no fewer letters than these of its beginning. */
const SHORTEST = 7;
const isShortOf = (written: string, commit: Commit): boolean => written.length >= SHORTEST && commit.startsWith(written.toLowerCase());
/** The commits that the ranges of these readings name. Of the branch's own each is known by its beginning; of any other git is asked. */
async function commitsNamed(readings: readonly ReadingLines[], { main, branch }: Pick<AskedReviews, "main" | "branch">): Promise<NamesOnAPage["commitOf"]> {
  const own = branch === null ? [] : [branch.base, ...branch.since.map(({ commit }) => commit)];
  const written = new Set(readings.flatMap(({ range }) => (range === null ? [] : [range.from, range.to])));
  const known = new Map(await Promise.all([...written].map(async (name) => {
    const fits = own.filter((commit) => isShortOf(name, commit));
    const [only] = fits;
    if (only !== undefined && fits.length === 1) return [name, only] as const;
    return [name, /^[0-9a-f]+$/.test(name) && name.length >= SHORTEST ? await ask(COMMANDS.commitAt(main, { name })) : null] as const;
  })));
  return (name) => known.get(name) ?? null;
}

/** Null where it holds no reading, or one with a fault. What was asked of the reviewer beside the question was held against the page when it was recorded. */
function pageOf({ file, result }: Recorded, question: ReviewQuestion, lines: readonly ReadingLines[], names: NamesOnAPage): ReviewPage | null {
  const [read, recorded] = [reviewAsRead(file, lines, names), oneOf(REVIEW_RESULTS, result)];
  const page = read === null ? null : reviewPage(read, { question, rates: false, checks: [], calls: [] });
  return page === null || recorded === undefined ? null : { ...page, result: recorded };
}

// ---- what was recorded of a reading

function readingOf({ entry, page }: ReadEntry, all: readonly ReadEntry[], run: RunState): Reading {
  const findings = run.findings.flatMap((one): readonly Finding[] => {
    const [severity, reach] = [oneOf(SEVERITIES, one.severity), oneOf(REACHES, one.reach)];
    return one.review !== entry.digest || severity === undefined || reach === undefined ? [] : [{ ...one, severity, reach }];
  });
  const own = all.filter((one) => one.entry.file === entry.file);
  return { ...entry, ...page, findings, causes: page.causes.map((cause) => causeOf(cause, entry, own, run)) };
}

/**
 * What a page says of a cause, with what became of it since. A decision takes back what landed before it: whoever decides a cause that a
 * fix had settled says that the fix did not hold. One that lands, or is named, from that moment on counts again.
 */
function causeOf(cause: WrittenCause, entry: Recorded, own: readonly ReadEntry[], run: RunState): RecordedCause {
  const digests = new Set(own.map((one) => one.entry.digest));
  const ofThis = <One extends { readonly review: Recorded["digest"]; readonly cause: number }>(entries: readonly One[]): readonly One[] => saidOfACause(entries, cause.cause, digests);
  const resolutions = ofThis(run.resolutions);
  const resolution = resolutions.at(-1) ?? null;
  const decidedAt = resolution?.at ?? "";
  const landed = (task: Task["id"] | null, is: LandedFix["is"], namedAt = ""): readonly LandedFix[] => {
    const landing = task === null ? null : landingOf(run.tasks, task);
    return task === null || landing === null || (landing.at < decidedAt && namedAt < decidedAt) ? [] : [{ task, commit: landing.commit, is }];
  };
  const toFix = resolutions.findLast((one) => one.resolution === "fix")?.at ?? "";
  return {
    ...cause, review: entry.digest, resolution,
    sentence: ofThis(run.causeSentences).at(-1)?.sentence ?? cause.sentence,
    decidedOn: resolution === null ? null : own.findLast((one) => one.entry.digest === resolution.review)?.page.causes.find((one) => one.cause === cause.cause) ?? null,
    asked: [...run.decisions.values()].findLast(({ ruled, whole }) => ruled === null && ofThis(causesPutIn(whole)).length > 0)?.decision ?? null,
    fixes: [...resolutions.flatMap(({ task }) => landed(task, "made-for-it")), ...ofThis(run.causeLinks).flatMap(({ task, review, at }) => landed(task, review === entry.digest ? "linked" : "made-for-it", at))],
    waived: cause.refutes.length > 0 && cause.refutes.every((criterion) => run.waivers.some(({ of, at }) => of === criterion && at > toFix)),
  };
}

/** The causes that an answer to a decision decides, as the principal was shown them. */
const causesPutIn = (whole: PutDecision["whole"]): readonly { readonly review: Recorded["digest"]; readonly cause: number }[] =>
  whole?.grants.flatMap((grant) => (grant.what === "cause" ? [{ review: grant.review, cause: grant.number }] : [])) ?? [];

// ---- what is recorded where a cause is decided

export interface DecidedCause extends Pick<EntryOf<RunEntry, "cause-resolved">, "resolution" | "reason" | "direction"> {
  readonly cause: Pick<RecordedCause, "review" | "cause" | "refutes">;
  /** What the release tells of it, where it was given with the decision. */
  readonly sentence: string | null;
  /** The head of the working branch. */
  readonly head: Commit;
}
/**
 * The entries of a decision on a cause, in their order. A sentence goes before it, so a decision that stands in the record has the words
 * that were given with it. Where the principal directs that a cause ships, each criterion it refutes is released not met: nobody else lets
 * one go.
 */
export const decisionRecorded = ({ cause: { review, cause, refutes }, resolution, reason, direction, sentence, head }: DecidedCause): readonly RunEntry["entry"][] => [
  ...(sentence === null ? [] : [{ kind: "cause-sentence-given", review, cause, sentence } as const]),
  { kind: "cause-resolved", review, cause, resolution, reason, task: null, direction },
  ...(direction === null || resolution === "fix" ? [] : refutes.map((of) => ({ kind: "waiver-given", of, commit: head, reason, direction } as const))),
];

// ---- a page that is given as a review

const ON_THE_PAGE = [
  reviewRecordSaysWhatItRead, structureReviewAnswersEveryCheck, reviewCauseIsToldWhole, reviewResultFollowsFromWhatItFound, refutedCriterionHasItsCause,
] as const;
/** Of a page that holds no reading the first of these rules says so, which is asked of a reading that holds nothing. */
const NO_READING = readingsIn("reviewed: \n");

export interface GivenPage {
  readonly page: ReviewPage;
  readonly asked: AskedReview;
  /** Of the very bytes that were read. */
  readonly digest: Digest;
}
/**
 * The page in a file, where it can be recorded as a review of the question: whoever looks whether it can asks here as well, so both say the
 * same of it. Where no question is given, the page says which it is. Every reviewer is given the scale, so each rates the causes it found.
 * It throws where the file cannot be read.
 */
export async function reviewGiven(
  file: string, question: ReviewQuestion | null, at: Pick<AskedReviews, "main" | "branch" | "tests"> & Pick<AskedReview, "calls">, called: Pick<Called, "opened">,
): Promise<Result<GivenPage, ToolAnswer>> {
  const contents = await readBytes(file);
  if (!contents.ok || contents.value === null) throw new Error(`${file} was not read: ${contents.ok ? "absent" : contents.error.code}`);
  const digest = digestOf(contents.value);
  const found = readReviewPage(contents, digest);
  const readings = found.ok && found.value.found && found.value.value.length > 0 ? found.value.value : NO_READING;
  const names: NamesOnAPage = { commitOf: await commitsNamed(readings, at), fileOf: (written) => known(resolved(pointedFrom(written, at))), tests: at.tests };
  const page = reviewAsRead(file, readings, names);
  if (page === null) throw new Error(`${file} holds no reading`);
  const said = page.head.find(({ name }) => name === "question")?.says ?? "";
  // A page that names no question that there is gets refused for that line, whichever question it is held against.
  const of = question ?? oneOf(REVIEW_QUESTIONS, said) ?? "evidence";
  const asked: AskedReview = { question: of, rates: true, checks: of === "structure" ? await checksOfStructure() : [], calls: at.calls };
  const refused = consult(ON_THE_PAGE, { page, asked }, openedIn(ON_THE_PAGE, called), "at-first-refusal");
  const says = reviewPage(page, asked);
  return refused.length > 0 || says === null ? failed(not(...refused)) : succeeded({ page: says, asked, digest });
}
/** The checks of the page that a reviewer of the structure is given at its start, by their names. */
async function checksOfStructure(): Promise<readonly string[]> {
  const pages = await textsOf(["checks-structure"]);
  const checks = pages.flatMap(({ text }) => sectionsNamed(documentOf(text), "The checks")).flatMap(({ lines }) => lines.flatMap(({ text }) => /^- \*\*([a-z-]+)\*\* /.exec(text)?.[1] ?? []));
  if (checks.length === 0) throw new Error("the page on the structure names no check");
  return checks;
}
