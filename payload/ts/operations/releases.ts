// What a release rests on, gathered for the tools that publish one and for whoever has to know of it: the version as the working branch
// holds it, and the project's own check over all it brings. It judges nothing.
import { consult } from "../core/consult.ts";
import { type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { isUnder, nameIn, pathIn } from "../core/text/paths.ts";
import { byBytes } from "../core/text/order.ts";
import { agentName, agentsHeld, isOpen } from "../domain/agents/entries.ts";
import { roleOf } from "../domain/agents/roles.ts";
import type { ChangedFile } from "../domain/close-out/correction.ts";
import { CHANGELOG, type PlacedBranch, reviewsToldWithARelease, type ToldReview } from "../domain/close-out/list-of-changes.ts";
import { factsOfThePullRequest, type PullRequestFacts, type RequestPage, requestPageIn } from "../domain/close-out/pull-request.ts";
import type { ReleasedApproval, ReleasedCriterion } from "../domain/close-out/release.ts";
import { causeName, nextForAReview, type QuestionAsRead, questionState, type ReviewLink, type StandingCause, standingCauses, withEarlierDecisions } from "../domain/evidence/reviews.ts";
import { type ReleasedQuestion, REVIEWERS } from "../domain/evidence/rules.ts";
import { type CommitsSince, headState } from "../domain/evidence/test-runs.ts";
import { isOfTheRelease, isProse } from "../domain/landing/changed-paths.ts";
import { takesInProtected } from "../domain/permissions/pushes.ts";
import { matching } from "../domain/plan/files.ts";
import { recordsStated } from "../domain/plan/header.ts";
import { STEP_OF_THE_RELEASE } from "../domain/plan/steps.ts";
import { reviewsOfLaterWork } from "../domain/plan/task-rules.ts";
import type { Step, Task } from "../domain/plan/types.ts";
import { waitingReviewOf } from "../domain/report/open-questions.ts";
import { stateOfTask, workAdded } from "../domain/report/work.ts";
import type { Refusal } from "../domain/declared.ts";
import type { TaskState } from "../domain/run/types.ts";
import type { ReleaseToBePut } from "../domain/steps/approval-rules.ts";
import { approvalIn, PLAN, RELEASE } from "../domain/steps/approvals.ts";
import { commitIsJudgedByASoundPlan, conditionRules } from "../domain/steps/condition-rules.ts";
import { isOver } from "../domain/steps/questions.ts";
import { readConfiguration } from "../formats/documents/configuration.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS, type NotAnswered, type Worktree } from "../system/git.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import { listsOnPlan, planOfRun, pointedFrom, progressOf } from "./plan-written.ts";
import { plansApproved } from "./recorded-run.ts";
import { type ComposedCheck, composedReleaseCheck } from "./release-checks.ts";
import { approvalsOf, followedBranchOf, proseOf, type RunUnderWay } from "./run-read.ts";
import { factsOf } from "./runs.ts";
import { otherSessionsOf } from "./sessions.ts";
import { criteriaOfRun, judgedCriteria, planUnderWay, stepFacts } from "./step-facts.ts";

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
  const isOfProse = (since: CommitsSince): boolean => typeof since !== "string" && since.every(({ changes }) => changes === "prose");
  const testRuns = under.run.waivers.filter(({ of, commit }) => (of === "full-test-run" ? state.is === "released-over" && state.commit === commit : of === "timed-test-run" && isOfProse(branch.since(commit))));
  return {
    ...shown, under, released, judged: judged.map((one, i) => ({ ...one, testWaits: criteria[i]?.test.from === "nowhere" })), causes: released.flatMap(({ causes }) => causes).toSorted((one, other) => byBytes(one.reading.at, other.reading.at)),
    told: reviewsToldWithARelease.decide({ links: inOneLine(questions.map(({ links }) => withEarlierDecisions(links))), testRuns }),
  };
}
/** The links of every question in the order of the record. A waiver of all the questions is a link of each, and is told once. */
function inOneLine(links: readonly (readonly ReviewLink[])[]): readonly ReviewLink[] {
  const once = new Map<unknown, ReviewLink>(links.flat().map((link) => [link.is === "reading" ? link.reading : link.by, link]));
  const at = (link: ReviewLink): string => (link.is === "reading" ? link.reading.at : link.by.at);
  return [...once.values()].toSorted((one, other) => byBytes(at(one), at(other)));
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
/** What may still hold the release back from being put to the principal, with the faults of its plan. */
export async function heldBack(shown: ShownRelease): Promise<{ readonly held: ReleaseToBePut; readonly faults: readonly Refusal[] }> {
  const { under, plan, questions, released } = shown;
  const { run, begun: { project: main }, session, store } = under;
  // A reviewer another session started reads for this run as much as one of this session.
  const agents = agentsHeld([session, ...await otherSessionsOf(session.session, store)]).map(({ entry }) => entry).filter((entry) => entry.run === run.run);
  const [{ order }, { faults, told }, ...steps] = await Promise.all([
    followedBranchOf(under, plan, agents), faultsOfThePlan(shown), ...BEFORE_THE_CLOSE.map((step) => stepFacts({ ...under, step, before: "next-step", commit: null })),
  ]);
  const recorded = new Set<string>(run.reviews.map(({ file }) => file));
  const isRecorded = ({ files }: Task): boolean => files.length > 0 && files.every(({ path }) => recorded.has(pointedFrom(path, { main })));
  const canStillPass = (one: QuestionAsRead): boolean => nextForAReview(waitingReviewOf(one, { run, plan, order })).next !== "ask-the-principal";
  return {
    faults: told,
    held: {
      reviewers: agents.filter((entry) => isOpen(entry) && REVIEWERS.has(roleOf(entry.role))).map(agentName),
      unrecorded: reviewsOfLaterWork(plan, progressOf(run)).filter((task) => !isRecorded(task)).map(({ id }) => id),
      unread: released.flatMap(({ question, state }, at) => (state.is === "not-read" || (state.is === "not-covered" && state.owes === "reading") || questions[at]?.isUnread === true ? [question] : [])),
      mending: questions.filter((one, at) => released[at]?.state.is === "failing" && canStillPass(one)).map(({ question }) => question),
      refused: [...consult([commitIsJudgedByASoundPlan], { step: STEP_OF_THE_RELEASE, before: "commit", faults }, [], "never"), ...steps.flatMap((facts) => consult(conditionRules, facts, [], "never"))],
    },
  };
}
/** The approvals that are put with the release: its own, and each that a task waits for that is not over. A decision has an answer of its own. */
export function approvalsPutWith({ under: { run }, plan: { tasks }, approvals, head }: ShownRelease, releaseHolds: boolean): readonly ReleasedApproval[] {
  const open = [...tasks.values()].filter(({ id }) => !isOver(stateOfTask(run, id).is));
  const waited = open.flatMap(({ needs }) => needs.flatMap((need) => (need.on === "approval" && need.name !== PLAN && ![...run.decisions.keys()].some((one) => one === need.name) ? [need.name] : [])));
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
  readonly page: RequestPage | null;
  /** The template's path as the project names it. Null where it names none. */
  readonly named: string | null;
  /** Null where it cannot be read. */
  readonly text: string | null;
}
export async function requestWrittenFor({ begun: { project, recordFolder }, configuration: { values } }: RunUnderWay): Promise<WrittenRequest> {
  const file = pathIn(recordFolder, PAGE_OF_A_REQUEST);
  const named = values["pr-template"] ?? null;
  const textAt = async (path: string): Promise<string | null> => {
    const read = await readAnyText(path);
    return read.ok ? read.value : null;
  };
  const [page, text] = await Promise.all([textAt(file), named === null || isBlank(named) ? null : textAt(pathIn(project, named))]);
  return { file, page: page === null ? null : requestPageIn(page), named: named === null || isBlank(named) ? null : named, text };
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
