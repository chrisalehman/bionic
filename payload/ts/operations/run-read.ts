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
import { questionNow } from "../domain/evidence/reviews.ts";
import { type CommitsSince, failedBefore, fullTestRunsOf, headState, type MadeTestRun, type NamedTestRun, type SaidOfHead, shownFailure, testRunEvidence, testRunsOf } from "../domain/evidence/test-runs.ts";
import type { TestRun, TestRunEvidence } from "../domain/evidence/types.ts";
import { commitsSinceOf, type ProseOfProject, writesProseAlone } from "../domain/landing/changed-paths.ts";
import { commandOfAFullTestRun, type FollowedBranch, fullTestRunIsDue, workUnderWay } from "../domain/landing/full-test-runs.ts";
import { RUNNER } from "../domain/shell-command/kinds.ts";
import { type StatedInterval, timeBetweenPasses } from "../domain/monitor/what-stands.ts";
import { isOfTheTimedTests, type TimedTests } from "../domain/landing/timed-tests.ts";
import { matching, writesCode } from "../domain/plan/files.ts";
import { USUAL_FULL_TEST_RUNS } from "../domain/plan/scales.ts";
import { isBuilding } from "../domain/plan/steps.ts";
import type { Plan, PlanHeader, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import type { RunState } from "../domain/run/types.ts";
import { APPROVED_AT, approvalOf, PLAN } from "../domain/steps/approvals.ts";
import { isAtWork } from "../domain/steps/asked.ts";
import { isOver } from "../domain/steps/questions.ts";
import type { Approval } from "../domain/steps/types.ts";
import { type RunBegun, runBegun } from "../formats/claims/run-begun.ts";
import { type Configuration, type ConfigurationValues, readConfiguration } from "../formats/documents/configuration.ts";
import { headSettings } from "../formats/documents/head.ts";
import { settled } from "../formats/documents/settings.ts";
import type { WrittenDocument } from "../formats/documents/written-document.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { bytesOf, readBytes } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { changedAt, filesUnder, holds, resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { ask } from "./git-answers.ts";
import { failsOnUnread, idsKept, recordAt, valueAt, valuesOf } from "./kept.ts";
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
  readonly values: Settings;
  /** What an approval or a test run is bound to. */
  readonly bytes: Uint8Array;
  readonly interval: number;
  readonly stated: readonly StatedInterval[];
}
const CONFIGURATION = ".bionic/config.yaml";
/** One that is not there states nothing, and so does one that cannot be read: each setting then has its usual value. */
export async function configurationOf(project: string): Promise<ReadConfiguration> {
  const path = pathIn(project, CONFIGURATION);
  const file = await readBytes(path);
  const found = readConfiguration(file);
  const configuration: Partial<Configuration> = found.ok && found.value.found ? found.value.value : {};
  const values: Settings = configuration.values ?? {};
  const at = changeOf(path);
  const isStated = (setting: StatedInterval["setting"]): boolean => values[setting] != null || configuration.faults?.some((one) => one.how === "not-a-value" && one.key === setting) === true;
  return {
    values, bytes: file.ok && file.value !== null ? file.value : bytesOf(""),
    interval: timeBetweenPasses.decide({ setting: "watch-interval", seconds: values["watch-interval"] ?? null }),
    stated: at === null ? [] : (["watch-interval", "poker-interval"] as const).filter(isStated).map((setting) => ({ setting, seconds: values[setting] ?? null, at })),
  };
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

/** What is known of each approval that was given, and of the one each of the first steps ends with. One of no document of its own stands once it was given. */
export async function approvalsOf({ run, begun, configuration }: Pick<RunUnderWay, "run" | "begun" | "configuration">, { requirements, design }: Pick<PlanHeader, "requirements" | "design">): Promise<readonly Approval[]> {
  const digestAt = async (path: string | null): Promise<readonly ReturnType<typeof digestOf>[]> => {
    const file = path === null ? null : await readBytes(path);
    return file?.ok === true && file.value !== null ? [digestOf(file.value)] : [];
  };
  const pointed = (pointer: string | null): string | null => (pointer === null ? null : pointedFrom(pointer, { main: begun.project }));
  const now = new Map<string, readonly ReturnType<typeof digestOf>[]>([
    [APPROVED_AT[0], [digestOf(configuration.bytes)]], [APPROVED_AT[1], await digestAt(pointed(requirements))], [APPROVED_AT[2], await digestAt(pointed(design))], [APPROVED_AT[3], await digestAt(begun.plan)],
  ]);
  return [...new Set([...now.keys(), ...run.approvals.map((one) => one.of)])].map((of) => approvalOf({ of, given: run.approvals, now: now.get(of) ?? [] }));
}

// ---- what git says

/** A branch, from the commit its run began at. */
export interface SeenBranch {
  readonly base: Commit | null;
  readonly head: Commit | null;
  readonly sinceTheBase: CommitsSince;
  /** What was committed after one commit of the branch. */
  readonly since: (commit: Commit) => CommitsSince;
}
/** The branch is listed once from the commit the run began at, and what came after a later one is a part of that list. */
export async function branchOf(project: string, name: string | null, base: string | null, prose: ProseOfProject): Promise<SeenBranch> {
  const [head, from] = await Promise.all([name === null ? null : ask(COMMANDS.commitAt(project, { name: `refs/heads/${name}` })), base === null ? null : ask(COMMANDS.commitAt(project, { name: base }))]);
  const changes = name === null || head === null || from === null ? null : await ask(COMMANDS.changesSince(project, { branch: name, since: from }));
  if (changes === null) return { base: from, head, sinceTheBase: "not-read", since: () => "not-read" };
  const commits = commitsSinceOf(changes, prose);
  const since = (commit: Commit): CommitsSince => {
    const at = commits.findIndex((one) => one.commit === commit);
    return commit === from ? commits : at < 0 ? "elsewhere" : commits.slice(at + 1);
  };
  return { base: from, head, sinceTheBase: commits, since };
}

// ---- the full test runs

/** The command of a full test run, as the tool that names it gives it. Null where the project has none, or git does not say which files there are. */
export async function commandOf(project: string, head: Commit, settings: Settings): Promise<string | null> {
  const files = await ask(COMMANDS.filesAt(project, { commit: head }));
  if (files === null) return null;
  const named = settings["test-files"] ?? null;
  const patterns = named?.map(matching);
  return commandOfAFullTestRun.decide({
    testCommand: settings["test-command"] ?? null, files: patterns === undefined ? null : files.filter((file) => patterns.some((one) => one.test(file))).map(shellWord),
    regressionCommand: settings["regression-command"] ?? null, hasRunner: files.includes(RUNNER),
  })?.command ?? null;
}

export interface FullTestRuns {
  readonly said: readonly SaidOfHead[];
  readonly underWay: boolean;
  /** Why the newest run says nothing of any commit. */
  readonly nothing: ShowsNothing | null;
}
/** Whether a run was begun in the turn the session is in and was not reported. One goes on only as long as its turn does. */
const isUnderWay = ({ session, turnBeganAt }: Pick<RunUnderWay, "session" | "turnBeganAt">, one: TestRun): boolean =>
  session.turn !== null && one.session === session.session && one.reported === null && turnBeganAt !== null && one.intended.at >= turnBeganAt;
/** Why the newest of these runs is evidence of nothing. Null where it shows something, or none was made. */
export type ShowsNothing = Extract<TestRunEvidence, { readonly shows: "nothing" }>["why"];
function whyNothing({ configuration, made }: MadeRuns): ShowsNothing | null {
  const last = made.at(-1);
  if (last === undefined) return null;
  if (last.run.intended.configuration !== configuration) return "other-configuration";
  const showed = testRunEvidence(last.run, last.shown);
  return showed.shows === "nothing" ? showed.why : null;
}
export async function fullTestRunsIn(under: RunUnderWay, command: string | null, since: SeenBranch["since"]): Promise<FullTestRuns> {
  const { run } = under;
  if (command === null) return { said: [], underWay: false, nothing: null };
  const ofCommand = await madeRunsOf(under, command);
  const { configuration, made } = ofCommand;
  const [first] = made;
  const runs = first === undefined ? [] : fullTestRunsOf({ command: first.run.intended.command, configuration }, made);
  const said = [
    ...runs.map((one) => ({ at: one.at, kind: "full-test-run", run: one, failedBefore: failedBefore(one.commit, run), since: since(one.commit) } as const)),
    ...run.waivers.filter(({ of }) => of === "full-test-run").map(({ at, commit }) => ({ at, kind: "released-over", commit, since: since(commit) } as const)),
  ];
  return {
    said: said.toSorted((one, other) => secondsBetween(other.at, one.at)),
    underWay: made.some((one) => isUnderWay(under, one.run)), nothing: whyNothing(ofCommand),
  };
}

/** The runs that were made of a named command, and the configuration a run has to have been made under to count now. */
export interface MadeRuns extends Pick<NamedTestRun, "configuration"> {
  /** In the order of their results, those that showed nothing among them. */
  readonly made: readonly MadeTestRun[];
}
/** They are read from every worktree, for a run is typed wherever its commit is checked out. With no command named they are those of every one. */
export async function madeRunsOf({ session, configuration, store }: Pick<RunUnderWay, "session" | "configuration" | "store">, command: string | null): Promise<MadeRuns> {
  const all = (await Promise.all((await idsKept(testRuns.place, store)).map(async (worktree) => testRunsOf(worktree, await recordAt(testRuns, { worktree }, store, failsOnUnread))))).flat();
  const own = all.filter(({ intended }) => command === null || intended.command === command).toSorted((one, other) => secondsBetween(other.reported?.at ?? other.intended.at, one.reported?.at ?? one.intended.at));
  const shown = await valuesOf(own.map((one) => one.session), async (id) => shownFailure(id === session.session ? session : await sessionOf(id, store)));
  const made = own.flatMap((one): readonly MadeTestRun[] => { const by = shown.get(one.session); return by === undefined ? [] : [{ run: one, shown: by }]; });
  return { configuration: digestOf(configuration.bytes), made };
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
}
/** `agents` are those of the run, each once, whoever holds them. */
export async function followedBranchOf(under: RunUnderWay, plan: Plan, agents: readonly AgentEntry[]): Promise<BranchFollowed> {
  const { run, begun, configuration } = under;
  const { header } = plan;
  const all = [...plan.tasks.values()];
  const prose = proseOf(begun.project, configuration.values);
  const approved = new Set((await approvalsOf(under, header)).flatMap((one) => (one.is === "standing" ? [one.of] : [])));
  const { base, head, sinceTheBase, since } = await branchOf(begun.project, header.workingBranch, header.base, prose);
  const command = head === null ? null : await commandOf(begun.project, head, configuration.values);
  const { said, underWay, nothing } = await fullTestRunsIn(under, command, since);
  // Which test shows a criterion turns no question, so none is named.
  const reviewed = await questionsReviewed({ run, plan, main: begun.project, branch: base === null || typeof sinceTheBase === "string" ? null : { base, since: sinceTheBase }, tests: [] });
  const atStart: RunAtAStart = {
    plan, run, withAnAgent: new Set(agents.filter(isOpen).flatMap(({ task }) => task ?? [])), ofProse: new Set(all.filter((task) => writesProseAlone(task, prose)).map(({ id }) => id)),
    approved, questions: new Map(reviewed.map((one) => [one.question, questionNow(one)])), head: headState(said).is, isHeldByATestRun: false, decisions: [],
  };
  const order = orderOfTaskStarts.decide(atStart);
  const followed: FollowedBranch = {
    setting: header.fullTestRuns ?? USUAL_FULL_TEST_RUNS, head, command, underWay, said, sinceTheBase, step: run.step, planIsApproved: approved.has(PLAN),
    buildIsOpen: all.some((task) => writesCode(task) && !isOver(stateOfTask(run, task.id).is)), taskCanStart: order.some(({ waits }) => waits.length === 0), work: workUnderWay(run, agents),
  };
  const begunTasks = all.filter(({ id }) => isAtWork(stateOfTask(run, id).is));
  const every = await madeRunsOf(under, null);
  const made = every.made.filter(({ run: one }) => isOfTheTimedTests(one.intended.command));
  const { timed, reported } = head === null ? { timed: { is: "none" } as const, reported: null } : await timedTestsOf({
    run, project: begun.project, header, head, state: headState(said), isQuiet: isBuilding(followed) && !followed.buildIsOpen && begunTasks.length === 0,
    configuration: every.configuration, made, underWay: made.findLast((one) => isUnderWay(under, one.run)) ?? null, commandAt: (commit) => commandOf(begun.project, commit, configuration.values),
  });
  return { atStart, order, followed, runs: { due: fullTestRunIsDue.decide(followed), timed }, timedRun: reported, nothing: { full: nothing, timed: whyNothing({ ...every, made }) }, begunTasks };
}
