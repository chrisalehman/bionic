// What a release rests on, gathered for the tools that publish one and for whoever has to know of it: the version as the working branch
// holds it, and the project's own check over all it brings. And the one thing of a release that a tool on something else brings about
// too, which is the writing of a part of its entry.
import { consult } from "../core/consult.ts";
import { parseId, type TaskId } from "../core/ids.ts";
import { maskPage, type MaskedText } from "../core/mask.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { digestOf } from "../core/text/digest.ts";
import { isUnder, nameIn, pathIn } from "../core/text/paths.ts";
import { byBytes } from "../core/text/order.ts";
import { agentName, isOpen } from "../domain/agents/entries.ts";
import { roleOf } from "../domain/agents/roles.ts";
import type { ChangedFile } from "../domain/close-out/correction.ts";
import {
  branchCanTakeAPart, branchOfAPart, CHANGELOG, type EntryPart, partHasItsEntry, partNeedsNoWriting, partOfAnEntry, type PlacedBranch, reviewsToldWithARelease, type ToldReview,
} from "../domain/close-out/list-of-changes.ts";
import { factsOfThePullRequest, type PullRequestFacts, type RequestPage, requestPageIn } from "../domain/close-out/pull-request.ts";
import { knownLimitsOfARelease, type ReleasedApproval, type ReleasedCriterion, releaseSaysWhatGoesWrong } from "../domain/close-out/release.ts";
import { causeName, linksInOrder, nextForAReview, type QuestionAsRead, questionState, type ReviewLink, type StandingCause, standingCauses, withEarlierDecisions } from "../domain/evidence/reviews.ts";
import { type ReleasedQuestion, releaseHoldsNothingUnread, REVIEWERS } from "../domain/evidence/rules.ts";
import { type CommitsSince, headState } from "../domain/evidence/test-runs.ts";
import { isOfTheRelease, isProse } from "../domain/landing/changed-paths.ts";
import { timedTestResult, type ToBeReleased } from "../domain/landing/timed-tests.ts";
import { takesInProtected } from "../domain/permissions/pushes.ts";
import { matching } from "../domain/plan/files.ts";
import { recordsStated } from "../domain/plan/header.ts";
import { STEP_OF_THE_RELEASE } from "../domain/plan/steps.ts";
import { reviewsOfLaterWork } from "../domain/plan/task-rules.ts";
import type { Step, Task } from "../domain/plan/types.ts";
import { approvalsNamedBy } from "../domain/plan/waits.ts";
import { waitingReviewOf } from "../domain/report/open-questions.ts";
import { stateOfTask, workAdded } from "../domain/report/work.ts";
import type { Refusal } from "../domain/declared.ts";
import type { RunState, TaskState } from "../domain/run/types.ts";
import type { ReleaseToBePut } from "../domain/steps/approval-rules.ts";
import { approvalIn, PLAN, RELEASE } from "../domain/steps/approvals.ts";
import { conditionRules, versionIsApprovedForRelease } from "../domain/steps/condition-rules.ts";
import { isOver } from "../domain/steps/questions.ts";
import { notKept } from "../formats/change.ts";
import { readConfiguration } from "../formats/documents/configuration.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import type { FactsByMessage } from "../messages/message.ts";
import { OPENINGS, reviewItems } from "../messages/rules/close-out.ts";
import { readAnyText, replaceFile } from "../system/files.ts";
import { type Commit, COMMANDS, type NotAnswered, type Worktree } from "../system/git.ts";
import { locate, worktreesFolder } from "../system/owned.ts";
import { type AgentsOfRun, agentsOfRun } from "./agents-named.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "./caller.ts";
import { ask, askInTime, faultOfGit } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import { listsOnPlan, planOfRun, pointedFrom, progressOf } from "./plan-written.ts";
import { plansApproved } from "./recorded-run.ts";
import { type ComposedCheck, composedReleaseCheck } from "./release-checks.ts";
import { approvalsOf, type BranchFollowed, CONFIGURATION, followedBranchOf, proseOf, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { addToRun, factsOf, openRunOf } from "./runs.ts";
import { criteriaOfRun, judgedCriteria, planUnderWay, sinceAnApproval, stepFacts } from "./step-facts.ts";

/** A run with its plan, as its release is made of it. */
export interface RunToRelease extends Awaited<ReturnType<typeof planUnderWay>> {
  readonly under: RunUnderWay;
}
export const toRelease = async (under: RunUnderWay): Promise<RunToRelease> => ({ under, ...await planUnderWay(under) });

/** The version as it stands on the working branch. */
export interface StandingVersion {
  /** Null where the plan names none. */
  readonly branch: string | null;
  /** Null where the branch has no commit. */
  readonly head: Commit | null;
  /** The folder that has the branch checked out. Null where none has. */
  readonly folder: string | null;
  /** The top of that folder where it is a worktree beside the main checkout, which git names first of all. */
  readonly worktree: string | null;
  /** What waits there to be committed. */
  readonly uncommitted: readonly string[];
}
export async function versionOf({ under: { begun: { project } }, plan: { header: { workingBranch: branch } } }: RunToRelease): Promise<Result<StandingVersion, NotAnswered>> {
  if (branch === null) return succeeded({ branch, head: null, folder: null, worktree: null, uncommitted: [] });
  const [head, worktrees] = await Promise.all([askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` })), askInTime(COMMANDS.worktrees(project))]);
  if (!head.ok) return head;
  if (!worktrees.ok) return worktrees;
  const folder = worktrees.value.find((one) => one.branch === branch)?.path ?? null;
  const changes = folder === null ? succeeded([]) : await askInTime(COMMANDS.status(folder));
  return changes.ok ? succeeded({ branch, head: head.value, folder, worktree: folder === worktrees.value[0]?.path ? null : folder, uncommitted: changes.value.map(({ path }) => path) }) : changes;
}

/** Whether the project has a release check. */
export const hasReleaseCheck = ({ under: { configuration: { values } } }: Pick<RunToRelease, "under">): boolean => !isBlank(values["release-check"] ?? "");

/** The release check of the version, over everything since the last release. Null where no folder holds the version. */
export async function checkOfTheVersion({ under, plan: { header } }: RunToRelease, { branch, head, folder }: StandingVersion): Promise<Result<ComposedCheck | null, NotAnswered>> {
  return head === null || folder === null ? succeeded(null) : composedReleaseCheck({ ...under, header, since: null, head, tree: folder, branch });
}
/** Those of some files that the project names for its release check: in its own list of them, or as a word of one of the commands. */
export function filesOfTheCheck({ under: { begun: { project }, configuration: { values } } }: Pick<RunToRelease, "under">, files: readonly string[]): readonly string[] {
  const words = [values["release-check"], values["release-limits"]].flatMap((command) => command?.split(/[ \t]+/) ?? []);
  const named = new Set(words.map((word) => (isUnder(project, word) ? word.slice(project.length + 1) : word.replace(/^\.\//, ""))));
  const patterns = (values["release-check-files"] ?? []).map(matching);
  return files.filter((file) => named.has(file) || patterns.some((one) => one.test(file)));
}

// ---- what the run shows of it

const isOfProse = (since: CommitsSince): boolean => typeof since !== "string" && since.every(({ changes }) => changes === "prose");
/** What the reviews and the tests of a run say of its release, beside its criteria. */
export interface ShownRelease extends Awaited<ReturnType<typeof criteriaOfRun>> {
  readonly under: RunUnderWay;
  /** The same criteria, as the step that makes the release judges them. */
  readonly judged: readonly ReleasedCriterion[];
  /** Each question the plan asks for, as the release is judged by it. */
  readonly released: readonly ReleasedQuestion[];
  /** Of every question, in the order they were recorded. */
  readonly causes: readonly StandingCause[];
  /** What is told of the reviews, and of a test run the principal releases over. */
  readonly told: readonly ToldReview[];
}
export async function shownRelease(under: RunUnderWay): Promise<ShownRelease> {
  const shown = await criteriaOfRun(under);
  const { questions, head, said, branch, plan, criteria, approvals } = shown;
  const judged = judgedCriteria({ asked: { run: under.run, step: STEP_OF_THE_RELEASE }, plan, criteria, isSeen: (criterion) => approvalIn(approvals, criterion).is === "standing" });
  const released = questions.map((one): ReleasedQuestion => ({ question: one.question, state: questionState(one), causes: standingCauses(one), head }));
  const state = headState(said);
  const testRuns = under.run.waivers.filter(({ of, commit }) => (of === "full-test-run" ? state.is === "released-over" && state.commit === commit : of === "timed-test-run" && isOfProse(branch.since(commit))));
  return {
    ...shown, under, released, judged: judged.map((one, i) => ({ ...one, testWaits: criteria[i]?.test.from === "nowhere" })), causes: released.flatMap(({ causes }) => causes).toSorted((one, other) => byBytes(one.reading.at, other.reading.at)),
    told: reviewsToldWithARelease.decide({ links: inOneLine(questions.map(({ links }) => withEarlierDecisions(links))), testRuns }),
  };
}
/** The links of every question in the order of the record. A waiver of all the questions is a link of each, and is told once. */
function inOneLine(links: readonly (readonly ReviewLink[])[]): readonly ReviewLink[] {
  const once = new Map<unknown, ReviewLink>(links.flat().map((link) => [link.is === "reading" ? link.reading : link.by, link]));
  return linksInOrder([...once.values()]);
}

/** What the pull request of the release tells of its run. */
export async function factsToTell({ under: { run, begun, store }, plan, document, said, judged, told, causes }: ShownRelease): Promise<PullRequestFacts> {
  const { entries } = await factsOf(run.run, begun, store);
  const { addedFor } = workAdded({ plan, run, approvedPlans: await plansApproved(entries, store) });
  const records = recordsStated(document.head.values.adrs);
  return factsOfThePullRequest.decide({
    run, said, criteria: judged, reviews: told, causes, tasks: [...plan.tasks.keys()].map((task) => stateOfTask(run, task)),
    ownTasks: addedFor?.filter(({ because }) => because === "own-call").map(({ task }) => task) ?? null,
    decisionRecords: records.is === "named" ? records.records.map(nameIn) : [],
  });
}

// ---- what it waits for before the principal is asked

/** The steps before the close that what stands now has to satisfy. */
const BEFORE_THE_CLOSE = [6, 7, 8] as const satisfies readonly Step[];
/** Who is at work for the run, what its tasks wait for, and where the timed tests of the version stand. */
export interface UnderTheRelease extends AgentsOfRun {
  readonly order: BranchFollowed["order"];
  readonly timedTests: ToBeReleased;
}
export async function underTheRelease({ under, plan, branch }: ShownRelease): Promise<UnderTheRelease> {
  const { run, session, store } = under;
  // A reviewer another session started reads for this run as much as one of this session.
  const { agents, notRead } = await agentsOfRun(run.run, session.session, store);
  const { order, runs: { timed } } = await followedBranchOf(under, plan, agents);
  const newest = timed.is === "failed" ? timedTestResult(run, timed.commit) : null;
  // The direction goes over the result the principal was shown, and over none that came after it.
  const isReleasedOver = newest !== null && run.waivers.some(({ of, commit, at }) => of === "timed-test-run" && at > newest.at && isOfProse(branch.since(commit)));
  return { agents, notRead, order, timedTests: { timed, isReleasedOver } };
}
/** What may still hold the release back from being put to the principal, with the faults of its plan. */
export async function heldBack(shown: ShownRelease, { agents, order }: UnderTheRelease): Promise<{ readonly held: ReleaseToBePut; readonly faults: readonly Refusal[] }> {
  const { under, plan, questions, released } = shown;
  const { run, begun: { project: main } } = under;
  const [{ told }, ...steps] = await Promise.all([
    faultsOfThePlan(shown), ...BEFORE_THE_CLOSE.map((step) => stepFacts({ ...under, step, before: "next-step", commit: null })),
  ]);
  const recorded = new Set<string>(run.reviews.map(({ file }) => file));
  const isRecorded = ({ files }: Task): boolean => files.length > 0 && files.every(({ path }) => recorded.has(pointedFrom(path, { main })));
  const canStillPass = (one: QuestionAsRead): boolean => nextForAReview(waitingReviewOf(one, { run, plan, order })).next !== "ask-the-principal";
  return {
    faults: told,
    held: {
      reviewers: agents.filter((entry) => isOpen(entry) && REVIEWERS.has(roleOf(entry.role))).map(agentName),
      unrecorded: reviewsOfLaterWork(plan, progressOf(run)).filter((task) => !isRecorded(task)).map(({ id }) => id),
      unread: released.filter((one, at) => consult([releaseHoldsNothingUnread], one, [], "never").length > 0 || questions[at]?.isUnread === true).map(({ question }) => question),
      mending: questions.filter((one, at) => released[at]?.state.is === "failing" && canStillPass(one)).map(({ question }) => question),
      refused: steps.flatMap((facts) => consult(conditionRules, facts, [], "never")),
    },
  };
}
/** The approvals that are put with the release: its own, and each that a task waits for that is not over. A decision has an answer of its own. */
export function approvalsPutWith({ under: { run }, plan: { tasks }, approvals, head }: ShownRelease, releaseHolds: boolean): readonly ReleasedApproval[] {
  const open = [...tasks.values()].filter(({ id }) => !isOver(stateOfTask(run, id).is));
  const waited = open.flatMap(approvalsNamedBy).filter((name) => name !== PLAN && ![...run.decisions.keys()].some((one) => one === name));
  return [...new Set([RELEASE, ...waited])].map((name) => {
    const approval = approvalIn(approvals, name);
    return { approval, holds: name === RELEASE ? releaseHolds : approval.is === "standing" && (name !== "merge" || approval.given.commit === head) };
  });
}
/** What the run holds that one may recommend against, each by its key. */
export const heldByTheRun = ({ plan: { tasks }, criteria, causes }: ShownRelease): readonly string[] =>
  [...causes.map(({ reading, cause }) => `finding:${causeName(reading, cause)}`), ...criteria.map(({ criterion: { id } }) => `criterion:${id}`), ...[...tasks.keys()].map((id) => `task:${id}`)];
/** What the record says, in its order. */
export const entriesOf = async ({ under: { run, begun, store } }: Pick<ShownRelease, "under">): Promise<readonly RunEntry["entry"][]> => (await factsOf(run.run, begun, store)).entries.map(({ entry }) => entry);

// ---- what a pull request of it rests on

/** The plan as it stands, in the ways it breaks the rules its write is held to. */
export async function faultsOfThePlan({ under: { run, begun }, text, written, reading }: Pick<RunToRelease, "under" | "text" | "written" | "reading">): Promise<{ readonly faults: number; readonly told: readonly Refusal[] }> {
  if (text === null) return { faults: 1, told: [] };
  const plan = await planOfRun({ file: begun.plan, document: written, present: text, at: begun.plan, pointsTo: (pointer) => pointedFrom(pointer, { main: begun.project }) }, run);
  const told = listsOnPlan(plan, "never").flatMap((asked) => asked());
  return { faults: reading.valid ? told.length : Math.max(told.length, 1), told };
}
/** The line of the configuration that gives a setting a value it cannot have. Null where there is none. */
export function lineNotRead({ bytes }: RunUnderWay["configuration"], setting: string): number | null {
  const read = readConfiguration(succeeded(bytes));
  return read.ok && read.value.found ? read.value.value.faults.find((one) => "key" in one && one.key === setting)?.line ?? null : null;
}

/** The page people wrote for it, and the template the project wants it by. */
export interface WrittenRequest {
  readonly file: string;
  /** Null where there is none, and where it is there and cannot be read, which `isUnread` tells. */
  readonly page: RequestPage | null;
  readonly isUnread: boolean;
  /** The template's path as the project names it. Null where it names none. */
  readonly named: string | null;
  /** Null where it cannot be read. */
  readonly text: string | null;
}
export async function requestWrittenFor({ begun: { project, recordFolder }, configuration: { values } }: RunUnderWay): Promise<WrittenRequest> {
  const file = pathIn(recordFolder, PAGE_OF_A_REQUEST);
  const named = values["pr-template"] ?? null;
  const [page, template] = await Promise.all([readAnyText(file), named === null || isBlank(named) ? null : readAnyText(pathIn(project, named))]);
  return {
    file, page: page.ok && page.value !== null ? requestPageIn(page.value) : null, isUnread: !page.ok, named: named === null || isBlank(named) ? null : named, text: template?.ok === true ? template.value : null,
  };
}
/** Its name in the folder of the run's records. */
const PAGE_OF_A_REQUEST = "pr-summary.md";

// ---- a correction of it

/** What changed since the release was approved, as the rules on a correction ask it. */
export interface ChangeSinceTheApproval {
  readonly version: string | null;
  /** Null where it was not approved. */
  readonly approved: Commit | null;
  readonly head: Commit | null;
  /** Whether the head holds the approved commit. */
  readonly isPast: boolean;
  /** Each that a commit since changed, one that was changed back among them. Empty where the head does not hold that commit. */
  readonly files: readonly ChangedFile[];
  /** The list of changes at each of the two. */
  readonly before: string | null;
  readonly after: string | null;
}
export async function changeSinceTheApproval({ under, plan: { header } }: RunToRelease): Promise<Result<ChangeSinceTheApproval, NotAnswered>> {
  const { begun: { project }, configuration: { values } } = under;
  const { release: version, workingBranch: branch } = header;
  const release = approvalIn(await approvalsOf(under, header), RELEASE);
  const approved = release.is === "absent" ? null : release.given.commit;
  const at = branch === null ? succeeded(null) : await askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` }));
  if (!at.ok) return at;
  const head = at.value;
  const nothing = { version, approved, head, isPast: false, files: [], before: null, after: null };
  if (branch === null || approved === null || head === null) return succeeded(nothing);
  const isPast = await askInTime(COMMANDS.isHeldBy(project, { commit: approved, by: head }));
  if (!isPast.ok || !isPast.value) return isPast.ok ? succeeded(nothing) : isPast;
  const [changes, before, after] = await Promise.all([askInTime(COMMANDS.changesSince(project, { branch, since: approved })), listOfChangesAt(project, approved), listOfChangesAt(project, head)]);
  if (!changes.ok) return changes;
  if (!before.ok) return before;
  if (!after.ok) return after;
  const prose = proseOf(project, values);
  const files = [...new Set(changes.value.flatMap(({ paths }) => paths))].map((path) => ({ path, isProse: isProse(path, prose), isOfTheRelease: isOfTheRelease(path) }));
  return succeeded({ version, approved, head, isPast: true, files, before: before.value, after: after.value });
}
/** Null where the commit has none. */
export async function listOfChangesAt(project: string, commit: Commit): Promise<Result<string | null, NotAnswered>> {
  const read = await askInTime(COMMANDS.fileAt(project, { commit, path: CHANGELOG }));
  return read.ok ? succeeded(read.value.raw) : read.error.why === "refused" ? succeeded(null) : read;
}

