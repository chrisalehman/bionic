// What the tools on a release do. Each gathers what the rules ask, lets them decide, and only then changes anything. bionic starts no
// command of the project's: the orchestrator types the release check, and what the harness reported of it is read here.
import { isDeepStrictEqual } from "node:util";
import type { RawText } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import { parseId, type TaskId } from "../../core/ids.ts";
import { maskCommand, maskPage, type MaskedText } from "../../core/mask.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { digestOf } from "../../core/text/digest.ts";
import { pathIn } from "../../core/text/paths.ts";
import {
  branchCanTakeAPart, branchOfAPart, CHANGELOG, type EntryPart, partHasItsEntry, partIsWrittenForItsTask, partNeedsNoWriting, partOfAnEntry, reviewsPartFollowsTheApproval,
} from "../../domain/close-out/list-of-changes.ts";
import { correctionChangesDocumentsAlone, correctionChangesTheEntry, correctionFollowsAnApprovedRelease, correctionStaysInItsEntry } from "../../domain/close-out/correction.ts";
import {
  bodyOf, type PullRequestFacts, pullRequestCountsWhatTheRunShows, pullRequestHasATitle, pullRequestPageIsWhole, requestTemplateIn, templateHasItsSections, textOfThePullRequest,
} from "../../domain/close-out/pull-request.ts";
import {
  type AskedWithARelease, askedWithARelease, courseOfARelease, criterionNamesItsRequirement, knownLimitsOfARelease, limitsLetStand, pushCanBeMadeAsTheAccount, recommendationIsOfTheRelease, releaseNamesItsBranches,
  releaseSaysWhatGoesWrong, versionApproved, versionIsThePlans,
} from "../../domain/close-out/release.ts";
import { releaseCheckLeavesItsCopy, releaseCheckOfAVersion, releaseCheckPassed, releaseChangesItsOwnCheck, releaseCheckReadsOneCommit, releaseRangeHoldsCommits } from "../../domain/close-out/release-check.ts";
import type { PullRequestText } from "../../domain/close-out/types.ts";
import type { ToldReview } from "../../domain/close-out/list-of-changes.ts";
import { headPassesItsFullTestRun, releaseFollowsNoFailedReview, releaseHoldsNothingUnread, releaseLeavesNoCauseOpen } from "../../domain/evidence/rules.ts";
import { headState } from "../../domain/evidence/test-runs.ts";
import { STEP_OF_THE_RELEASE } from "../../domain/plan/steps.ts";
import { requirementOf } from "../../domain/report/goals.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import type { RunState } from "../../domain/run/types.ts";
import { releaseIsPutOnceOnlyThePrincipalHoldsIt } from "../../domain/steps/approval-rules.ts";
import { approvalIn, RELEASE } from "../../domain/steps/approvals.ts";
import { commitIsJudgedByASoundPlan, versionIsApprovedForRelease } from "../../domain/steps/condition-rules.ts";
import { isOver } from "../../domain/steps/questions.ts";
import { notKept } from "../../formats/change.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { OPENINGS, reviewItems, sectionsOfThePullRequest } from "../../messages/rules/close-out.ts";
import { RELEASE_REPLY_LINE, releaseInAList, releaseQuestion } from "../../messages/tell/release.ts";
import { replaceFile } from "../../system/files.ts";
import { COMMANDS as GH, type Gh, type NotAnswered as HostNotAnswered, type Repository, repositoryAt } from "../../system/gh.ts";
import { askGit, type Commit, COMMANDS, type NotAnswered } from "../../system/git.ts";
import { locate, worktreesFolder } from "../../system/owned.ts";
import { deadlineIn } from "../../system/signals.ts";
import { type Called, did, directed, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { askInTime, faultOfGit } from "../git-answers.ts";
import { askHostInTime, faultOfHost, ghOf, requestAt, tokenInTime } from "../host-answers.ts";
import { testRunsMadeIn } from "../landings.ts";
import { testRunsKeptUnder } from "../named-commands.ts";
import { digestOfCommit, putToPrincipal, questionOfApproval } from "../put-to-principal.ts";
import { copyOfChecks, placeOfTheChecks } from "../release-checks.ts";
import {
  approvalsPutWith, changeSinceTheApproval, checkOfTheVersion, entriesOf, factsToTell, faultsOfThePlan, filesOfTheCheck, hasReleaseCheck, heldBack, heldByTheRun, lineNotRead, listOfChangesAt, placesOfAPart, requestWrittenFor, type RunToRelease, type ShownRelease, shownRelease,
  toRelease, versionOf,
} from "../releases.ts";
import { runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { sinceAnApproval, testsBeforeItsReviews } from "../step-facts.ts";

const byGit = (error: NotAnswered): ToolAnswer => not({ message: "release-git-not-answered", facts: faultOfGit(error) });

// ---- the run of a call

/** The run a call is made in, with its plan, or what the tool answers where there is none to go on with. */
async function runOfTheCall(called: Called): Promise<{ readonly at: RunToRelease } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  return own.ok ? { at: await toRelease(await runUnderWay(own.value.run, called.caller.session, called.store)) } : { answer: own.error };
}
type Recorded = FactsByMessage["release-not-recorded"];
/** Adds an entry for the call. It gives what the tool says where that could not be done. */
async function added({ run }: RunState, entry: Extract<RunEntry["entry"], { readonly kind: Recorded["kind"] }>, called: Called): Promise<Said | null> {
  const why = notKept(await addToRun(run, called.caller.session, entry, called, called.call));
  return why === null ? null : { message: "release-not-recorded", facts: { kind: entry.kind, why } };
}

// ---- its check

const ONE_COMMIT = [releaseCheckReadsOneCommit] as const;
const RANGE = [releaseRangeHoldsCommits] as const;
const PASSED = [releaseCheckPassed] as const;
const CHANGES = [releaseChangesItsOwnCheck] as const;
const LEAVES = [releaseCheckLeavesItsCopy] as const;
/** What the record calls the result of the project's release check. */
const OF_THE_CHECK = "release-check";

interface SeenCheck {
  readonly head: Commit;
  readonly folder: string;
  readonly base: Commit;
  /** Why it does not count as passed. Empty where it was seen to pass. */
  readonly notPassed: readonly Said[];
  readonly hasFailed: boolean;
  /** What is told of a version that changes its own check. */
  readonly weaker: readonly Said[];
  readonly counts: FactsByMessage["release-check-counts"];
}
/** What was seen of the release check of the version, with its exact command where that has still to pass, or what the tool answers where there is nothing to run. It makes and records nothing. */
async function seenCheck(at: RunToRelease, called: Called): Promise<SeenCheck | { readonly answer: ToolAnswer }> {
  const { under, plan: { header: { integrationBranch: into } } } = at;
  if (!hasReleaseCheck(at)) return { answer: did({ message: "release-has-no-check", facts: {} }) };
  const version = await versionOf(at);
  if (!version.ok) return { answer: byGit(version.error) };
  const { head, folder } = version.value;
  const unread = consult(ONE_COMMIT, version.value, openedIn(ONE_COMMIT, called), "never");
  if (unread.length > 0 || head === null || folder === null) return { answer: not(...unread) };
  const composed = await checkOfTheVersion(at, version.value);
  if (!composed.ok) return { answer: byGit(composed.error) };
  const { range = null, command = null } = composed.value ?? {};
  const changed = range === null ? succeeded([]) : await askInTime(COMMANDS.filesAhead(folder, { of: range.base }));
  const commits = range === null ? succeeded(0) : await askInTime(COMMANDS.commitsAhead(folder, { of: range.base }));
  if (!changed.ok) return { answer: byGit(changed.error) };
  if (!commits.ok) return { answer: byGit(commits.error) };
  const empty = consult(RANGE, { into, head, range, commits: commits.value }, openedIn(RANGE, called), "never");
  if (empty.length > 0 || range === null || command === null) return { answer: not(...empty) };

  const made = await testRunsMadeIn(testRunsKeptUnder(version.value.worktree), under);
  const result = releaseCheckOfAVersion.decide({ commit: head, command, configuration: digestOf(under.configuration.bytes), made });
  return {
    head, folder, base: range.base, hasFailed: result.showed?.shows === "failed", notPassed: consult(PASSED, result, openedIn(PASSED, called), "never"),
    weaker: consult(CHANGES, { base: range.base, changed: filesOfTheCheck(at, changed.value) }, [], "never"),
    counts: { commit: head, base: range.base, from: range.from.is, tag: range.from.is === "tag" ? range.from.tag : "" },
  };
}
const recordedCheck = ({ evidence }: RunState, head: Commit): string | null => evidence.findLast(({ name, commit }) => name === OF_THE_CHECK && commit === head)?.value ?? null;

/** Reads what the harness reported of the release check of the version, and records it. Where it was not run yet, its command is named, and the folder it is read from is made. */
export async function check(called: Called): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { under: { begun: { project }, run } } = own.at;
  const seen = await seenCheck(own.at, called);
  if ("answer" in seen) return seen.answer;
  const { head, folder, base, notPassed, hasFailed, weaker, counts } = seen;
  const copy = await copyOfChecks(project, base);
  if (!copy.ok) return byGit(copy.error);
  const left = notPassed.length > 0 ? [] : consult(LEAVES, copy.value, openedIn(LEAVES, called), "never");
  const value = notPassed.length + left.length === 0 ? "passed" : left.length > 0 || hasFailed ? "failed" : null;
  if (value !== null && recordedCheck(run, head) !== value) {
    const fault = await added(run, { kind: "evidence-recorded", step: run.step, name: OF_THE_CHECK, value, failed: [], commit: head, file: null }, called);
    if (fault !== null) return not(fault);
  }
  return value === "passed" ? did({ message: "release-check-counts", facts: counts }, ...weaker) : not(...notPassed, ...left, ...weaker, { message: "release-check-to-run", facts: { folder, copy: copy.value.folder } });
}

