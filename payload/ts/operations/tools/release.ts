// What the tools on a release do. Each gathers what the rules ask, lets them decide, and only then changes anything. bionic starts no
// command of the project's: the orchestrator types the release check, and what the harness reported of it is read here.
import { consult } from "../../core/consult.ts";
import { parseId, type TaskId } from "../../core/ids.ts";
import { maskPage, type MaskedText } from "../../core/mask.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { digestOf } from "../../core/text/digest.ts";
import { pathIn } from "../../core/text/paths.ts";
import {
  branchCanTakeAPart, branchOfAPart, CHANGELOG, type EntryPart, partHasItsEntry, partIsWrittenForItsTask, partNeedsNoWriting, partOfAnEntry, reviewsPartFollowsTheApproval,
} from "../../domain/close-out/list-of-changes.ts";
import { correctionChangesDocumentsAlone, correctionChangesTheEntry, correctionFollowsAnApprovedRelease, correctionStaysInItsEntry } from "../../domain/close-out/correction.ts";
import { knownLimitsOfARelease, releaseSaysWhatGoesWrong } from "../../domain/close-out/release.ts";
import { releaseCheckLeavesItsCopy, releaseCheckOfAVersion, releaseCheckPassed, releaseChangesItsOwnCheck, releaseCheckReadsOneCommit, releaseRangeHoldsCommits } from "../../domain/close-out/release-check.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import type { RunState } from "../../domain/run/types.ts";
import { approvalIn, RELEASE } from "../../domain/steps/approvals.ts";
import { notKept } from "../../formats/change.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { OPENINGS, reviewItems, sectionsOfThePullRequest } from "../../messages/rules/close-out.ts";
import { replaceFile } from "../../system/files.ts";
import { type Commit, COMMANDS, type NotAnswered } from "../../system/git.ts";
import { locate, worktreesFolder } from "../../system/owned.ts";
import { type Called, did, directed, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { askInTime, faultOfGit } from "../git-answers.ts";
import { testRunsMadeIn } from "../landings.ts";
import { testRunsKeptUnder } from "../named-commands.ts";
import { copyOfChecks, placeOfTheChecks } from "../release-checks.ts";
import { changeSinceTheApproval, checkOfTheVersion, factsToTell, filesOfTheCheck, hasReleaseCheck, listOfChangesAt, placesOfAPart, type RunToRelease, type ShownRelease, shownRelease, toRelease, versionOf } from "../releases.ts";
import { runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { testsBeforeItsReviews } from "../step-facts.ts";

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
  const sections = sectionsOfThePullRequest(await factsToTell(shown));
  return did({ message: "release-facts", facts: { run: shown.under.run.run } }, ...sections.map(({ heading, lines }) => ({ message: "release-section", facts: { heading, lines: lines.map(({ text }) => text) } } as const)));
}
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
  return refused.length > 0 ? not(...refused) : putIntoTheEntry({ at, shown, part, task: name }, called);
}

interface PartOfTheEntry {
  readonly at: RunToRelease;
  readonly shown: Pick<ShownRelease, "causes" | "told" | "questions">;
  readonly part: EntryPart;
  /** The task it is written for. Null where it is written with the release's pull request, and then on the working branch. */
  readonly task: TaskId | null;
}
/** Commits one part of the version's entry, by itself, where the entry is written. */
async function putIntoTheEntry({ at, shown: { causes, told, questions }, part, task }: PartOfTheEntry, called: Called): Promise<ToolAnswer> {
  const { under: { run, begun: { project } }, plan: { header: { release: version } } } = at;
  const unread = questions.filter(({ isUnread }) => isUnread).map(({ question }) => question);
  if (part === "known-limits" && unread.length > 0) return not({ message: "release-reviews-unread", facts: { questions: unread } });
  const unsaid = part === "known-limits" ? consult(SAYS_WHAT, { causes, asked: [] }, openedIn(SAYS_WHAT, called), "never") : [];
  if (unsaid.length > 0) return not(...unsaid);

  const worktrees = await askInTime(COMMANDS.worktrees(project));
  if (!worktrees.ok) return byGit(worktrees.error);
  const places = await placesOfAPart({ at, worktrees: worktrees.value, task: task === null ? { is: "pending" } : stateOfTask(run, task), folder: called.folder });
  if (!places.ok) return byGit(places.error);
  const place = branchOfAPart.decide(task === null ? { ...places.value, ofTheCall: null } : places.value);
  const checkouts = worktrees.value.filter(({ branch }) => branch === place?.branch).map(({ path }) => path);
  const [only] = checkouts;
  const waiting = only === undefined ? succeeded([]) : await askInTime(COMMANDS.status(only));
  if (!waiting.ok) return byGit(waiting.error);
  const noPlace = consult(TAKES_IT, { place, checkouts, isChanged: waiting.value.some(({ path }) => path === CHANGELOG) }, openedIn(TAKES_IT, called), "never");
  if (noPlace.length > 0 || place === null || place.commit === null) return not(...noPlace);

  const before = await listOfChangesAt(project, place.commit);
  if (!before.ok) return byGit(before.error);
  // The entry goes to the host with the branch, where others read it.
  const items = (part === "reviews" ? reviewItems(told) : knownLimitsOfARelease.decide(causes)).map(maskPage);
  const asked = { changelog: before.value, version, part, opening: OPENINGS[part], items };
  const noEntry = consult(HAS_ITS_ENTRY, asked, openedIn(HAS_ITS_ENTRY, called), "never");
  if (noEntry.length > 0) return not(...noEntry);
  const written = partOfAnEntry.decide(asked);
  if (written.is !== "to-write") return did(...consult(NEEDS_NONE, asked, [], "never"));

  const made = await commitAlone({ project, commit: place.commit, content: written.changelog, message: maskPage(`The entry for ${version ?? ""}: its ${part === "reviews" ? "reviews" : "known limits"}`) });
  if (!made.ok) return byGit(made.error);
  const { commit, left } = made.value;
  // It is recorded before the branch moves. An entry of a commit that is in no branch does no harm, and a part that no entry names would count as a change after the approval.
  const fault = await added(run, { kind: "release-part-written", part, task, commit, branch: place.branch }, called);
  if (fault !== null) return not(fault, ...left);
  const moved = await askInTime(only === undefined ? COMMANDS.moveBranch(project, { branch: place.branch, from: place.commit, to: commit }) : COMMANDS.fastForward(only, { to: commit }));
  return moved.ok ? did({ message: "release-part-in-entry", facts: { part, version: version ?? "", branch: place.branch, commit, items: items.length } }, ...left) : byGit(moved.error);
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