// ---- where a part of its entry is committed

interface AskedPlaces {
  readonly at: RunToRelease;
  readonly worktrees: readonly Worktree[];
  /** Of the task the part is written for. */
  readonly task: TaskState;
  /** The folder the call comes from. */
  readonly folder: string;
}
/** The branches a part of the entry may be committed on. */
export async function placesOfAPart({ at: { under: { begun: { project }, store }, plan: { header } }, worktrees, task, folder }: AskedPlaces): Promise<Result<Readonly<Record<"ofTheTask" | "ofTheCall" | "working", PlacedBranch | null>>, NotAnswered>> {
  const { workingBranch: working, integrationBranch } = header;
  const isProtected = (branch: string): boolean => takesInProtected(branch) || branch === integrationBranch;
  const placed = async (branch: string | null, at: string | null): Promise<Result<PlacedBranch | null, NotAnswered>> => {
    if (branch === null) return succeeded(null);
    const commit = await askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` }));
    return commit.ok ? succeeded({ branch, commit: commit.value, folder: at ?? project }) : commit;
  };
  const branchIn = (path: string | null): Promise<Result<PlacedBranch | null, NotAnswered>> => {
    const branch = worktrees.find((one) => one.path === path)?.branch ?? null;
    return placed(branch === null || branch === working || isProtected(branch) ? null : branch, path);
  };
  // A task that waits to land, or has landed, lands as it was made ready, and a commit after that would be left behind.
  const worktree = task.is === "working" || task.is === "returned" ? task.started.worktree : null;
  const owner = worktree === null ? null : (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1)?.path ?? null;
  const [ofTheTask, ofTheCall, ofTheRun] = await Promise.all([branchIn(owner), ask(COMMANDS.top(folder)).then(branchIn), placed(working, worktrees.find(({ branch }) => branch === working)?.path ?? null)]);
  if (!ofTheTask.ok) return ofTheTask;
  if (!ofTheCall.ok) return ofTheCall;
  return ofTheRun.ok ? succeeded({ ofTheTask: ofTheTask.value, ofTheCall: ofTheCall.value, working: ofTheRun.value }) : ofTheRun;
}

// ---- the call of a tool on it

export const byGit = (error: NotAnswered): ToolAnswer => not({ message: "release-git-not-answered", facts: faultOfGit(error) });
/** The run a call is made in, with its plan, or what the tool answers where there is none to go on with. */
export async function runOfTheCall(called: Called): Promise<{ readonly at: RunToRelease } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  const read = own.ok ? await underWayRead(own.value.run, called) : { answer: own.error };
  return "answer" in read ? read : { at: await toRelease(read.under) };
}
/** A run with its project's configuration. One that nobody can read is told, for what it asks of a release is then not known. */
export async function underWayRead(run: RunState, called: Called): Promise<{ readonly under: RunUnderWay } | { readonly answer: ToolAnswer }> {
  const under = await runUnderWay(run, called.caller.session, called.store);
  return under.configuration.isRead ? { under } : { answer: not({ message: "release-configuration-not-read", facts: { file: pathIn(under.begun.project, CONFIGURATION) } }) };
}
type Recorded = FactsByMessage["release-not-recorded"];
/** Adds an entry for the call. It gives what the tool says where that could not be done. */
export async function added({ run }: RunState, entry: Extract<RunEntry["entry"], { readonly kind: Recorded["kind"] }>, called: Called): Promise<Said | null> {
  const why = notKept(await addToRun(run, called.caller.session, entry, called, called.call));
  return why === null ? null : { message: "release-not-recorded", facts: { kind: entry.kind, why } };
}

const APPROVED = [versionIsApprovedForRelease] as const;
/** Why the principal's approval is not one of this version. */
export async function unapprovedOf({ under, shown, header, head }: Pick<RunToRelease, "under"> & { readonly shown: ShownRelease; readonly header: RunToRelease["plan"]["header"]; readonly head: Commit }, called: Pick<Called, "opened">) {
  const release = approvalIn(shown.approvals, RELEASE);
  const approvedAt = release.is === "absent" ? null : release.given.commit;
  const since = approvedAt === null ? [] : await sinceAnApproval(approvedAt, under, header, shown.branch);
  return consult(APPROVED, { step: STEP_OF_THE_RELEASE, before: "next-step", approvals: shown.approvals, isMerged: true, approvedAt, head, since }, openedIn(APPROVED, called), "never");
}

// ---- writing a part of its entry

export const SAYS_WHAT = [releaseSaysWhatGoesWrong] as const;
const TAKES_IT = [branchCanTakeAPart] as const;
const HAS_ITS_ENTRY = [partHasItsEntry] as const;
const NEEDS_NONE = [partNeedsNoWriting] as const;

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

export interface PartOfTheEntry {
  readonly at: RunToRelease;
  readonly shown: Pick<ShownRelease, "causes" | "told" | "questions">;
  readonly part: EntryPart;
  /** The task it is written for, or the version it is published with, and then on the working branch as long as that stands at this commit. */
  readonly into: { readonly task: TaskId } | { readonly version: Commit };
}
export interface PutIntoTheEntry extends ToolAnswer {
  /** Null where the entry was left as it is. */
  readonly commit: Commit | null;
}
const notPut = ({ did: isDone, says }: ToolAnswer): PutIntoTheEntry => ({ did: isDone, says, commit: null });
/** The lines of a part's list. The entry goes to the host with the branch, where others read it. */
export const itemsOf = (part: EntryPart, { told, causes }: { readonly told: readonly ToldReview[]; readonly causes: ShownRelease["causes"] }): readonly MaskedText[] => (part === "reviews" ? reviewItems(told) : knownLimitsOfARelease.decide(causes)).map(maskPage);
/** Commits one part of the version's entry, by itself, where the entry is written. */
export async function putIntoTheEntry({ at, shown: { causes, told, questions }, part, into }: PartOfTheEntry, called: Called): Promise<PutIntoTheEntry> {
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