// ---- what is said of it

export async function show(called: Called & { readonly given: { readonly part: "landing-numbers" | "pull-request-facts" | "release-check" } }): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const under = await runUnderWay(found.value.run, called.caller.session, called.store);
  return called.given.part === "release-check" ? shownCheck(await toRelease(under), called) : shownFacts(await shownRelease(under));
}
async function shownFacts(shown: ShownRelease): Promise<ToolAnswer> {
  return did({ message: "release-facts", facts: { run: shown.under.run.run } }, ...factsSaid(await factsToTell(shown)));
}
/** What the run shows, one section at a time. */
const factsSaid = (facts: PullRequestFacts): readonly Said[] => sectionsOfThePullRequest(facts).map(({ heading, lines }) => ({ message: "release-section", facts: { heading, lines: lines.map(({ text }) => text) } }));
async function shownCheck(at: RunToRelease, called: Called): Promise<ToolAnswer> {
  const seen = await seenCheck(at, called);
  if ("answer" in seen) return seen.answer;
  const { head, base, notPassed, weaker, counts } = seen;
  if (notPassed.length === 0) return did({ message: "release-check-seen", facts: { ...counts, isRecorded: recordedCheck(at.under.run, head) === "passed" } }, ...weaker);
  const copy = placeOfTheChecks(at.under.begun.project, base);
  if (!copy.ok) return byGit(copy.error);
  return did(...notPassed, ...weaker, ...(copy.value.isThere ? [] : [{ message: "release-check-needs-its-folder", facts: { copy: copy.value.folder } } as const]));
}

