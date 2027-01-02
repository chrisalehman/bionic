// What the tools on landings do. Each gathers what the rules ask, lets them decide, and only then changes anything: git first, and the run's
// record after it, so that the record never says of the working branch what it does not hold. bionic starts no command of the project's: the
// orchestrator types the check, and what the harness reported of it is read here.
import type { RawText } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, TaskId, WorktreeId } from "../../core/ids.ts";
import { maskCommand, type MaskedText } from "../../core/mask.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { short } from "../../core/text/commit.ts";
import { pathIn } from "../../core/text/paths.ts";
import { type Result, succeeded } from "../../core/result.ts";
import { secondsBetween } from "../../core/time.ts";
import { noChangeToWhatIsNoWorktree, noLandingWithStateFolder } from "../../domain/agents/worktrees.ts";
import { releaseCheckLeavesItsCopy } from "../../domain/close-out/release-check.ts";
import type { Refusal } from "../../domain/declared.ts";
import {
  passingTestRunNeedsAShownFailure,
} from "../../domain/evidence/rules.ts";
import { testRunAt, typedAs } from "../../domain/evidence/test-runs.ts";
import { actionByHand, landingByHandLeavesItsReason, landingByHandSaysItsTaskReady, landingByHandWaitsForNone, mergeByHandLandsItsTasks, testsNamedByHandPassedInTheWork } from "../../domain/landing/by-hand.ts";
import { branchToLandOntoIsThere, changeIsNotOfWhatStandsAlready, documentsOfAChange, landingOverAnObjectionGetsItsEntry, noLandingFromNoBranch, noLandingOfNothing, noLandingOfUnadmittedCommit, noLandingOfUncommittedWork, noLandingOntoProtectedBranch, objectionIsToldOnceItLanded, workingBranchHasOneCheckout } from "../../domain/landing/change.ts";
import { isProse } from "../../domain/landing/changed-paths.ts";
import { landingCheckPassed, type NeededCheck, noLandingCheckUnderAHalt, releaseCheckIsTakenFromTheWorkingBranch, stateOfALanding } from "../../domain/landing/check.ts";
import { copyAtTheCodeHostIsTold, noLandingWhileTheCodeHostIsBehind } from "../../domain/landing/code-host.ts";
import { generatedFileIsMadeAgain, generatedFilesAreToBeMadeAgain, mergeChangesOnlyGeneratedFiles, unfinishedMergeOfALanding } from "../../domain/landing/generated-files.ts";
import { endOfAMove, landingGetsItsEntry, landingIsRecordedOnceTheBranchMoved, landingMergeIsMade, lostLandingIsDecidedAgain, moveOfTheWorkingBranch, noMoveUnderATestRun } from "../../domain/landing/merge.ts";
import { landingQueueOf, landingWaitsItsTurn, noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued, tasksBefore } from "../../domain/landing/queue.ts";
import {
  integrationTaskWaitsForTheReviews, recordTaskHasNoWorktree, reviewTaskCoversTheHead, reviewTaskHasItsReview, taskNamesItsOneRecord, testTaskWaitsForAFullTestRun, walkTaskHasItsWalk,
} from "../../domain/landing/record-tasks.ts";
import {
  fixNamesItsClass, goalHasItsResult, landingNamesATaskOfThePlan, noLandingIntoAnotherRun, noLandingOfIntegrationTask, noLandingOfTaskNotAtWork, noLandingOnInvalidPlan, noLandingPastTheReviewedHead,
  noLandingUnderUnreadInstructions, noLandingWithOpenPlaces,
} from "../../domain/landing/task-rules.ts";
import type { BranchMove, MergeStatus, QueuedTask } from "../../domain/landing/types.ts";
import { takesInProtected } from "../../domain/permissions/pushes.ts";
import { writesCode } from "../../domain/plan/files.ts";
import { questionsOf } from "../../domain/plan/readers.ts";
import { STEP_OF_THE_REVIEWS } from "../../domain/plan/steps.ts";
import { isARecord } from "../../domain/plan/task-rules.ts";
import type { Task } from "../../domain/plan/types.ts";
import { hasLanded, stateOfTask, tasksOfCauses } from "../../domain/report/work.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { manualActionSaysWhy } from "../../domain/run/rules.ts";
import type { RunState } from "../../domain/run/types.ts";
import type { GivenOpinionOnAText } from "../../domain/steps/opinions.ts";
import { noOpinionWasGiven } from "../../domain/steps/question-rules.ts";
import { opinionsOn } from "../../domain/steps/recorded-decisions.ts";
import { notKept } from "../../formats/change.ts";
import { readConfiguration } from "../../formats/documents/configuration.ts";
import { type RunEntry, runRecord } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { readAnyText } from "../../system/files.ts";
import { type Commit, COMMANDS, type NotAnswered, REMOTE } from "../../system/git.ts";
import { holds } from "../../system/paths.ts";
import { addAndRead } from "../added.ts";
import { type Called, did, directed, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { known } from "../checkout.ts";
import { type BranchNow, branchNow, nextCommand } from "../full-test-runs.ts";
import { ask, askInTime, askOrFault, faultOfGit, headOfBranch } from "../git-answers.ts";
import { markShown } from "../instructions.ts";
import { failsOnUnread, recordAt } from "../kept.ts";
import {
  answersAFailedReview, type AtWork, atWork, branchIn, broughtBy, criteriaShown, evidenceAt, goalsReadFrom, isMerged, notCoveredOf, type OwnWorktree, recordOf, reviewsLeftOut, rulesOnPlanBroken,
  stateOfTheHead, taskOf, worktreeAt, worktreeOfRecord, worktreeStarted,
} from "../landing-tasks.ts";
import {
  changedSince, checkIsSet, checkOfALanding, checkoutsOf, clearLandings, copyAtTheCodeHost, joinedBy, type LandingPlace, neededCheck, placeOfALanding, standsAt, testRunsMadeIn,
} from "../landings.ts";
import { testRunsKeptUnder } from "../named-commands.ts";
import { opinionStandingOn } from "../opinions.ts";
import { CHECKS_FROM, copyOfChecks } from "../release-checks.ts";
import { CONFIGURATION, isUnderWay, proseOf } from "../run-read.ts";
import { addToRun, openRunOf } from "../runs.ts";
import { TEST_RUN } from "../shell-call-ended.ts";
import { unadmittedCommitsAt } from "../unadmitted-commits.ts";

type Entry = RunEntry["entry"];
const byGit = (error: NotAnswered): ToolAnswer => not({ message: "landing-git-not-answered", facts: faultOfGit(error) });

// ---- the run of a call

type Recorded = FactsByMessage["landing-not-recorded"];
const notRecorded = (kind: Recorded["kind"], task: Recorded["task"], why: string): ToolAnswer => not({ message: "landing-not-recorded", facts: { kind, task, why } });
/** Adds an entry for the call. It gives back what the tool answers where that could not be done. */
async function added(run: RunState, entry: Extract<Entry, { readonly kind: Recorded["kind"] }>, called: Called): Promise<ToolAnswer | null> {
  const why = notKept(await addToRun(run.run, called.caller.session, entry, called, called.call));
  return why === null ? null : notRecorded(entry.kind, "task" in entry ? entry.task : "", why);
}

type Landed = Extract<Entry, { readonly kind: "landed" }>;
type OverObjection = Extract<Entry, { readonly kind: "landing-objected-to" }>;
/** The run a call changes, as it stands once every task whose work the working branch holds has its entry, and the entries that were added for it. */
interface Settled {
  readonly at: AtWork;
  readonly landed: readonly Landed[];
  readonly objections: readonly OverObjection[];
}
/** A configuration nobody can read would count as one without a check, and everything would land by it. */
async function atWorkNow(called: Called): Promise<{ readonly at: AtWork } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  if (!own.ok) return { answer: own.error };
  const at = await atWork(own.value.run, called);
  return at.under.configuration.isRead ? { at } : { answer: not({ message: "landing-configuration-not-read", facts: { file: pathIn(at.under.begun.project, CONFIGURATION) } }) };
}
/** What every one of these tools does first. Where there is no run to go on with, it gives what the tool answers. */
async function runOfTheCall(called: Called): Promise<Settled | { readonly answer: ToolAnswer }> {
  const own = await atWorkNow(called);
  if ("answer" in own) return own;
  const { at } = own;
  const held = await heldWithNoEntry(at);
  if (!held.ok) return { answer: byGit(held.error) };
  const landed = held.value;
  for (const entry of landed) {
    const fault = await added(at.under.run, entry, called);
    if (fault !== null) return { answer: fault };
  }
  const now = landed.length === 0 ? own : await atWorkNow(called);
  if ("answer" in now) return now;
  const { fault, objections } = await objectionsRecorded(now.at.under, called);
  return fault === null ? { ...now, landed, objections } : { answer: fault };
}
/** Adds what says that a change landed over an objection, for each that has its landing and not this, and gives what was added. */
async function objectionsRecorded({ run, store }: Pick<AtWork["under"], "run" | "store">, called: Called): Promise<{ readonly objections: readonly OverObjection[]; readonly fault: ToolAnswer | null }> {
  const said = entriesOfKind(await recordAt(runRecord, { run: run.run }, store, failsOnUnread), "task-ready");
  const objections = landingOverAnObjectionGetsItsEntry.decide({ run, ready: new Map(said.map(({ task, commit }) => [task, commit])) });
  for (const entry of objections) {
    const fault = await added(run, entry, called);
    if (fault !== null) return { objections, fault };
  }
  return { objections, fault: null };
}
/** The entries the run lacks of the work its working branch holds: of each landing whose move has none, or else of what somebody brought there with git. */
async function heldWithNoEntry(at: AtWork): Promise<Result<readonly Landed[], NotAnswered>> {
  const { under: { run, begun: { project } }, read: { plan: { header: { workingBranch: branch } } } } = at;
  const head = await headOfBranch(project, branch);
  if (!head.ok) return head;
  if (head.value === null || branch === null) return succeeded([]);
  const moved: Landed[] = [];
  for (const waiting of landingQueueOf(run)) {
    const now = await movedFor(waiting, branch, at);
    if (!now.ok) return now;
    const entry = landingGetsItsEntry.decide({ waiting, ...now.value });
    if (entry !== null) moved.push(entry);
  }
  return succeeded(moved.length > 0 ? moved : await mergedByHand({ branch, head: head.value }, at));
}
/** Whether the working branch went to the commit that was prepared for a task, and whether that commit was checked. */
async function movedFor({ task, prepared }: QueuedTask, branch: string, { under, read: { plan: { header } } }: AtWork): Promise<Result<Omit<Parameters<typeof landingGetsItsEntry.decide>[0], "waiting">, NotAnswered>> {
  const { project } = under.begun;
  const made = prepared === null ? succeeded(null) : await askOrFault(COMMANDS.commitsSince(project, { branch, since: prepared.base }));
  if (!made.ok) return made;
  const since = made.value;
  if (prepared === null || since?.includes(prepared.commit) !== true) return succeeded({ since, passed: false });
  const joins = await joinedBy(project, prepared);
  if (!joins.ok) return joins;
  if (joins.value === null) return succeeded({ since, passed: false });
  const place = placeOfALanding(project, { base: prepared.base, joins: joins.value });
  if (!place.ok) return place;
  const check = await checkOfALanding({ ...under, header, joined: prepared, folder: place.value.folder });
  if (!check.ok) return check;
  const { command } = check.value;
  return succeeded({ since, passed: command === null || landingCheckPassed.decide(await neededCheck({ task, commit: prepared.commit }, place.value, command, under)) === null });
}
/** The tasks whose work somebody brought to the working branch with git alone. */
async function mergedByHand({ branch, head }: { readonly branch: string; readonly head: Commit }, { under: { run, begun: { project }, store }, read: { plan: { header } } }: AtWork): Promise<readonly Landed[]> {
  const states = [...run.tasks];
  const landings = states.flatMap(([, state]) => (state.is === "landed" ? [state.landed] : [])).toSorted((one, other) => secondsBetween(other.at, one.at));
  const [isLanding, from] = [landings.some(({ commit }) => commit === head), landings.at(-1)?.commit ?? header.base];
  const since = isLanding || from === null ? null : await ask(COMMANDS.commitAt(project, { name: from }));
  if (since === null) return [];
  const brought = await ask(COMMANDS.everyCommitSince(project, { branch, since }));
  const tasks = await Promise.all(states.map(async ([task, state]) => {
    const worktree = "started" in state ? state.started.worktree : null;
    const made = worktree === null ? [] : await madeIn(await worktreeOfRecord(worktree, store));
    const isHeld = async (commit: Commit, by: Commit): Promise<boolean> => (await ask(COMMANDS.isHeldBy(project, { commit, by }))) === true;
    const holdsReadyWork = state.is === "ready" && (await isHeld(state.ready.commit, head)) && (await Promise.all(made.map((one) => isHeld(one, state.ready.commit)))).includes(true);
    return { task, hasLanded: hasLanded(run, task), holdsReadyWork, made };
  }));
  return mergeByHandLandsItsTasks.decide({ head, isLanding, brought, tasks });
}
/** The commits that were made in a worktree. None where it is gone, for git told them there alone, and in a folder that is left in its place git answers for the project round it. */
async function madeIn(own: OwnWorktree | null): Promise<readonly Commit[]> {
  const top = own === null ? null : await ask(COMMANDS.top(own.path));
  return own === null || top === null || !holds(own.path, top) ? [] : await ask(COMMANDS.commitsMadeIn(own.path)) ?? [];
}

