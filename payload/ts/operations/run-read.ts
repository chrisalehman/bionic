// What the store, the disk and git say of a run that is under way, read once for whoever judges it: the project's configuration, the
// working branch with what came on it, the full test runs made of it, and the approvals that stand. What nobody can read is handed on as
// not known.
import type { SessionId } from "../core/ids.ts";
import { digestOf } from "../core/text/digest.ts";
import { isRooted, pathIn } from "../core/text/paths.ts";
import { shellWord } from "../core/text/shell-word.ts";
import { secondsBetween, type Timestamp } from "../core/time.ts";
import type { RunAtAStart } from "../domain/admission/start-order.ts";
import { orderOfTaskStarts } from "../domain/admission/start-rules.ts";
import type { TaskStart } from "../domain/admission/types.ts";
import type { AtPath } from "../domain/agents/delivery.ts";
import { isOpen } from "../domain/agents/entries.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import { type QuestionAsRead, questionNow } from "../domain/evidence/reviews.ts";
import { type CommitsSince, failedBefore, fullTestRunsOf, headState, isPassedOrReleasedOver, type MadeTestRun, newestShowsNothing, type SaidOfHead, shownFailure, type ShowsNothing, testRunsOf } from "../domain/evidence/test-runs.ts";
import type { TestRun } from "../domain/evidence/types.ts";
import { commitsSinceOf, type ProseOfProject, writesProseAlone } from "../domain/landing/changed-paths.ts";
import { commandOfAFullTestRun, type FollowedBranch, fullTestRunIsDue, workUnderWay } from "../domain/landing/full-test-runs.ts";
import { RUNNER } from "../domain/shell-command/kinds.ts";
import { type StatedInterval, timeBetweenPasses } from "../domain/monitor/what-stands.ts";
import { isOfTheTimedTests, type TimedTests } from "../domain/landing/timed-tests.ts";
import { fittingOneOf, writesCode } from "../domain/plan/files.ts";
import { USUAL_FULL_TEST_RUNS } from "../domain/plan/scales.ts";
import { isBuilding } from "../domain/plan/steps.ts";
import type { Plan, PlanHeader, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import type { RunState } from "../domain/run/types.ts";
import { approvalThatCounts, APPROVED_AT, PLAN, tasksWaitingFor, textOfTask } from "../domain/steps/approvals.ts";
import { isAtWork } from "../domain/steps/asked.ts";
import { isOver } from "../domain/steps/questions.ts";
import { decisionsThatHold } from "../domain/steps/recorded-decisions.ts";
import type { Approval } from "../domain/steps/types.ts";
import { type RunBegun, runBegun } from "../formats/claims/run-begun.ts";
import { type Configuration, type ConfigurationValues, readConfiguration } from "../formats/documents/configuration.ts";
import { headSettings } from "../formats/documents/head.ts";
import { settled } from "../formats/documents/settings.ts";
import type { WrittenDocument } from "../formats/documents/written-document.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { bytesOf, readBytes, textIn } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { changedAt, filesUnder, gitFolderOver, holds, resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { known } from "./checkout.ts";
import { ask, toldByGit } from "./git-answers.ts";
import { failsOnUnread, idsKept, recordAt, tried, valueAt, valuesOf } from "./kept.ts";
import { pointedFrom } from "./plan-written.ts";
import { questionsReviewed } from "./reviews.ts";
import { sessionOf } from "./sessions.ts";
import { type ReportedTimedRun, timedTestsOf } from "./timed-tests.ts";

type Settings = Partial<ConfigurationValues>;
/** A run with what it was begun with, and the session that asks about it. */
export interface RunUnderWay {
  readonly run: RunState;
  readonly begun: RunBegun;
  readonly session: SessionState;
  /** When the session's latest turn began. Null where none has. */
  readonly turnBeganAt: Timestamp | null;
  readonly configuration: ReadConfiguration;
  readonly store: Store;
}
export async function runUnderWay(run: RunState, id: SessionId, store: Store): Promise<RunUnderWay> {
  const begun = await valueAt(runBegun, { run: run.run }, store, failsOnUnread);
  if (begun === null) throw new Error(`the run ${run.run} was taken away while it was read`);
  const [session, entries, configuration] = await Promise.all([sessionOf(id, store), recordAt(sessionRecord, { session: id }, store, failsOnUnread), configurationOf(begun.project)]);
  return { run, begun, session, turnBeganAt: entriesOfKind(entries, "turn-started").at(-1)?.at ?? null, configuration, store };
}

// ---- a path

/** What cannot be looked at is as what is not there: nobody can read it. */
export function whatStandsAt(path: string): AtPath {
  const there = standing(path);
  if (!there.ok || there.value === null) return { is: "missing" };
  if (there.value.isSymbolicLink()) return { is: "a-link" };
  if (!there.value.isDirectory()) return there.value.size === 0 ? { is: "empty" } : { is: "written", at: changedAt(there.value) };
  const inside = filesUnder(path);
  return !inside.ok || inside.value.files === 0 ? { is: "empty" } : { is: "written", at: inside.value.newest };
}
/** When a file was changed last. Null where there is none or it cannot be told. */
export function changeOf(path: string): Timestamp | null {
  const there = standing(path);
  return there.ok && there.value !== null ? changedAt(there.value) : null;
}

// ---- the project's configuration

export interface ReadConfiguration {
  /** False where a file is there that nobody can read. What stands for its settings is then no word of the project's. */
  readonly isRead: boolean;
  readonly values: Settings;
  /** What an approval or a test run is bound to. */
  readonly bytes: Uint8Array;
  readonly interval: number;
  readonly stated: readonly StatedInterval[];
}
/** Where a project keeps its settings, from its main checkout. */
export const CONFIGURATION = ".bionic/config.yaml";
/** One that is not there states nothing, and each setting then has its usual value. A letter that cannot be read hides nothing of the rest. */
export async function configurationOf(project: string): Promise<ReadConfiguration> {
  const path = pathIn(project, CONFIGURATION);
  const file = await readBytes(path);
  const found = readConfiguration<never>({ ok: true, value: file.ok && file.value !== null ? bytesOf(textIn(file.value)) : null });
  const configuration: Partial<Configuration> = found.ok && found.value.found ? found.value.value : {};
  const values: Settings = configuration.values ?? {};
  const at = changeOf(path);
  const isStated = (setting: StatedInterval["setting"]): boolean => values[setting] != null || configuration.faults?.some((one) => one.how === "not-a-value" && one.key === setting) === true;
  return {
    isRead: file.ok, values, bytes: file.ok && file.value !== null ? file.value : bytesOf(""),
    interval: timeBetweenPasses.decide({ setting: "watch-interval", seconds: values["watch-interval"] ?? null }),
    stated: at === null ? [] : (["watch-interval", "poker-interval"] as const).filter(isStated).map((setting) => ({ setting, seconds: values[setting] ?? null, at })),
  };
}
/** The same for whoever judges a command or a step by it, where a setting nobody can read would count as one nobody made. So it throws. */
export function mustBeRead(configuration: ReadConfiguration): ReadConfiguration {
  if (!configuration.isRead) throw new Error("the configuration of the project cannot be read, so what it asks is not known");
  return configuration;
}
/** A folder of documents is named from the project, or by its whole path. */
export function proseOf(project: string, settings: Settings): ProseOfProject {
  const folder = settings["docs-tracked"] ?? null;
  return { documents: folder !== null && isRooted(folder) ? fromProject(project, folder) : folder, stated: settings.prose ?? [] };
}
/** git names a path from the top of the project, so a folder that lies there on the disk is named so, by whatever names it was reached. Any other stays as it is. */
function fromProject(project: string, folder: string): string {
  const [top, place] = [resolved(project), resolved(folder)];
  return top.ok && place.ok && holds(top.value, place.value) ? place.value.split("/").slice(top.value.split("/").length).join("/") : folder;
}

// ---- the plan

/** The plan with each setting the principal chose since in the place of the one its head states. */
export function withChoices(document: WrittenDocument, choices: RunState["settings"]): WrittenDocument {
  const stated = [...document.head.stated.filter(({ key }) => !choices.some(({ setting }) => setting === key)), ...choices.map(({ setting, value }) => ({ line: 0, key: setting, words: value }))];
  return { ...document, head: { stated, values: settled(headSettings, stated).values } };
}

/** A document that is approved, as it stands. */
export interface StandingDocument {
  readonly file: string;
  readonly bytes: Uint8Array;
}
/** What each approval of the first steps is given for. Null where the plan names no page for it, or no file is there. */
export async function documentsToApprove({ begun, configuration }: Pick<RunUnderWay, "begun" | "configuration">, { requirements, design }: Pick<PlanHeader, "requirements" | "design">): Promise<ReadonlyMap<string, StandingDocument | null>> {
  const at = async (file: string | null): Promise<StandingDocument | null> => {
    const read = file === null ? null : await readBytes(file);
    return file !== null && read?.ok === true && read.value !== null ? { file, bytes: read.value } : null;
  };
  const pointed = (pointer: string | null): string | null => (pointer === null ? null : pointedFrom(pointer, { main: begun.project }));
  return new Map([
    [APPROVED_AT[0], { file: pathIn(begun.project, CONFIGURATION), bytes: configuration.bytes }], [APPROVED_AT[1], await at(pointed(requirements))], [APPROVED_AT[2], await at(pointed(design))], [APPROVED_AT[3], await at(begun.plan)],
  ]);
}
/** What is known of each approval that was given, and of the one each of the first steps ends with. One of no document of its own stands once it was given. */
export async function approvalsOf(under: Pick<RunUnderWay, "run" | "begun" | "configuration">, plan: Pick<Plan, "header" | "tasks">): Promise<readonly Approval[]> {
  const { run } = under;
  const now = new Map([...await documentsToApprove(under, plan.header)].map(([of, one]) => [of, one === null ? [] : [digestOf(one.bytes)]]));
  return [...new Set([...now.keys(), ...run.approvals.map((one) => one.of)])].map((of) => approvalThatCounts({ of, given: run.approvals, now: now.get(of) ?? [], waiting: tasksWaitingFor(of, plan).map(textOfTask) }));
}

// ---- what git says

/** A branch, from the commit its run began at. */
export interface SeenBranch {
  readonly base: Commit | null;
  readonly head: Commit | null;
  readonly sinceTheBase: CommitsSince;
}
/** The commits since the one the run began at, as a review is read by them. Null where git did not list them. */
export const listedSinceTheBase = ({ base, sinceTheBase }: Pick<SeenBranch, "base" | "sinceTheBase">): { readonly base: Commit; readonly since: Exclude<CommitsSince, string> } | null =>
  (base === null || typeof sinceTheBase === "string" ? null : { base, since: sinceTheBase });
/** A commit is null where it is not there, as in a project that is no repository. It throws where git does not say that, for then nothing of the branch is known. */
export async function branchOf(project: string, name: string | null, base: string | null, prose: ProseOfProject): Promise<SeenBranch> {
  const isRepository = known(gitFolderOver(project)) !== null;
  const commitAt = (named: string | null): Promise<Commit | null> | null => (named === null || !isRepository ? null : toldByGit(COMMANDS.commitAt(project, { name: named })));
  const [head, from] = await Promise.all([commitAt(name === null ? null : `refs/heads/${name}`), commitAt(base)]);
  const changes = name === null || head === null || from === null ? null : await ask(COMMANDS.changesSince(project, { branch: name, since: from }));
  return { base: from, head, sinceTheBase: changes === null ? "not-read" : commitsSinceOf(changes, prose) };
}
/** What was committed after one commit of a branch. The branch is listed once, from the commit its run began at, and this is a part of that list. */
export function committedAfter(commit: Commit, { base, sinceTheBase }: Pick<SeenBranch, "base" | "sinceTheBase">): CommitsSince {
  if (typeof sinceTheBase === "string" || commit === base) return sinceTheBase;
  const at = sinceTheBase.findIndex((one) => one.commit === commit);
  return at < 0 ? "elsewhere" : sinceTheBase.slice(at + 1);
}

// ---- the full test runs

/** The command of a full test run, as the tool that names it gives it. Null where the project has none. It throws where git does not say which files there are, for the command may name them. */
export async function commandOf(project: string, head: Commit, settings: Settings): Promise<string | null> {
  const files = await toldByGit(COMMANDS.filesAt(project, { commit: head }));
  const named = settings["test-files"] ?? null;
  return commandOfAFullTestRun.decide({
    testCommand: settings["test-command"] ?? null, files: named === null ? null : files.filter(fittingOneOf(named)).map(shellWord),
    regressionCommand: settings["regression-command"] ?? null, hasRunner: files.includes(RUNNER),
  })?.command ?? null;
}

export interface FullTestRuns {
  readonly said: readonly SaidOfHead[];
  readonly underWay: boolean;
  /** Why the newest run says nothing of any commit. */
  readonly nothing: ShowsNothing | null;
  /** The run of this session by which the head would pass its tests if the session had shown a failure. Null where none is, or where the head passes them. */
  readonly awaitsAFailure: MadeTestRun | null;
}
/** Whether a run was begun in the turn the session is in and was not reported. One goes on only as long as its turn does. */
export const isUnderWay = ({ session, turnBeganAt }: Pick<RunUnderWay, "session" | "turnBeganAt">, one: TestRun): boolean =>
  session.turn !== null && one.session === session.session && one.reported === null && turnBeganAt !== null && one.intended.at >= turnBeganAt;
export async function fullTestRunsIn(under: RunUnderWay, command: string | null, since: (commit: Commit) => CommitsSince): Promise<FullTestRuns> {
  const { run, session: { session } } = under;
  if (command === null) return { said: [], underWay: false, nothing: null, awaitsAFailure: null };
  const configuration = digestOf(under.configuration.bytes);
  const made = await madeRunsOf(under, (typed) => typed === command);
  const [first] = made;
  const named = first === undefined ? null : { command: first.run.intended.command, configuration };
  const saidBy = (runs: readonly MadeTestRun[]): readonly SaidOfHead[] => [
    ...(named === null ? [] : fullTestRunsOf(named, runs)).map((one) => ({ at: one.at, kind: "full-test-run", run: one, failedBefore: failedBefore(one.commit, run), since: since(one.commit) } as const)),
    ...run.waivers.filter(({ of }) => of === "full-test-run").map(({ at, commit }) => ({ at, kind: "released-over", commit, since: since(commit) } as const)),
  ].toSorted((one, other) => secondsBetween(other.at, one.at));
  const said = saidBy(made);
  const awaits = ({ run: one, shown: by }: MadeTestRun): boolean => one.session === session && !by.shown;
  const ifShown = headState(saidBy(made.map((one) => (awaits(one) ? { ...one, shown: { session, shown: true, by: "failed-call", call: one.run.call } } : one))));
  return {
    said, underWay: made.some((one) => isUnderWay(under, one.run)), nothing: newestShowsNothing({ configuration }, made),
    awaitsAFailure: ifShown.is !== "passed" || isPassedOrReleasedOver(headState(said).is) ? null
      : made.findLast((one) => awaits(one) && one.run.intended.state?.commit === ifShown.run.commit) ?? null,
  };
}

/** Every test run that was recorded in the project. They are read from every worktree, for a run is typed wherever its commit is checked out. */
export const testRunsKept = async (store: Store): Promise<readonly TestRun[]> =>
  (await Promise.all((await idsKept(testRuns.place, store)).map(async (worktree) => testRunsOf(worktree, await recordAt(testRuns, { worktree }, store, failsOnUnread))))).flat();

/** The runs of the commands that are asked for, in the order of their results, each with what its session has shown. */
export async function madeRunsOf({ session, store }: Pick<RunUnderWay, "session" | "store">, isAskedFor: (typed: string) => boolean): Promise<readonly MadeTestRun[]> {
  const own = (await testRunsKept(store)).filter(({ intended }) => isAskedFor(intended.command)).toSorted((one, other) => secondsBetween(other.reported?.at ?? other.intended.at, one.reported?.at ?? one.intended.at));
  return withWhatWasShown(own, { session, store });
}
/** These runs, each with whether its session's shell has shown a failure. */
export async function withWhatWasShown(runs: readonly TestRun[], { session, store }: Pick<RunUnderWay, "session" | "store">): Promise<readonly MadeTestRun[]> {
  const shown = await valuesOf(runs.map((one) => one.session), async (id) => shownFailure(id === session.session ? session : await sessionOf(id, store)));
  return runs.flatMap((one): readonly MadeTestRun[] => { const by = shown.get(one.session); return by === undefined ? [] : [{ run: one, shown: by }]; });
}

// ---- the working branch a run follows

export interface BranchFollowed {
  /** What the rules on a full test run rest on. */
  readonly followed: FollowedBranch;
  /** Whether one is under way or due, and what stands of the timed tests. */
  readonly runs: { readonly due: ReturnType<typeof fullTestRunIsDue.decide>; readonly timed: TimedTests };
  /** The run of the timed tests whose output is still to be read. Null where there is none. */
  readonly timedRun: ReportedTimedRun | null;
  /** Why the newest run of each is evidence of nothing. Null where it shows something, or none was made. */
  readonly nothing: { readonly full: ShowsNothing | null; readonly timed: ShowsNothing | null };
  /** The tasks that were begun and are not over. */
  readonly begunTasks: readonly Task[];
  /** The run as its tasks are put in order, and that order, as long as no test run keeps an agent from starting. */
  readonly atStart: RunAtAStart;
  readonly order: readonly TaskStart[];
  /** Each question the plan has reviewed, with all that bears on it. */
  readonly reviewed: readonly QuestionAsRead[];
}
/** `agents` are those of the run, each once, whoever holds them. Where git could not be asked of the branch and its command, what is given is as of a branch that is not there, and `underWay` says that it is not known. */
export async function followedBranchOf(under: RunUnderWay, plan: Plan, agents: readonly AgentEntry[]): Promise<BranchFollowed> {
  const { run, begun, configuration } = under;
  const { header } = plan;
  const all = [...plan.tasks.values()];
  const prose = proseOf(begun.project, configuration.values);
  const approved = new Set((await approvalsOf(under, plan)).flatMap((one) => (one.is === "standing" ? [one.of] : [])));
  const asked = await tried((async () => {
    const seen = await branchOf(begun.project, header.workingBranch, header.base, prose);
    return { branch: seen, command: seen.head === null ? null : await commandOf(begun.project, seen.head, configuration.values) };
  })());
  const { branch, command }: { readonly branch: SeenBranch; readonly command: string | null } = asked.ok ? asked.value : { branch: { base: null, head: null, sinceTheBase: "not-read" }, command: null };
  const { base, head, sinceTheBase } = branch;
  const { said, underWay, nothing } = await fullTestRunsIn(under, command, (commit) => committedAfter(commit, branch));
  // Which test shows a criterion turns no question, so none is named.
  const reviewed = await questionsReviewed({ run, plan, main: begun.project, branch: listedSinceTheBase({ base, sinceTheBase }), tests: [] });
  const atStart: RunAtAStart = {
    plan, run, withAnAgent: new Set(agents.filter(isOpen).flatMap(({ task }) => task ?? [])), ofProse: new Set(all.filter((task) => writesProseAlone(task, prose)).map(({ id }) => id)),
    approved, questions: new Map(reviewed.map((one) => [one.question, questionNow(one)])), head: headState(said).is, isHeldByATestRun: false, decisions: decisionsThatHold(run, plan),
  };
  const order = orderOfTaskStarts.decide(atStart);
  const followed: FollowedBranch = {
    setting: header.fullTestRuns ?? USUAL_FULL_TEST_RUNS, head, command, underWay: asked.ok ? underWay : { unread: asked.error }, said, sinceTheBase, step: run.step, planIsApproved: approved.has(PLAN),
    buildIsOpen: all.some((task) => writesCode(task) && !isOver(stateOfTask(run, task.id).is)), taskCanStart: order.some(({ waits }) => waits.length === 0), work: workUnderWay(run, agents),
  };
  const begunTasks = all.filter(({ id }) => isAtWork(stateOfTask(run, id).is));
  const made = await madeRunsOf(under, isOfTheTimedTests);
  const approvedNow = { configuration: digestOf(configuration.bytes) };
  const { timed, reported } = head === null ? { timed: { is: "none" } as const, reported: null } : await timedTestsOf({
    run, project: begun.project, header, head, state: headState(said), isQuiet: isBuilding(followed) && !followed.buildIsOpen && begunTasks.length === 0,
    ...approvedNow, made, underWay: made.findLast((one) => isUnderWay(under, one.run)) ?? null, commandAt: (commit) => commandOf(begun.project, commit, configuration.values),
  });
  return { atStart, order, reviewed, followed, runs: { due: fullTestRunIsDue.decide(followed), timed }, timedRun: reported, nothing: { full: nothing, timed: newestShowsNothing(approvedNow, made) }, begunTasks };
}