// ---- a correction of it

const FOLLOWS = [correctionFollowsAnApprovedRelease] as const;
const DOCUMENTS = [correctionChangesDocumentsAlone] as const;
const CHANGED = [correctionChangesTheEntry] as const;
const STAYS = [correctionStaysInItsEntry] as const;
type CorrectedTo = Omit<Extract<RunEntry["entry"], { readonly kind: "release-corrected" }>, "kind" | "direction"> & { readonly version: string };
/** What the principal's yes would be recorded of, or why there is nothing to correct. */
async function correctionOf(at: RunToRelease, called: Pick<Called, "opened">): Promise<CorrectedTo | { readonly answer: ToolAnswer }> {
  const since = await changeSinceTheApproval(at);
  if (!since.ok) return { answer: byGit(since.error) };
  const { version, approved, head, files, before, after } = since.value;
  const refused = consult(FOLLOWS, since.value, openedIn(FOLLOWS, called), "never");
  if (refused.length > 0 || version === null || approved === null || head === null) return { answer: not(...refused) };
  const more = consult(DOCUMENTS, { approved, files }, openedIn(DOCUMENTS, called), "never");
  if (more.length > 0) return { answer: not(...more) };
  const entry = { version, approved, before, after };
  // Of a list that is as it was no line can be outside the entry.
  const wrong = [...consult(CHANGED, entry, openedIn(CHANGED, called), "never"), ...consult(STAYS, entry, openedIn(STAYS, called), "never")];
  return wrong.length > 0 ? { answer: not(...wrong) } : { version, approved, corrected: head, files: files.map(({ path }) => path) };
}
export async function correct(called: Called): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { under: { run } } = own.at;
  const to = await correctionOf(own.at, called);
  if ("answer" in to) return to.answer;
  const { version, ...correction } = to;
  const last = run.corrections.at(-1);
  const isThere = last?.approved === correction.approved && last.corrected === correction.corrected;
  const fault = isThere ? null : await added(run, { kind: "release-corrected", ...correction, direction: directed(called) }, called);
  return fault === null ? did({ message: "release-correction-stands", facts: { version, approved: correction.approved, corrected: correction.corrected } }) : not(fault);
}

// ---- a part of its entry

const FOR_ITS_TASK = [partIsWrittenForItsTask] as const;
const AFTER_THE_APPROVAL = [reviewsPartFollowsTheApproval] as const;
const SAYS_WHAT = [releaseSaysWhatGoesWrong] as const;
const TAKES_IT = [branchCanTakeAPart] as const;
const HAS_ITS_ENTRY = [partHasItsEntry] as const;
const NEEDS_NONE = [partNeedsNoWriting] as const;

export async function writePart(called: Called & { readonly given: { readonly task: TaskId; readonly part: EntryPart } }): Promise<ToolAnswer> {
  const { given: { task: name, part } } = called;
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { at } = own;
  const { under, plan: { tasks } } = at;
  const shown = await shownRelease(under);
  const release = approvalIn(shown.approvals, RELEASE);
  const ofAnother = consult(FOR_ITS_TASK, { part, task: name, kind: tasks.get(name)?.kind ?? null, is: stateOfTask(under.run, name).is }, openedIn(FOR_ITS_TASK, called), "never");
  if (ofAnother.length > 0) return not(...ofAnother);
  const refused = consult(AFTER_THE_APPROVAL, {
    part, task: name, releaseComesLast: testsBeforeItsReviews([...tasks.values()], under.run), approvedAt: release.is === "absent" ? null : release.given.commit,
  }, openedIn(AFTER_THE_APPROVAL, called), "never");
  if (refused.length > 0) return not(...refused);
  const put = await putIntoTheEntry({ at, shown, part, into: { task: name } }, called);
  return put.did ? did(...put.says) : not(...put.says);
}

/**
 * Writes the entry's known limits anew once something was recorded of a cause. It is asked by whatever records that, and does something
 * only where the version has its entry and the task that makes the release is not over. The commit it makes is a change of the release,
 * which an approval given before does not cover, and that is told.
 */