// ---- the commit the checks are read from

const FROM_THE_BRANCH = [releaseCheckIsTakenFromTheWorkingBranch] as const;
export async function setCheck({ given: { commit: named }, ...called }: Called & { readonly given: { readonly commit: string | null } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { under: { run, begun: { project }, configuration }, read: { plan: { header: { workingBranch: branch } } } } = own.at;
  const head = await headOfBranch(project, branch);
  if (!head.ok) return byGit(head.error);
  const commit = named === null ? head : await askInTime(COMMANDS.commitAt(project, { name: named }));
  if (!commit.ok) return byGit(commit.error);
  const isHeld = commit.value === null || head.value === null ? false : await ask(COMMANDS.isHeldBy(project, { commit: commit.value, by: head.value }));
  const refused = consult(FROM_THE_BRANCH, { branch, named: named ?? head.value ?? "", head: head.value, isHeld }, openedIn(FROM_THE_BRANCH, called), "never");
  if (refused.length > 0 || commit.value === null) return not(...refused);

  const fault = await added(run, { kind: "setting-chosen", setting: CHECKS_FROM, value: commit.value, direction: directed(called) }, called);
  return fault ?? did({ message: "landing-checks-set", facts: { commit: commit.value, hasCheck: !isBlank(configuration.values["release-check"] ?? "") } });
}

// ---- out of the queue

const OUT = [noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued] as const;
/** Why the record says a task left the queue, for a reader to put into words. Who had it done is in the entry's direction. */
const WITHDRAWN = "withdrawn";
export async function withdraw({ given: { task }, ...called }: Called & { readonly given: { readonly task: TaskId } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const before = own.at.under.run;
  const refused = consult(OUT, { queue: landingQueueOf(before), task, is: stateOfTask(before, task).is }, openedIn(OUT, called), "never");
  if (refused.length > 0) return not(...refused);

  const gone = await addAndRead(before, { kind: "landing-returned", task, reason: WITHDRAWN, direction: called.direction }, called);
  if (!gone.ok) return notRecorded("landing-returned", task, gone.error);
  // Another session may have landed it or taken it out since it was read.
  const queue = landingQueueOf(gone.value.run);
  if (!gone.value.counts) return not(...consult(OUT, { queue, task, is: stateOfTask(gone.value.run, task).is }, openedIn(OUT, called), "never"));
  return did({ message: "landing-withdrawn", facts: { task, queue: queue.map((one) => one.task), ...await clearedFor(task, own.at, null) } });
}

/** Removes what was made to land a task in, and gives the folders that stay. */
async function clearedFor(task: TaskId, { under: { run, begun, store } }: AtWork, keep: WorktreeId | null): Promise<Pick<FactsByMessage["landing-landed"], "left" | "isLeftKnown">> {
  const entries = await recordAt(runRecord, { run: run.run }, store, failsOnUnread);
  const left = await clearLandings(begun.project, entriesOfKind(entries, "task-ready").flatMap((one) => (one.task === task ? [one.commit] : [])), keep);
  return { left: left ?? [], isLeftKnown: left !== null };
}

// ---- a landing

type Says = readonly Said[];
/** The lists of rules are asked one after another, and what one is asked about is gathered only once none before it refused. */
async function firstRefusal(...lists: readonly (() => Promise<Says>)[]): Promise<Says> {
  for (const asked of lists) {
    const says = await asked();
    if (says.length > 0) return says;
  }
  return [];
}
const after = (says: Says, answer: ToolAnswer): ToolAnswer => ({ ...answer, says: [...says, ...answer.says] });

/** A task that is to land, in the run it is of. A landing by hand waits for nobody, and is not asked what only an agent can answer. */
interface Landing {
  readonly at: AtWork;
  readonly task: Task;
  readonly how: Landed["how"];
}
interface FromWorktree extends Landing {
  readonly work: OwnWorktree;
  /** Why the work is landed by hand, and who decided it. */
  readonly byHand: { readonly why: string } | null;
}

const NAMED = [noLandingIntoAnotherRun, landingNamesATaskOfThePlan] as const;
const AT_WORK = [noLandingOfTaskNotAtWork, noLandingIntoAnotherRun] as const;

export async function submit({ given: { task: named }, ...called }: Called & { readonly given: { readonly task: TaskId | null } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { at, landed } = own;
  const { under: { run, store }, read: { plan } } = at;
  const here = await worktreeAt(called.folder, at);
  const from = here.found === "worktree" ? here.own : null;
  const id = named ?? from?.task ?? null;
  const unnamed = consult(NAMED, { ...(named === null && from !== null ? madeFor(from) : madeForThis(run)), run: run.run, named: id, plan }, openedIn(NAMED, called), "at-first-refusal");
  const task = taskOf(plan, id);
  if (unnamed.length > 0 || task === null) return not(...unnamed);
  const now = landed.find((one) => one.task === task.id);
  if (now !== undefined) return foundLanded({ at, task, how: now.how, byHand: null }, now, own, called);

  const state = stateOfTask(run, task.id);
  const worktree = "started" in state ? state.started.worktree : null;
  const work = worktree === null ? (from?.task === task.id ? from : null) : await worktreeStarted(worktree, store);
  const refused = atWorkIn(work, run, task.id, { is: state.is, leaves: work !== null || writesCode(task) ? "commits" : "record" }, called);
  if (refused.length > 0) return not(...refused);
  return work === null ? landAsRecord({ at, task, how: "queue" }, called) : landFrom({ at, task, how: "queue", work, byHand: null }, called);
}
const madeFor = ({ path, run }: OwnWorktree) => ({ worktree: path, madeFor: run });
const madeForThis = ({ run }: RunState) => ({ worktree: "", madeFor: run });
/** Whether the task is at work, in a worktree of this run where it has one. */
const atWorkIn = (work: OwnWorktree | null, run: RunState, task: TaskId, now: Pick<Parameters<typeof noLandingOfTaskNotAtWork.decide>[0], "is" | "leaves">, called: Called): Says =>
  consult(AT_WORK, { ...(work === null ? madeForThis(run) : madeFor(work)), run: run.run, task, ...now }, openedIn(AT_WORK, called), "at-first-refusal");

const STEP = [noLandingOfIntegrationTask, noLandingPastTheReviewedHead] as const;
const READ = [noLandingUnderUnreadInstructions] as const;
const OPEN = [noLandingWithOpenPlaces] as const;
const CLASS = [fixNamesItsClass] as const;
const GOAL = [goalHasItsResult] as const;
const PLAN = [noLandingOnInvalidPlan] as const;

/** What the instructions of the run owe a task before it lands. Those its agent is told of in the answer are shown to it by that. */
async function unreadBy({ at: { under: { run } }, task: { id: task } }: Landing, { agents }: BranchNow, called: Called): Promise<Says> {
  const joined = agents.findLast((one) => one.task === task && one.joined !== null)?.joined;
  const agent: AgentId | null = called.caller.agent?.id ?? joined?.agent ?? null;
  const { instructions } = run;
  const refused = consult(READ, { task, agent, instructions }, openedIn(READ, called), "at-first-refusal");
  if (refused.length > 0 && agent !== null) await markShown({ instructions, task, agent }, { run: run.run, session: called.caller.session, call: called.call }, called);
  return refused;
}
/** What the task's own record and the plan owe before it lands. */
const owedByItsRecord = ({ at, task, how }: Landing, called: Called): readonly (() => Promise<Says>)[] => [
  async (): Promise<Says> => {
    const { under: { run } } = at;
    const own = { task: task.id, ...await recordOf(task.id, at) };
    const given = [...run.instructions, ...run.instructionsTakenBack].map(({ instruction }) => instruction);
    return firstRefusal(
      async (): Promise<Says> => (how === "by-hand" ? [] : consult(OPEN, { ...own, instructions: given }, openedIn(OPEN, called), "at-first-refusal")),
      async (): Promise<Says> => consult(CLASS, { ...own, answersAFinding: tasksOfCauses(run).has(task.id) }, openedIn(CLASS, called), "at-first-refusal"),
    );
  },
  async (): Promise<Says> => firstRefusal(...(await goalsReadFrom(task, at)).map((one) => async (): Promise<Says> => consult(GOAL, { ...one, task: task.id }, openedIn(GOAL, called), "at-first-refusal"))),
  async (): Promise<Says> => consult(PLAN, { task: task.id, plan: at.under.begun.plan, broken: await rulesOnPlanBroken(at) }, openedIn(PLAN, called), "at-first-refusal"),
];

// ---- from a worktree

const ONTO = [branchToLandOntoIsThere] as const;
const WHERE = [workingBranchHasOneCheckout, noLandingOntoProtectedBranch] as const;
const WORK = [noLandingFromNoBranch, noLandingOfUncommittedWork] as const;
const CHANGE = [noLandingOfNothing, noLandingWithStateFolder] as const;
const ADMITTED = [noLandingOfUnadmittedCommit] as const;

/** Says the work of a worktree ready, once every rule on it lets it land, and goes on with its landing. */
async function landFrom(landing: FromWorktree, called: Called): Promise<ToolAnswer> {
  const { at, task: { id: task, kind }, how, work } = landing;
  const { under: { run, begun: { project } }, read: { plan: { header: { workingBranch } } } } = at;
  const head = await headOfBranch(project, workingBranch);
  if (!head.ok) return byGit(head.error);
  const standing = await branchNow(at.under, at.read.plan);
  const before = await firstRefusal(
    async (): Promise<Says> => consult(STEP, { task, kind, step: run.step, answersAFailedReview: answersAFailedReview(task, run, standing), isMerged: await isMerged(at, head.value) }, openedIn(STEP, called), "at-first-refusal"),
    async (): Promise<Says> => (how === "by-hand" ? [] : unreadBy(landing, standing, called)),
    ...owedByItsRecord(landing, called),
    async (): Promise<Says> => consult(ONTO, { task, branch: workingBranch, commit: head.value }, openedIn(ONTO, called), "at-first-refusal"),
  );
  if (before.length > 0 || workingBranch === null || head.value === null) return not(...before);

  const own = await branchIn(work, head.value);
  if (!own.ok) return byGit(own.error);
  const { branch, commit, changed, commits } = own.value;
  const brought = branch === null || commit === null ? null : await broughtBy(project, { branch, commit, head: head.value });
  if (brought?.ok === false) return byGit(brought.error);
  const refused = await firstRefusal(
    async (): Promise<Says> => consult(WHERE, { branch: workingBranch, checkouts: await checkoutsOf(project, { workingBranch }), isProtected: takesInProtected(workingBranch) }, openedIn(WHERE, called), "at-first-refusal"),
    async (): Promise<Says> => consult(WORK, { worktree: work.path, branch, changed }, openedIn(WORK, called), "at-first-refusal"),
    async (): Promise<Says> => consult(CHANGE, { branch: branch ?? "", onto: workingBranch, commits, brought: brought?.value ?? [] }, openedIn(CHANGE, called), "at-first-refusal"),
    // Who lands by hand gives the reason the commits may stand.
    async (): Promise<Says> => (how === "by-hand" ? [] : consult(ADMITTED, { task, unadmitted: await unadmittedCommitsAt(work.path, run, head.value) }, openedIn(ADMITTED, called), "at-first-refusal")),
  );
  if (refused.length > 0 || commit === null) return not(...refused);

  // A call that is refused here has written nothing, for with an override the same call is made once more.
  const toLand = { ...landing, onto: workingBranch };
  const queue = landingQueueOf(run);
  const waiting = queue.find((one) => one.task === task);
  const isNext = how === "by-hand" || (waiting === undefined ? queue.length === 0 : tasksBefore(queue, task).length === 0);
  const held = isNext ? await heldBack(toLand, { own: waiting, head: head.value, ready: commit }, called) : [];
  if (held.length > 0) return not(...held);

  const ready = await saidReady(landing, commit, called);
  return "answer" in ready ? ready.answer : goOn({ ...toLand, at: { ...at, under: { ...at.under, run: ready.run } } }, called);
}

type Went = { readonly run: RunState } | { readonly answer: ToolAnswer };
/** Writes that a task is ready with a commit, and that it was started where no entry says in which worktree. */
async function saidReady({ at: { under: { run } }, task: { id: task }, work }: FromWorktree, commit: Commit, called: Called): Promise<Went> {
  const state = stateOfTask(run, task);
  const inNone = "started" in state && state.started.worktree === null;
  let now = run;
  for (const entry of landingByHandSaysItsTaskReady.decide({ task, state: inNone ? { is: "pending" } : state, worktree: work.id, commit })) {
    const gone = await addAndRead(now, entry, called);
    if (!gone.ok) return { answer: notRecorded(entry.kind, task, gone.error) };
    // Another session may have landed it or dropped it since it was read.
    if (!gone.value.counts) return { answer: not(...atWorkIn(work, now, task, { is: stateOfTask(gone.value.run, task).is, leaves: "commits" }, called)) };
    now = gone.value.run;
  }
  return { run: now };
}

// ---- its turn, its merge and its check

interface ReadyToLand extends FromWorktree {
  /** The working branch. */
  readonly onto: string;
}
const TURN = [landingWaitsItsTurn] as const;
const LEVEL = [noLandingWhileTheCodeHostIsBehind] as const;
const HALT = [noLandingCheckUnderAHalt] as const;
const LOST = [lostLandingIsDecidedAgain] as const;

interface ToBegin {
  /** The task as it waits. Undefined where it does not. */
  readonly own: QueuedTask | undefined;
  readonly head: Commit;
  readonly ready: Commit;
}
/**
 * Why the next task does not go on to land. How the code host stands is asked until its merge with this head is made: what let that be made,
 * an override too, lets it land.
 */
async function heldBack({ at: { under: { run, begun: { project }, configuration } }, task: { id: task }, onto }: ReadyToLand, { own, head, ready }: ToBegin, called: Called): Promise<Says> {
  const isMade = own !== undefined && own.ready.commit === ready && own.prepared?.base === head;
  return firstRefusal(
    async (): Promise<Says> => (isMade ? [] : consult(LEVEL, { task, branch: onto, copy: await copyAtTheCodeHost(project, { branch: onto, here: head, readAt: called.clock.now() }) }, openedIn(LEVEL, called), "at-first-refusal")),
    async (): Promise<Says> => consult(HALT, { task, halt: run.halt, command: checkIsSet(configuration) }, openedIn(HALT, called), "at-first-refusal"),
  );
}

/** Lands a task that was said ready as far as it gets now. Where the working branch moved meanwhile, all of it is decided again on the head it then has. */
async function goOn(landing: ReadyToLand, called: Called): Promise<ToolAnswer> {
  const { at: { under }, task: { id: task }, how, onto } = landing;
  const { run, begun: { project } } = under;
  const all = landingQueueOf(run);
  const queue = how === "by-hand" ? landingByHandWaitsForNone.decide({ queue: all, task }) : all;
  const waits = consult(TURN, { queue, task }, openedIn(TURN, called), "never");
  if (waits.length > 0) return did(...waits);
  const own = queue.find((one) => one.task === task);
  const head = await headOfBranch(project, onto);
  if (!head.ok) return byGit(head.error);
  if (own === undefined || head.value === null) throw new Error(`${task} was taken out of the landing queue, or ${onto} was removed, while it was landed`);

  const { prepared, ready } = own;
  const refused = await heldBack(landing, { own, head: head.value, ready: ready.commit }, called);
  if (refused.length > 0) return not(...refused);

  const place = placeOfALanding(project, { base: head.value, joins: ready.commit });
  if (!place.ok) return byGit(place.error);
  const joins = prepared === null ? succeeded(null) : await joinedBy(project, prepared);
  if (!joins.ok) return byGit(joins.error);
  const state = stateOfALanding.decide({ queue, task, head: head.value, joins: joins.value });
  if (state.is === "prepared" && place.value.isThere && prepared?.how === how) {
    const checkouts = await checkoutsOf(project, { workingBranch: onto });
    const move = moveOfTheWorkingBranch.decide({ state, branch: onto, checkouts: checkouts ?? [] });
    return move === null ? not(...consult(WHERE, { branch: onto, checkouts, isProtected: takesInProtected(onto) }, openedIn(WHERE, called), "at-first-refusal")) : checkAndMove(landing, { place: place.value, own, move }, called);
  }
  const lost = prepared === null || state.is !== "to-prepare" || state.because !== "branch-moved" ? []
    : consult(LOST, { task, move: { branch: onto, from: prepared.base, to: prepared.commit }, end: "lost" }, openedIn(LOST, called), "never");
  const made = await prepare(landing, { place: place.value, head: head.value, ready: ready.commit }, called);
  return after(lost, "answer" in made ? made.answer : await goOn({ ...landing, at: { ...landing.at, under: { ...under, run: made.run } } }, called));
}

/** Where a landing is made, and of what. */
interface ToMerge {
  readonly place: LandingPlace;
  /** The head of the working branch. */
  readonly head: Commit;
  /** The commit the task was said ready with. */
  readonly ready: Commit;
}
/** Merges the task's commit with the head of the working branch in a worktree of its own, and writes which commit that gave. What an earlier landing of the task was made in goes. */
async function prepare(landing: ReadyToLand, { place, head, ready }: ToMerge, called: Called): Promise<Went> {
  const { at, task: { id: task }, how } = landing;
  await clearedFor(task, at, place.id);
  const merged = await merge(landing, { place, head, ready }, called);
  if ("answer" in merged) return merged;
  const gone = await addAndRead(at.under.run, { kind: "landing-prepared", task, commit: merged.commit, base: head, how }, called);
  return gone.ok ? { run: gone.value.run } : { answer: notRecorded("landing-prepared", task, gone.error) };
}

const MERGED = [landingMergeIsMade] as const;
const TO_MAKE = [generatedFilesAreToBeMadeAgain] as const;
/** Why the record says a task left the queue, for a reader to put into words: the files in conflict, or that git refused. */
const notMerged = (files: readonly string[]): string => (files.length === 0 ? "merge refused" : `merge conflict: ${files.join(", ")}`);

async function merge(landing: ReadyToLand, { place, head, ready }: ToMerge, called: Called): Promise<{ readonly commit: Commit } | { readonly answer: ToolAnswer }> {
  const { at: { under: { run, begun: { project }, configuration } }, task: { id: task }, work, onto } = landing;
  const read = readConfiguration({ ok: true, value: configuration.bytes });
  const toJoin = { project, head, ready, generated: read.ok && read.value.found ? read.value.value.generated : [] };
  const { at, folder } = place;
  const found = await standsAt(place, toJoin);
  if (!found.ok) return { answer: byGit(found.error) };
  const stands = found.value;
  if (stands.is === "merged") return stands;
  if (stands.is === "unfinished") {
    if (unfinishedMergeOfALanding.decide({ left: stands.left, of: stands.of, head, ready }) === "to-finish") return finish(landing, stands.left, { place, head, ready }, called);
    const given = await askInTime(COMMANDS.abandonMerge(project, { at }));
    if (!given.ok) return { answer: byGit(given.error) };
  }
  if (stands.is === "something-else") {
    const removed = await askInTime(COMMANDS.removeWorktree(project, { at }));
    if (!removed.ok) return { answer: byGit(removed.error) };
  }
  if (stands.is === "nothing" || stands.is === "something-else") {
    const made = await askInTime(COMMANDS.addWorktree(project, { at, branch: null, commit: head }));
    if (!made.ok) return { answer: byGit(made.error) };
  }

  const ending = await askInTime(COMMANDS.merge(folder, { commit: ready, message: maskCommand({ raw: `merge ${work.branch} (land)` }) }));
  const printed = ending.ok ? { raw: "" } : "said" in ending.error ? ending.error.said : null;
  if (!ending.ok && printed === null) return { answer: byGit(ending.error) };
  // What git left there says how the merge ended, and not how its command did.
  const now = await standsAt({ ...place, isThere: true }, toJoin);
  if (!now.ok) return { answer: byGit(now.error) };
  if (now.value.is === "merged") return now.value;
  const left: MergeStatus = now.value.is === "unfinished" ? now.value.left : { underWay: false };
  const refused = consult(MERGED, { task, branch: onto, head, ending: { ending: "refused", printed: printed ?? { raw: "" } }, left }, openedIn(MERGED, called), "never");
  if (refused.length === 0) return { answer: did(...consult(TO_MAKE, { task, branch: onto, folder, left }, openedIn(TO_MAKE, called), "never")) };

  if (left.underWay) await ask(COMMANDS.abandonMerge(project, { at }));
  await ask(COMMANDS.removeWorktree(project, { at }));
  const files = left.underWay ? left.conflicts.map(({ path }) => path) : [];
  const fault = await added(run, { kind: "landing-returned", task, reason: notMerged(files), direction: null }, called);
  return { answer: after(refused, fault ?? NOTHING_MORE) };
}
const NOTHING_MORE: ToolAnswer = { did: false, says: [] };

const THOSE_ALONE = [mergeChangesOnlyGeneratedFiles] as const;
const MADE_AGAIN = [generatedFileIsMadeAgain] as const;
/** Finishes a merge that waited for its generated files. What is looked at is what changed in its folder, and not how. */
async function finish({ at: { under: { begun: { project } } }, task: { id: task } }: ReadyToLand, left: MergeStatus, { place: { folder }, head, ready }: ToMerge, called: Called): Promise<{ readonly commit: Commit } | { readonly answer: ToolAnswer }> {
  const conflicts = left.underWay ? left.conflicts : [];
  const refused = await firstRefusal(
    async (): Promise<Says> => consult(THOSE_ALONE, { task, folder, conflicts, changed: await changedSince({ folder }) }, openedIn(THOSE_ALONE, called), "at-first-refusal"),
    async (): Promise<Says> => consult(MADE_AGAIN, { task, folder, files: await Promise.all(conflicts.map(async ({ path, madeBy }) => ({ path, madeBy: madeBy ?? "", text: await textAt(pathIn(folder, path)) }))) }, openedIn(MADE_AGAIN, called), "at-first-refusal"),
  );
  const [first, ...others] = conflicts.map(({ path }) => path);
  if (refused.length > 0 || first === undefined) return { answer: not(...refused) };
  const finished = await askInTime(COMMANDS.commitMerge(folder, { files: [first, ...others] }));
  if (!finished.ok) return { answer: byGit(finished.error) };
  const commit = await askInTime(COMMANDS.commitAt(folder, { name: "HEAD" }));
  if (!commit.ok) return { answer: byGit(commit.error) };
  const joins = commit.value === null ? succeeded(null) : await joinedBy(project, { commit: commit.value, base: head });
  if (!joins.ok) return { answer: byGit(joins.error) };
  if (commit.value === null || joins.value !== ready) throw new Error(`the merge of ${task} that was finished in ${folder} does not join what it was begun with`);
  return { commit: commit.value };
}
/** Null where no file is there. */
async function textAt(path: string): Promise<RawText | null> {
  const text = known(await readAnyText(path));
  return text === null ? null : { raw: text };
}

interface Prepared {
  readonly place: LandingPlace;
  readonly own: QueuedTask;
  readonly move: BranchMove & { readonly folder: string | null };
}
const BUILT_ALREADY = [changeIsNotOfWhatStandsAlready] as const;
const WRITTEN_ALREADY = "code stands already";
/** The second opinion on a change that is to land. Null where the change writes no code. */
async function opinionOnTheChange({ at: { under }, task: { id: task } }: ReadyToLand, { place: { folder }, own: { ready }, move: { from, to } }: Prepared, called: Called): Promise<{ readonly opinion: GivenOpinionOnAText | null } | { readonly answer: ToolAnswer }> {
  const { run, begun: { project }, configuration: { values } } = under;
  const [files, said, lines] = await Promise.all([
    askInTime(COMMANDS.filesAhead(folder, { of: from })), askInTime(COMMANDS.messagesSince(project, { head: to, since: from })), askInTime(COMMANDS.linesBetween(project, { from, to })),
  ]);
  if (!files.ok) return { answer: byGit(files.error) };
  if (!said.ok) return { answer: byGit(said.error) };
  if (!lines.ok) return { answer: byGit(lines.error) };
  const prose = proseOf(project, values);
  if (files.value.every((path) => isProse(path, prose))) return { opinion: null };
  const given = await opinionStandingOn({
    of: "change", documents: documentsOfAChange(ready.commit), whole: false, isKept: () => false,
    question: () => Promise.resolve({ of: "change", change: { raw: `${said.value.raw}${lines.value.raw}` }, code: { project, commit: to } }),
  }, run, called, called.ask);
  if (!given.ok) return { answer: notRecorded("opinion-given", task, given.error) };
  const refused = consult(BUILT_ALREADY, { task, opinion: given.value }, openedIn(BUILT_ALREADY, called), "never");
  if (refused.length === 0) return { opinion: given.value };
  const fault = await added(run, { kind: "landing-returned", task, reason: WRITTEN_ALREADY, direction: null }, called);
  return { answer: after(refused, fault ?? NOTHING_MORE) };
}
const GONE_ON_WITH = [objectionIsToldOnceItLanded, noOpinionWasGiven] as const;
/** What is left of the second opinion on a change that landed. */
const leftByTheOpinion = (task: TaskId, opinion: GivenOpinionOnAText | null): Says => consult(GONE_ON_WITH, { task, opinion, of: "change" as const, stands: opinion }, [], "never");

const COPY = [releaseCheckLeavesItsCopy] as const;
const CHECK = [landingCheckPassed] as const;
const UNDER_TESTS = [noMoveUnderATestRun] as const;
const MOVED = [landingIsRecordedOnceTheBranchMoved] as const;

/** Moves the working branch to the merged commit where its check was seen to pass, and names the check to be typed where it was not. */
async function checkAndMove(landing: ReadyToLand, { place, own, move }: Prepared, called: Called): Promise<ToolAnswer> {
  const { at: { under, read: { plan: { header } } }, task: { id: task }, onto } = landing;
  const { run, begun: { project } } = under;
  const check = await checkOfALanding({ ...under, header, joined: { base: move.from, commit: move.to }, folder: place.folder });
  if (!check.ok) return byGit(check.error);
  const { command, from } = check.value;
  const copy = from === null ? null : await copyOfChecks(project, from);
  if (copy?.ok === false) return byGit(copy.error);
  const changed = copy === null ? [] : consult(COPY, copy.value, openedIn(COPY, called), "never");
  if (changed.length > 0) return not(...changed);
  const asked = await opinionOnTheChange(landing, { place, own, move }, called);
  if ("answer" in asked) return asked.answer;
  if (command !== null) {
    const needed = await neededCheck({ task, commit: move.to }, place, command, under);
    const [refused] = consult(CHECK, needed, openedIn(CHECK, called), "never");
    if (refused !== undefined) return notPassed(landing, refused, needed, called);
  }

  const held = consult(UNDER_TESTS, { task, branch: onto, folder: move.folder, running: await testsUnderWayIn(move.folder, landing.at) }, openedIn(UNDER_TESTS, called), "never");
  if (held.length > 0) return not(...held);
  const moved = await askInTime(move.folder === null ? COMMANDS.moveBranch(project, move) : COMMANDS.fastForward(move.folder, { to: move.to }));
  const since = await ask(COMMANDS.commitsSince(project, { branch: onto, since: move.from }));
  const end = { task, move, end: endOfAMove.decide({ move, since }) };
  if (end.end === "lost") return after(consult(LOST, end, openedIn(LOST, called), "never"), await goOn(landing, called));
  const printed = moved.ok || !("said" in moved.error) ? { raw: moved.ok ? "" : moved.error.why } : moved.error.said;
  const notMoved = consult(MOVED, { ...end, printed }, openedIn(MOVED, called), "never");
  if (notMoved.length > 0) return not(...notMoved);

  const entry = landingGetsItsEntry.decide({ waiting: own, since, passed: true });
  if (entry === null) throw new Error(`the working branch holds the landing of ${task} and no entry is made of it`);
  const gone = await addAndRead(run, entry, called);
  if (!gone.ok) return notRecorded("landed", task, gone.error);
  const at = { ...landing.at, under: { ...under, run: gone.value.run } };
  // The branch has moved, so what could not be recorded of the objection is told with the landing. The next call on one adds it.
  const { fault } = await objectionsRecorded(at.under, called);
  return after([...fault?.says ?? [], ...leftByTheOpinion(task, asked.opinion)], await landedNow({ ...landing, at }, entry, called));
}

const RUN = [...TEST_RUN, passingTestRunNeedsAShownFailure] as const;
const FAILED = "landing check failed";
/** What a landing answers whose check did not pass. One that was not made yet is what the landing waits for now, and was asked for by this very call. */
async function notPassed({ at: { under: { run, store } } }: ReadyToLand, refused: Extract<Refusal, { readonly rule: "landing-check-passed" }>, { check: { task, commit, command }, configuration, made }: NeededCheck, called: Called): Promise<ToolAnswer> {
  const { found } = refused.facts;
  if (found === "no-run") return did(refused);
  const typed = typedAs(command, made);
  const last = typed.at(-1);
  if (found === "no-evidence" && last !== undefined) return not(refused, ...consult(RUN, last, openedIn(RUN, called), "never"));
  const showed = testRunAt({ command: maskCommand({ raw: command }), configuration }, commit, typed);
  if (found !== "failed" || showed?.shows !== "failed") return not(refused);
  // A task that was given back for this failure and is said ready again waits for the check to be run once more.
  const returned = entriesOfKind(await recordAt(runRecord, { run: run.run }, store, failsOnUnread), "landing-returned").some((one) => one.task === task && secondsBetween(showed.at, one.at) >= 0);
  const fault = returned ? null : await added(run, { kind: "landing-returned", task, reason: `${FAILED}: ${short(commit)}`, direction: null }, called);
  return after([refused], fault ?? NOTHING_MORE);
}

/** The test runs of this session's turn that were begun in a checkout and have no result. Of another session's nobody knows whether they still run. */
async function testsUnderWayIn(folder: string | null, { under }: AtWork): Promise<readonly MaskedText[]> {
  const { begun: { project } } = under;
  if (folder === null) return [];
  const made = await testRunsMadeIn(testRunsKeptUnder(holds(project, folder) && holds(folder, project) ? null : folder), under);
  return made.flatMap(({ run }) => (isUnderWay(under, run) ? [run.intended.command] : []));
}

// ---- once it landed

const PUSH = [copyAtTheCodeHostIsTold] as const;
/** Closes a landing that has its entry. Of one by hand what was done and why is written beside it. */
async function landedNow(landing: Landing & Pick<FromWorktree, "byHand">, landed: Landed, called: Called): Promise<ToolAnswer> {
  const reason = landing.byHand === null ? null : landingByHandLeavesItsReason.decide({ landed, why: landing.byHand.why, direction: called.direction });
  const fault = reason === null ? null : await added(landing.at.under.run, reason, called);
  return after(fault?.says ?? [], await ended(landing, landed.commit, called));
}
/** Closes one the call found landed and gave its entry, with the objection it landed over. */
async function foundLanded(landing: Parameters<typeof landedNow>[0], landed: Landed, { objections }: Settled, called: Called): Promise<ToolAnswer> {
  const { at: { under: { run } }, task: { id: task } } = landing;
  const over = objections.find((one) => one.task === task)?.opinion;
  return after(leftByTheOpinion(task, opinionsOn("change", run).find(({ opinion }) => opinion === over) ?? null), await landedNow(landing, landed, called));
}
/** What is told of a task that landed: where the working branch stands now, who is next, the push that is owed, and the full test run that is due or what it waits for. */
async function ended({ at, task: { id: task }, how }: Landing, commit: Commit, called: Called): Promise<ToolAnswer> {
  const { under: { run, begun: { project } }, read: { plan: { header: { workingBranch } } } } = at;
  const branch = workingBranch ?? "";
  const left = await clearedFor(task, at, null);
  const standing = await branchNow(at.under, at.read.plan);
  const { head } = standing.followed;
  const copy = head === null ? null : await copyAtTheCodeHost(project, { branch, here: head, readAt: called.clock.now() });
  return did(
    { message: "landing-landed", facts: { task, branch, commit, how, queue: landingQueueOf(run).map((one) => one.task), ...left } },
    ...consult(PUSH, { copy: copy === "not-read" ? null : copy, remote: REMOTE }, openedIn(PUSH, called), "never"),
    ...nextCommand(standing, called).says,
  );
}

// ---- a task that leaves a record

const ONE_RECORD = [recordTaskHasNoWorktree, taskNamesItsOneRecord] as const;
const REVIEW = [reviewTaskCoversTheHead, reviewTaskHasItsReview] as const;
const WALK = [walkTaskHasItsWalk] as const;
const WHOLE = [testTaskWaitsForAFullTestRun] as const;
const REVIEWS = [integrationTaskWaitsForTheReviews] as const;

/** Lands a task at the head of the working branch, by the one record it leaves. Nothing is merged, and it waits for no other task. */
async function landAsRecord(landing: Landing, called: Called): Promise<ToolAnswer> {
  const { at, task, how } = landing;
  const { under: { run, begun: { project } }, read: { plan: { header: { workingBranch } } } } = at;
  const { id, kind, step, artifact } = task;
  const records = task.files.flatMap(({ path }) => (isARecord(path) ? [path] : []));
  const unnamed = consult(ONE_RECORD, { task: id, worktree: null, writesCode: writesCode(task), artifact, records }, openedIn(ONE_RECORD, called), "at-first-refusal");
  const named = artifact ?? records[0];
  if (unnamed.length > 0 || named === undefined) return not(...unnamed);
  const evidence = await evidenceAt(named, at, called);
  if (!evidence.ok) return not(...evidence.error);
  const { at: file } = evidence.value;
  const head = await headOfBranch(project, workingBranch);
  if (!head.ok) return byGit(head.error);
  const unfit = consult(ONTO, { task: id, branch: workingBranch, commit: head.value }, openedIn(ONTO, called), "at-first-refusal");
  if (unfit.length > 0 || head.value === null || workingBranch === null) return not(...unfit);

  const { value: commit } = head;
  const standing = await branchNow(at.under, at.read.plan);
  const notCovered = task.kind === "review" && step >= STEP_OF_THE_REVIEWS ? notCoveredOf(questionsOf(task), standing) : [];
  const isTheWalk = kind === "walk";
  const entry = kind === "integrate" ? await reviewsLeftOut(at, commit) : { release: "", missing: 0 };
  const refused = await firstRefusal(
    async (): Promise<Says> => consult(REVIEW, { task: id, kind, record: named, head: commit, notCovered, isRecorded: run.reviews.some((one) => one.file === file) }, openedIn(REVIEW, called), "at-first-refusal"),
    async (): Promise<Says> => consult(WALK, { task: id, isTheWalk, record: named, isRecorded: run.walks.some((one) => one.file === file), ...(isTheWalk ? await criteriaShown(at) : { criteria: 0, shown: 0 }) }, openedIn(WALK, called), "at-first-refusal"),
    async (): Promise<Says> => consult(WHOLE, { task: id, kind, head: commit, state: stateOfTheHead(standing) }, openedIn(WHOLE, called), "at-first-refusal"),
    async (): Promise<Says> => consult(REVIEWS, { task: id, kind, branch: workingBranch, ...entry }, openedIn(REVIEWS, called), "at-first-refusal"),
    async (): Promise<Says> => unreadBy(landing, standing, called),
    ...owedByItsRecord(landing, called),
  );
  if (refused.length > 0) return not(...refused);
  const gone = await addAndRead(run, { kind: "landed", task: id, commit, how }, called);
  return gone.ok ? did({ message: "landing-recorded", facts: { task: id, record: named, branch: workingBranch, commit } }) : notRecorded("landed", id, gone.error);
}

// ---- by hand

const WHY = [manualActionSaysWhy] as const;
const WORKTREE = [noChangeToWhatIsNoWorktree] as const;
const TESTED = [testsNamedByHandPassedInTheWork] as const;

interface ByHand {
  readonly path: string;
  readonly why: string;
  /** The tests the caller says passed, where, and the file with what they printed. */
  readonly tests?: readonly string[];
  readonly greenAt?: string;
  readonly log?: string;
}
/** Lands the work of a worktree for an agent that cannot ask for it. It waits for no other task, and every rule on the work itself is asked as ever, its landing check too. */
export async function manual({ given: { path, why, tests = [], greenAt, log }, ...called }: Called & { readonly given: ByHand }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { at, landed } = own;
  const { under: { run, begun: { project } }, read: { plan } } = at;
  const found = await worktreeAt(pathIn(called.folder, path), at);
  const work = found.found === "worktree" ? found.own : null;
  const id = work?.task ?? null;
  const unfit = await firstRefusal(
    async (): Promise<Says> => consult(WORKTREE, { given: path, found: found.found }, openedIn(WORKTREE, called), "at-first-refusal"),
    async (): Promise<Says> => consult(NAMED, { ...(work === null ? madeForThis(run) : madeFor(work)), run: run.run, named: id, plan }, openedIn(NAMED, called), "at-first-refusal"),
    async (): Promise<Says> => consult(WHY, { action: actionByHand(id), reason: why }, openedIn(WHY, called), "at-first-refusal"),
  );
  const task = taskOf(plan, id);
  if (unfit.length > 0 || work === null || task === null) return not(...unfit);

  const byHand = { why: greenAt === undefined ? why : `${why} (${[...tests, greenAt, log ?? ""].join(", ")})` };
  const now = landed.find((one) => one.task === task.id);
  if (now !== undefined) return foundLanded({ at, task, how: now.how, byHand }, now, own, called);
  const state = stateOfTask(run, task.id);
  const isHeld = greenAt === undefined ? succeeded(null) : await isHeldByBranch(project, work.branch, greenAt);
  if (!isHeld.ok) return byGit(isHeld.error);
  // A task nobody was started for is started by this very landing.
  const refused = await firstRefusal(
    async (): Promise<Says> => atWorkIn(work, run, task.id, { is: state.is === "pending" ? "working" : state.is, leaves: "commits" }, called),
    async (): Promise<Says> => (greenAt === undefined ? [] : consult(TESTED, { task: task.id, branch: work.branch, passedAt: greenAt, isHeld: isHeld.value }, openedIn(TESTED, called), "at-first-refusal")),
  );
  return refused.length > 0 ? not(...refused) : landFrom({ at, task, how: "by-hand", work, byHand }, called);
}
/** Null where it names no commit. */
async function isHeldByBranch(project: string, branch: string, name: string): Promise<Result<boolean | null, NotAnswered>> {
  const [commit, head] = await Promise.all([askInTime(COMMANDS.commitAt(project, { name })), headOfBranch(project, branch)]);
  if (!commit.ok) return commit;
  if (!head.ok) return head;
  return commit.value === null ? succeeded(null) : head.value === null ? succeeded(false) : askInTime(COMMANDS.isHeldBy(project, { commit: commit.value, by: head.value }));
}