export async function knownLimitsAnew(called: Called): Promise<readonly Said[]> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer.says;
  const { at } = own;
  const { under, plan: { header, tasks } } = at;
  const task = [...tasks.values()].find(({ id, kind }) => kind === "integrate" && !isOver(stateOfTask(under.run, id).is))?.id;
  if (task === undefined) return [];
  const shown = await shownRelease(under);
  const { head } = shown.branch;
  const wasApproved = head !== null && (await unapprovedOf({ under, shown, header, head }, called)).length === 0;
  const put = await putIntoTheEntry({ at, shown, part: "known-limits", into: { task } }, called);
  if (put.commit !== null) return [...put.says, ...(wasApproved ? [{ message: "release-to-be-approved-anew", facts: {} } as const] : [])];
  // Before the entry is written there is nothing to write anew: its own task takes the known limits into it.
  return put.did || put.says.some((one) => "rule" in one && one.rule === "part-has-its-entry") ? [] : [{ message: "release-known-limits-are-old", facts: {} }, ...put.says];
}

interface PartOfTheEntry {
  readonly at: RunToRelease;
  readonly shown: Pick<ShownRelease, "causes" | "told" | "questions">;
  readonly part: EntryPart;
  /** The task it is written for, or the version it is published with, and then on the working branch as long as that stands at this commit. */
  readonly into: { readonly task: TaskId } | { readonly version: Commit };
}
interface PutIntoTheEntry extends ToolAnswer {
  /** Null where the entry was left as it is. */
  readonly commit: Commit | null;
}
const notPut = ({ did: isDone, says }: ToolAnswer): PutIntoTheEntry => ({ did: isDone, says, commit: null });
/** The lines of a part's list. The entry goes to the host with the branch, where others read it. */
const itemsOf = (part: EntryPart, { told, causes }: { readonly told: readonly ToldReview[]; readonly causes: ShownRelease["causes"] }): readonly MaskedText[] => (part === "reviews" ? reviewItems(told) : knownLimitsOfARelease.decide(causes)).map(maskPage);
/** Commits one part of the version's entry, by itself, where the entry is written. */
async function putIntoTheEntry({ at, shown: { causes, told, questions }, part, into }: PartOfTheEntry, called: Called): Promise<PutIntoTheEntry> {
  const task = "task" in into ? into.task : null;
  const { under: { run, begun: { project } }, plan: { header: { release: version } } } = at;
  const unread = questions.filter(({ isUnread }) => isUnread).map(({ question }) => question);
  if (part === "known-limits" && unread.length > 0) return notPut(not({ message: "release-reviews-unread", facts: { questions: unread } }));
  const unsaid = part === "known-limits" ? consult(SAYS_WHAT, { causes, asked: [] }, openedIn(SAYS_WHAT, called), "never") : [];
  if (unsaid.length > 0) return notPut(not(...unsaid));

  const worktrees = await askInTime(COMMANDS.worktrees(project));
  if (!worktrees.ok) return notPut(byGit(worktrees.error));
  const places = await placesOfAPart({ at, worktrees: worktrees.value, task: task === null ? { is: "pending" } : stateOfTask(run, task), folder: called.folder });
  if (!places.ok) return notPut(byGit(places.error));
  const { working } = places.value;
  const place = branchOfAPart.decide("version" in into ? { ofTheTask: null, ofTheCall: null, working: working === null ? null : { ...working, commit: into.version } } : places.value);
  const checkouts = worktrees.value.filter(({ branch }) => branch === place?.branch).map(({ path }) => path);
  const [only] = checkouts;
  const waiting = only === undefined ? succeeded([]) : await askInTime(COMMANDS.status(only));
  if (!waiting.ok) return notPut(byGit(waiting.error));
  const noPlace = consult(TAKES_IT, { place, checkouts, isChanged: waiting.value.some(({ path }) => path === CHANGELOG) }, openedIn(TAKES_IT, called), "never");
  if (noPlace.length > 0 || place === null || place.commit === null) return notPut(not(...noPlace));

  const before = await listOfChangesAt(project, place.commit);
  if (!before.ok) return notPut(byGit(before.error));
  const items = itemsOf(part, { told, causes });
  const asked = { changelog: before.value, version, part, opening: OPENINGS[part], items };
  const noEntry = consult(HAS_ITS_ENTRY, asked, openedIn(HAS_ITS_ENTRY, called), "never");
  if (noEntry.length > 0) return notPut(not(...noEntry));
  const written = partOfAnEntry.decide(asked);
  if (written.is !== "to-write") return notPut(did(...consult(NEEDS_NONE, asked, [], "never")));

  const made = await commitAlone({ project, commit: place.commit, content: written.changelog, message: maskPage(`The entry for ${version ?? ""}: its ${part === "reviews" ? "reviews" : "known limits"}`) });
  if (!made.ok) return notPut(byGit(made.error));
  const { commit, left } = made.value;
  // It is recorded before the branch moves. An entry of a commit that is in no branch does no harm, and a part that no entry names would count as a change after the approval.
  const fault = await added(run, { kind: "release-part-written", part, task, commit, branch: place.branch }, called);
  if (fault !== null) return notPut(not(fault, ...left));
  const moved = await askInTime(only === undefined ? COMMANDS.moveBranch(project, { branch: place.branch, from: place.commit, to: commit }) : COMMANDS.fastForward(only, { to: commit }));
  return moved.ok ? { ...did({ message: "release-part-in-entry", facts: { part, version: version ?? "", branch: place.branch, commit, items: items.length } }, ...left), commit } : notPut(byGit(moved.error));
}

interface MadeAlone {
  readonly commit: Commit;
  /** What is said where the folder it was made in could not be taken away. */
  readonly left: readonly Said[];
}
/** Commits the list of changes, and nothing else, on top of a commit, in a worktree of its own. No branch moves, and what waits in anybody's folder is not touched. */
async function commitAlone({ project, commit, content, message }: { readonly project: string; readonly commit: Commit; readonly content: string; readonly message: MaskedText }): Promise<Result<MadeAlone, NotAnswered>> {
  // The name says what is made there, so a call that was cut off is gone on with.
  const [owner, id] = [worktreesFolder(project), parseId("worktree", `entry-${commit.slice(0, 16)}-${digestOf(content).slice(0, 16)}`)];
  if (!owner.ok) return owner;
  if (!id.ok) throw new Error(`no name for a folder can be made from the commit ${commit}`);
  const at = { owner: owner.value, names: [id.value] };
  const place = locate(at);
  if (!place.ok) return place;
  const { path, facts } = place.value;
  const there = facts === null ? await askInTime(COMMANDS.addWorktree(project, { at, branch: null, commit })) : succeeded(null);
  if (!there.ok) return there;
  const headThere = async (): Promise<Result<Commit, NotAnswered>> => {
    const [top, head] = await Promise.all([askInTime(COMMANDS.top(path)), askInTime(COMMANDS.commitAt(path, { name: "HEAD" }))]);
    if (!top.ok) return top;
    if (!head.ok) return head;
    return top.value !== path || head.value === null ? failed({ why: "not-the-worktree", path }) : succeeded(head.value);
  };
  let made = await headThere();
  if (made.ok && made.value === commit) {
    const wrote = await replaceFile(pathIn(path, CHANGELOG), content);
    if (!wrote.ok) throw new Error(`the list of changes could not be written in ${path}: ${wrote.error.code}`);
    const done = await askInTime(COMMANDS.commitFile(path, { file: CHANGELOG, message }));
    if (!done.ok) return done;
    made = await headThere();
  }
  if (!made.ok) return made;
  const removed = await askInTime(COMMANDS.removeWorktree(project, { at }));
  return succeeded({ commit: made.value, left: removed.ok ? [] : [{ message: "release-folder-left", facts: { folder: path } }] });
}

// ---- putting it to the principal

const NOT_EARLY = [releaseIsPutOnceOnlyThePrincipalHoldsIt] as const;
const RECOMMENDED = [recommendationIsOfTheRelease] as const;
const OF_A_REQUIREMENT = [criterionNamesItsRequirement] as const;

/** Puts the release to the principal with all they are asked beside it, or only shows that. Each call makes the page anew from the record, the plan and git. */
export async function propose(called: Called & { readonly given: { readonly dryRun: boolean | null; readonly against: readonly string[] | null } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const isShownAlone = called.given.dryRun === true;
  const against = [...new Set(called.given.against ?? [])];
  const { under, plan: { header } } = own.at;
  const { run } = under;
  const shown = await shownRelease(under);
  const { workingBranch: branch, integrationBranch: into } = header;
  const { head } = shown.branch;
  const nowhere = consult(BRANCHES, { branch, into, head }, openedIn(BRANCHES, called), "never");
  if (nowhere.length > 0 || head === null || branch === null || into === null) return not(...nowhere);

  const early = await whyEarly(shown, called);
  if (early.length > 0 && !isShownAlone) return not(...early, ...await takenBack(run, called));
  const unproven = unprovenOf(shown, head, called);
  const release = approvalIn(shown.approvals, RELEASE);
  const isApproved = release.is === "standing" && (await unapprovedOf({ under, shown, header, head }, called)).length === 0;
  const asked = askedWithARelease.decide({
    questions: shown.released, criteria: shown.judged, approvals: approvalsPutWith(shown, isApproved), isProven: early.length + unproven.length === 0, against, kept: limitsLetStand(await entriesOf(shown)),
  });
  const refused = [
    ...consult(SAYS_WHAT, { causes: shown.causes, asked }, openedIn(SAYS_WHAT, called), "never"),
    ...consult(RECOMMENDED, { against, asked, held: heldByTheRun(shown) }, openedIn(RECOMMENDED, called), "never"),
    ...consult(OF_A_REQUIREMENT, shown.criteria.map(({ criterion: { id }, cell }) => ({ criterion: id, requirement: requirementOf({ id, cell }) })), openedIn(OF_A_REQUIREMENT, called), "never"),
  ];
  if (refused.length > 0) return not(...refused);

  const ofTheRelease = asked.find((one) => one.asks === "approval" && one.of === RELEASE);
  const isAsked = ofTheRelease !== undefined;
  const put = { version: header.release ?? "", commit: head, branch, into };
  const page: readonly Said[] = [
    { message: "release-page", facts: { ...put, is: isAsked ? "asked" : isApproved && unproven.length === 0 ? "approved" : "not-asked", isShownAlone } },
    ...factsSaid(await factsToTell(shown)), ...early, ...unproven, ...asked.filter((one) => one !== ofTheRelease).map(askedInWords), ...(against.length === 0 ? [] : [{ message: "release-recommended-against", facts: { keys: against } } as const]),
  ];
  if (isShownAlone) return did(...page);
  if (!isAsked) return did(...page, ...await takenBack(run, called));
  return putIt({ run, page, head, against, version: header.release, words: releaseInAList(put), sentence: releaseQuestion({ ...put, isAgain: release.is !== "absent" }) }, called);
}

/** Why the release may not be put yet: the one rule on that, with each thing a step asks for and the faults of the plan as they are told by themselves. */
async function whyEarly(shown: ShownRelease, called: Called): Promise<readonly Said[]> {
  const { held, faults } = await heldBack(shown);
  const early = consult(NOT_EARLY, held, openedIn(NOT_EARLY, called), "never");
  const named = new Set<string>(early.flatMap(({ facts: { why, of } }) => (why === "step-asks-for-more" ? of : [])));
  const each = new Map(held.refused.filter(({ rule }) => named.has(rule)).map((one) => [one.rule, one]));
  return [...early, ...each.values(), ...(each.has("commit-is-judged-by-a-sound-plan") ? faults : [])];
}
/** Takes back a question for the release that stands open, where the release is not one to be approved now: a yes to it would be to what no longer stands. */
async function takenBack(run: RunState, called: Called): Promise<readonly Said[]> {
  const question = questionOfApproval(RELEASE);
  if (!run.questions.some((one) => one.question === question)) return [];
  const fault = await added(run, { kind: "open-question-closed", question, how: "cause-gone", reason: null, direction: null }, called);
  return [fault ?? { message: "release-question-taken-back", facts: {} }];
}
function askedInWords(one: AskedWithARelease): Said {
  switch (one.asks) {
    case "approval": { const { asks: _, ...facts } = one; return { message: "release-asks-an-approval", facts }; }
    case "known-limit": { const { asks: _, ...facts } = one; return { message: "release-asks-of-a-known-limit", facts }; }
    case "review": { const { asks: _, ...facts } = one; return { message: "release-asks-over-a-review", facts: { ...facts, cause: one.cause ?? "" } }; }
    case "criterion": { const { asks: _, ...facts } = one; return { message: "release-asks-of-a-criterion", facts: { ...facts, cause: one.cause ?? "" } }; }
  }
}

interface ToPutNow {
  readonly run: RunState;
  readonly page: readonly Said[];
  readonly head: Commit;
  readonly version: string | null;
  readonly against: readonly string[];
  /** The line by which a list names the question, and the question itself. */
  readonly words: string;
  readonly sentence: string;
}
/** Records what is put and then the question, which stands last in the answer. */
async function putIt({ run, page, head, version, against, words, sentence }: ToPutNow, called: Called): Promise<ToolAnswer> {
  const last = run.releasesProposed.at(-1);
  const isThere = last?.version === version && last.commit === head && isDeepStrictEqual(last.against, against);
  const fault = isThere ? null : await added(run, { kind: "release-proposed", version, commit: head, against }, called);
  if (fault !== null) return not(fault);
  const question = await putToPrincipal({
    question: questionOfApproval(RELEASE), about: { is: "approval", approval: RELEASE, changes: null }, words, digest: digestOfCommit(head), replies: [`approve ${RELEASE}`], sentence, replyLine: RELEASE_REPLY_LINE,
  }, run.run, called);
  return question.ok ? did(...page, ...question.value) : not({ message: "release-not-put", facts: { why: question.error } });
}

// ---- its pull request

const SOUND = [commitIsJudgedByASoundPlan] as const;
const VERSION = [versionIsThePlans] as const;
const BRANCHES = [releaseNamesItsBranches] as const;
const PASSES = [headPassesItsFullTestRun] as const;
const REVIEWED = [releaseLeavesNoCauseOpen, releaseHoldsNothingUnread, releaseFollowsNoFailedReview] as const;
const APPROVED = [versionIsApprovedForRelease] as const;
const AS_THE_ACCOUNT = [pushCanBeMadeAsTheAccount] as const;
const TEMPLATE = [templateHasItsSections] as const;
const WRITTEN = [pullRequestPageIsWhole] as const;
const TITLED = [pullRequestHasATitle] as const;
const COUNTS = [pullRequestCountsWhatTheRunShows] as const;
/** The name of the one remote a release goes to. */
const REMOTE = "origin";
/** The longest a push is waited for. It sends what may be a wave's whole work. */
const PUSH_MS = 120_000;

/** A version that may leave the machine, and where it goes. */
interface VersionToPublish {
  readonly at: RunToRelease;
  readonly shown: ShownRelease;
  readonly version: string | null;
  readonly head: Commit;
  readonly branch: string;
  readonly into: string;
}
export async function publish(called: Called & { readonly given: { readonly version: string | null } | { readonly version: string | null; readonly pullRequest: string } }): Promise<ToolAnswer> {
  const { given } = called;
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const byHand = "pullRequest" in given ? given.pullRequest : null;
  const to = await versionToPublish({ at: own.at, asked: given.version, byHand }, called);
  if ("answer" in to) return to.answer;
  const { head: commit, branch, into, at: { under: { run } } } = to;
  const recorded = run.pullRequests.at(-1) ?? null;
  const course = courseOfARelease.decide({ commit, branch, into, byHand, recorded, isMerged: false, open: null });
  return course.is === "record" ? recordedAlone({ ...to, byHand: byHand !== null, address: course.address, isNew: course.isNew }, called) : sentOut({ ...to, recorded }, called);
}

/** The version the call is for, once every rule on what may be released lets it out. Nothing is changed and nobody outside is asked. */
async function versionToPublish({ at, asked, byHand }: { readonly at: RunToRelease; readonly asked: string | null; readonly byHand: string | null }, called: Called): Promise<VersionToPublish | { readonly answer: ToolAnswer }> {
  const { under, plan: { header } } = at;
  const { release: planned, workingBranch: branch, integrationBranch: into } = header;
  const { faults, told } = await faultsOfThePlan(at);
  const unsound = consult(SOUND, { step: STEP_OF_THE_RELEASE, before: "commit", faults }, openedIn(SOUND, called), "never");
  if (unsound.length > 0) return { answer: not(...unsound, ...told) };

  const shown = await shownRelease(under);
  const release = approvalIn(shown.approvals, RELEASE);
  const misnamed = consult(VERSION, { asked, planned, byHand, approved: versionApproved(under.run, release) }, openedIn(VERSION, called), "never");
  if (misnamed.length > 0) return { answer: not(...misnamed) };
  const head = shown.branch.head;
  const nowhere = consult(BRANCHES, { branch, into, head }, openedIn(BRANCHES, called), "never");
  if (nowhere.length > 0 || head === null || branch === null || into === null) return { answer: not(...nowhere) };
  const line = lineNotRead(under.configuration, "pr-draft");
  if (line !== null) return { answer: not({ message: "release-setting-not-read", facts: { setting: "pr-draft", line } }) };

  const unproven = unprovenOf(shown, head, called);
  if (unproven.length > 0) return { answer: not(...unproven) };
  const unapproved = await unapprovedOf({ under, shown, header, head }, called);
  return unapproved.length > 0 ? { answer: not(...unapproved) } : { at, shown, version: planned, head, branch, into };
}

/** What keeps a version from being released whatever the principal said: its tests, and what its reviews found or never read. */
const unprovenOf = (shown: ShownRelease, head: Commit, called: Pick<Called, "opened">) => [
  ...consult(PASSES, { head, state: headState(shown.said) }, openedIn(PASSES, called), "never"),
  ...shown.released.flatMap((one) => consult(REVIEWED, one, openedIn(REVIEWED, called), "never")),
];
/** Why the principal's approval is not one of this version. */
async function unapprovedOf({ under, shown, header, head }: Pick<RunToRelease, "under"> & { readonly shown: ShownRelease; readonly header: RunToRelease["plan"]["header"]; readonly head: Commit }, called: Pick<Called, "opened">) {
  const release = approvalIn(shown.approvals, RELEASE);
  const approvedAt = release.is === "absent" ? null : release.given.commit;
  const since = approvedAt === null ? [] : await sinceAnApproval(approvedAt, under, header, shown.branch);
  return consult(APPROVED, { step: STEP_OF_THE_RELEASE, before: "next-step", approvals: shown.approvals, isMerged: true, approvedAt, head, since }, openedIn(APPROVED, called), "never");
}

interface RecordedAlone extends VersionToPublish {
  readonly address: string;
  /** Whether the record does not say yet that this request carries this commit. */
  readonly isNew: boolean;
  readonly byHand: boolean;
}
/** Records a pull request that is there, and sends nothing. */
async function recordedAlone({ at: { under: { run, begun: { project } } }, shown, version, head: commit, branch, into, address, isNew, byHand }: RecordedAlone, called: Called): Promise<ToolAnswer> {
  const fault = isNew ? await added(run, { kind: "pull-request-recorded", address, commit, branch, into, byHand: true }, called) : null;
  if (fault !== null) return not(fault);
  const says: Said = { message: "release-request-recorded", facts: { address, branch, commit, into } };
  if (!byHand) return did(says);
  const changelog = await listOfChangesAt(project, commit);
  if (!changelog.ok) return did(says, { message: "release-git-not-answered", facts: faultOfGit(changelog.error) });
  const { is } = partOfAnEntry.decide({ changelog: changelog.value, version, part: "reviews", opening: OPENINGS.reviews, items: itemsOf("reviews", shown) });
  return did(says, ...(is === "to-write" ? [{ message: "release-entry-lacks-its-reviews", facts: { version: version ?? "", branch } } as const] : []));
}

/** Pushes the version and has one pull request carry it. All that can be read or refused comes first, then the last commit, then what leaves the machine. */
async function sentOut(to: VersionToPublish & { readonly recorded: RunState["pullRequests"][number] | null }, called: Called): Promise<ToolAnswer> {
  const { at, shown, version, head, branch, into } = to;
  const { under: { run, configuration: { values }, begun: { project } } } = at;
  const host = await codeHostOf(to, called);
  if ("answer" in host) return host.answer;
  const { gh, repository, token, address: standing } = host;
  const request = standing === null ? await textToOpen(shown, called) : null;
  if (request !== null && "answer" in request) return request.answer;

  const put = await putIntoTheEntry({ at, shown, part: "reviews", into: { version: head } }, called);
  if (!put.did) return put;
  const commit = put.commit ?? head;
  const pushed = await askGit(COMMANDS.push(project, { remote: REMOTE, commit, branch, token }), deadlineIn(PUSH_MS));
  if (!pushed.ok) return not(...put.says, { message: "release-not-pushed", facts: { branch, commit, ...faultOfGit(pushed.error) } });
  const draft = values["pr-draft"] === true;
  const opened = request === null ? null : await askHostInTime(gh, GH.openPullRequest(repository, { head: branch, base: into, title: request.title, body: bodyOf(request), draft }));
  if (opened?.ok === false) return not(...put.says, { message: "release-not-opened", facts: { branch, commit, ...faultOfHost(opened.error) } });
  const address = opened?.value.url ?? standing;
  if (address === null) throw new Error("a release was pushed and no pull request carries it");

  const says = [...put.says, { message: "release-published", facts: { version: version ?? "", address, branch, commit, into, how: opened === null ? "carried" : draft ? "opened-as-a-draft" : "opened" } }] as const;
  const fault = await added(run, { kind: "pull-request-recorded", address, commit, branch, into, byHand: false }, called);
  return fault === null ? did(...says) : not(...says, fault);
}

interface HostOfARelease {
  readonly gh: Gh;
  readonly repository: Repository;
  /** What the push goes by. Null where the person's own sign-in answers. */
  readonly token: RawText | null;
  /** The pull request that stands open for the two branches. Null where one is to be opened. */
  readonly address: string | null;
}
type AskedOfTheHost = FactsByMessage["release-host-not-answered"]["asked"];
const byHost = (asked: AskedOfTheHost, error: HostNotAnswered): { readonly answer: ToolAnswer } => ({ answer: not({ message: "release-host-not-answered", facts: { asked, ...faultOfHost(error) } }) });
/** Where the version goes and as whom, and what the host says of its pull request. */
async function codeHostOf({ at: { under }, head: commit, branch, into, recorded }: VersionToPublish & { readonly recorded: RunState["pullRequests"][number] | null }, called: Called): Promise<HostOfARelease | { readonly answer: ToolAnswer }> {
  const { begun: { project } } = under;
  const [pushed, fetched] = await Promise.all([askInTime(COMMANDS.remoteAddress(project, { remote: REMOTE })), askInTime(COMMANDS.fetchAddress(project, { remote: REMOTE }))]);
  if (!pushed.ok) return { answer: byGit(pushed.error) };
  if (!fetched.ok) return { answer: byGit(fetched.error) };
  const address = pushed.value?.raw ?? null;
  if (address === null) return { answer: not({ message: "release-has-no-host", facts: { remote: REMOTE, address: "" } }) };
  const gh = ghOf(under);
  const token = await tokenInTime(gh, address);
  const wrongAddress = consult(AS_THE_ACCOUNT, { account: gh.account, address, takesAnAccount: token.ok || token.error.why !== "not-the-accounts-host" }, openedIn(AS_THE_ACCOUNT, called), "never");
  if (wrongAddress.length > 0) return { answer: not(...wrongAddress) };
  if (!token.ok) return byHost("token", token.error);
  // gh itself goes by the address a remote is fetched from before the one it is pushed to.
  const repository = repositoryAt(fetched.value?.raw ?? "") ?? repositoryAt(address);
  if (repository === null) return { answer: not({ message: "release-has-no-host", facts: { remote: REMOTE, address: maskCommand({ raw: address }) } }) };

  const asked = { commit, branch, into, byHand: null, recorded, open: null };
  const own = courseOfARelease.decide({ ...asked, isMerged: false });
  const isMerged = own.is === "push" ? await isMergedAt(own.address, gh) : succeeded(false);
  if (!isMerged.ok) return isMerged.error;
  const open = own.is === "push" && !isMerged.value ? succeeded(null) : await askHostInTime(gh, GH.findPullRequest(repository, { head: branch, base: into }));
  if (!open.ok) return byHost("open-request", open.error);
  const course = courseOfARelease.decide({ ...asked, isMerged: isMerged.value, open: open.value?.url ?? null });
  return { gh, repository, token: token.value, address: course.is === "push-and-open" ? null : course.address };
}
async function isMergedAt(address: string, gh: Gh): Promise<Result<boolean, { readonly answer: ToolAnswer }>> {
  const request = requestAt(address);
  if (request === null) return failed({ answer: not({ message: "release-host-not-answered", facts: { asked: "state", why: "no-request", said: maskPage(address), account: "" } }) });
  const said = await askHostInTime(gh, GH.readPullRequest(request.repository, { number: request.number }));
  return said.ok ? succeeded(said.value.state === "merged") : failed(byHost("state", said.error));
}

/** The text of the pull request, made of the page people wrote and of what the run shows, or why there is none to open it with. */
async function textToOpen(shown: ShownRelease, called: Called): Promise<PullRequestText | { readonly answer: ToolAnswer }> {
  const { file, page, named, text } = await requestWrittenFor(shown.under);
  const noTemplate = named === null ? [] : consult(TEMPLATE, { template: named, text }, openedIn(TEMPLATE, called), "never");
  if (noTemplate.length > 0) return { answer: not(...noTemplate) };
  const template = text === null ? null : requestTemplateIn(text);
  const asked = { file, page, template };
  // A page that is not there has no title either, which goes without saying.
  const unwritten = [...consult(WRITTEN, asked, openedIn(WRITTEN, called), "never"), ...(page === null ? [] : consult(TITLED, asked, openedIn(TITLED, called), "never"))];
  if (unwritten.length > 0 || page === null) return { answer: not(...unwritten) };
  const request = { file, page, template, told: sectionsOfThePullRequest(await factsToTell(shown)) };
  const miscounted = consult(COUNTS, request, openedIn(COUNTS, called), "never");
  return miscounted.length > 0 ? { answer: not(...miscounted) } : textOfThePullRequest.decide(request);
}
