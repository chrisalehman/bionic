// When the working branch is tested whole. Nothing follows the branch and nothing is kept: whoever asks works the answer out again from
// the run's record and the branch's own list of commits. bionic starts no test run; it says which command is to be typed, and on which commit.
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { folderOf } from "../../core/text/paths.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import { agentName, isOpen } from "../agents/entries.ts";
import { isReadOnly } from "../agents/roles.ts";
import type { AgentEntry } from "../agents/types.ts";
import { type CommitsSince, headState, isPassedOrReleasedOver, type SaidOfHead } from "../evidence/test-runs.ts";
import type { FullTestRun } from "../evidence/types.ts";
import { matching } from "../plan/files.ts";
import { isBuilding } from "../plan/steps.ts";
import type { FullTestRuns, Step } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import { RUNNER, THESE_ALONE } from "../shell-command/kinds.ts";
import { isOver } from "../steps/questions.ts";
import type { TimedTests } from "./timed-tests.ts";
import type { FullTestRunDue } from "./types.ts";

type Commit = Id<"commit">;

// ---- its command

interface TestCommands {
  /** The project's command for one test file, which is named after it. */
  readonly testCommand: string | null;
  /** The files at that commit the project names as its tests, each written as one word of a command. Null where it names none. */
  readonly files: readonly string[] | null;
  readonly regressionCommand: string | null;
  /** Whether the commit holds the runner a project may have of its own. */
  readonly hasRunner: boolean;
}
/**
 * Each file's tests are started only where those before passed, so the command ends well only where every one did. Each has a shell of its
 * own, for a project's command that divides, comments out or joins would end the line they all stand on.
 */
export const commandOfAFullTestRun = chooses({
  name: "command-of-a-full-test-run",
  decides: "The full test run is one command: the project's command for one file, for each file it names as a test; or else its one command for all; or else its own runner. A project with none of these has no full test run.",
  appliesTo: "tool",
  decide: ({ testCommand, files, regressionCommand, hasRunner }: TestCommands): { readonly command: string; readonly by: "files" | "project" | "runner" } | null => {
    if (testCommand !== null && !isBlank(testCommand) && files !== null) return files.length === 0 ? null : { command: typedIn(files.map((file) => ["sh", "-c", `${testCommand} ${file}`])), by: "files" };
    if (regressionCommand !== null && !isBlank(regressionCommand)) return { command: regressionCommand, by: "project" };
    return hasRunner ? { command: RUNNER, by: "runner" } : null;
  },
});

// ---- the command of a task's own test run

interface OfATask {
  /** The paths of the task, as the plan has them. */
  readonly files: readonly string[];
  /** What the project names as its tests. Null where it names none. */
  readonly named: readonly string[] | null;
  readonly testCommand: string | null;
  /** Whether the project's own runner is there and takes the files it is to run alone. */
  readonly runsTheseAlone: boolean;
}
const isShellTest = (file: string): boolean => file.endsWith(".test.sh");
/** The runner takes a file by its name, and only one that lies beside it. */
export const BESIDE_THE_RUNNER = folderOf(RUNNER);
const OF_THE_RUNNER = new RegExp(`^${BESIDE_THE_RUNNER}/([^/]+)$`);
/**
 * A test of the shell is the runner's where it takes it, and runs by itself where it does not. Any other is run by the project's command for
 * one file. A task whose tests cannot all be run so has no command: one that left some out would be taken for a pass of them all.
 */
export const commandOfATasksTestRun = chooses({
  name: "command-of-a-tasks-test-run",
  decides: "The test run of a task is one command for the test files the task names, and for no others: the project's runner for those it takes, and the project's command for one file for each of the rest.",
  appliesTo: "tool",
  decide: ({ files, named, testCommand, runsTheseAlone }: OfATask): { readonly command: string | null; readonly tests: readonly string[] } => {
    const patterns = (named ?? []).map(matching);
    // A path with a mark that stands for any name is of no one file.
    const tests = [...new Set(files)].filter((file) => !/[*?]/.test(file) && (isShellTest(file) || patterns.some((one) => one.test(file))));
    const command = testCommand === null || isBlank(testCommand) ? null : testCommand;
    const isTaken = (file: string): boolean => runsTheseAlone && OF_THE_RUNNER.test(file) && (isShellTest(file) || command === null);
    const ofTheRunner = tests.filter(isTaken).map((file) => file.replace(OF_THE_RUNNER, "$1"));
    const alone = tests.filter((file) => !isTaken(file)).map((file) => {
      if (isShellTest(file)) return ["bash", file];
      return command === null ? null : ["sh", "-c", `${command} ${shellWord(file)}`];
    });
    const parts = [...(ofTheRunner.length === 0 ? [] : [[RUNNER, THESE_ALONE, ...ofTheRunner]]), ...alone.filter((one) => one !== null)];
    return { command: parts.length === 0 || alone.includes(null) ? null : typedIn(parts), tests };
  },
});

// ---- whether it is due

/** The agents of a run that may still change the working branch. One whose work is done but for the full test run is none. */
export interface WorkUnderWay {
  readonly atWork: readonly string[];
  /** Ended, with work that has neither landed nor been given up. */
  readonly ended: readonly string[];
}

/** Of each agent that writes: the open ones, and where no other has its task the last one that had it. A landed or dropped task leaves no work. */
export function workUnderWay({ tasks }: Pick<RunState, "tasks">, agents: readonly AgentEntry[]): WorkUnderWay {
  const writing = agents.filter(({ role, task }) => !isReadOnly(role) && (task === null || !isOver(tasks.get(task)?.is ?? "pending")));
  const open = writing.filter(isOpen);
  const left = writing.filter(({ task }) => task !== null && !open.some((one) => one.task === task));
  const last = left.filter(({ task }, at) => !left.slice(at + 1).some((later) => later.task === task));
  return { atWork: open.map(agentName), ended: last.map(agentName) };
}

/** The working branch of a run, and what the run's record and git say of it. */
export interface FollowedBranch {
  readonly setting: FullTestRuns;
  /** Null where the branch is not there, and where git could not be asked. */
  readonly head: Commit | null;
  /** Null where the project has none, and where git could not be asked. */
  readonly command: string | null;
  /**
   * Whether a full test run of this branch was begun and has not ended. Where git could not be asked it says why: nobody knows then which
   * command such a run has, and so neither whether one goes on nor what any showed.
   */
  readonly underWay: boolean | { readonly unread: string };
  /** In the order of the record. */
  readonly said: readonly SaidOfHead[];
  /** The commits of the branch since the one the run began from. */
  readonly sinceTheBase: CommitsSince;
  readonly step: Step;
  readonly planIsApproved: boolean;
  readonly buildIsOpen: boolean;
  /** Whether a task waits for nothing but an agent. */
  readonly taskCanStart: boolean;
  /** Null where it could not be read, which is not taken for nobody. */
  readonly work: WorkUnderWay | null;
}

const isNobody = (work: WorkUnderWay | null): boolean => work !== null && work.atWork.length === 0 && work.ended.length === 0;

const runsIn = (said: readonly SaidOfHead[]): readonly (readonly [FullTestRun, CommitsSince])[] => said.flatMap((one) => (one.kind === "full-test-run" ? [[one.run, one.since] as const] : []));
/**
 * How many commits stand on the branch since the last one a full test run gave a result for, a failure as much as a pass, or since the run
 * began. Null where git did not say.
 */
function landedSinceARun({ said, sinceTheBase }: FollowedBranch): number | null {
  const since = runsIn(said).map(([, commits]) => commits).filter((commits) => commits !== "elsewhere");
  const counts = (since.length === 0 ? [sinceTheBase] : since).map((commits) => (typeof commits === "string" ? null : commits.length));
  return counts.reduce((least, one) => (least === null || one === null ? null : Math.min(least, one)));
}

/** The one answer to whether a full test run is due. Each place that shows it, holds a start by it or names the command asks here. */
function dueOn(branch: FollowedBranch): FullTestRunDue {
  const { setting, head, command, said, buildIsOpen, taskCanStart, work } = branch;
  if (setting.when === "never") return { due: false, why: "never" };
  if (typeof branch.underWay !== "boolean") return { due: "not-asked", why: branch.underWay.unread };
  if (branch.underWay) return { due: false, why: "under-way" };
  if (command === null) return { due: false, why: "no-command" };
  if (head === null) return { due: "not-known" };
  if (runsIn(said).some(([{ commit }]) => commit === head)) return { due: false, why: "ran-here" };
  const state = headState(said).is;
  if (isPassedOrReleasedOver(state)) return { due: false, why: "no-landing-since" };
  if (!isBuilding(branch) || (setting.when === "end" && buildIsOpen)) return { due: false, why: "later" };
  const landed = landedSinceARun(branch);
  const isFull = landed !== null && landed >= (setting.when === "after-landings" ? setting.count : 1);
  const because = isFull ? "landings" : !taskCanStart && isNobody(work) ? "nothing-else" : null;
  if (because === null) return landed === null ? { due: "not-known" } : { due: false, why: "later" };
  return { due: true, commit: head, command, last: runsIn(said).at(-1)?.[0] ?? null, because, landed };
}
export const fullTestRunIsDue = chooses({
  name: "full-test-run-is-due",
  decides: "A full test run is due on the head of the working branch once as much has landed since the last one as the plan says, or sooner where nothing can start and nobody is at work; at the end, once every task is built. None is due on a head that has a result, or where only prose or the release's documents changed since a pass.",
  appliesTo: "tool",
  decide: dueOn,
});

// ---- what a run that is due holds back, and what it waits for

interface DueRuns {
  readonly due: FullTestRunDue;
  readonly timed: TimedTests;
}
interface ToRun {
  readonly run: "full" | "first" | "again";
  readonly commit: Commit;
  readonly command: string;
}
/** A plan that has no full test run has no timed tests made either, so none of them holds anything back. */
const isNever = (due: FullTestRunDue): boolean => due.due === false && due.why === "never";
/**
 * The run that is to be made now. The timed tests are owed only by a version whose full test run passed or was released over, and such a
 * version owes no full test run, so never are both.
 */
function toRunNow({ due, timed }: DueRuns): ToRun | null {
  if (isNever(due)) return null;
  if (due.due === true) return { run: "full", commit: due.commit, command: due.command };
  return (timed.is === "first" || timed.is === "again") && timed.now ? { run: timed.is, commit: timed.commit, command: timed.command } : null;
}

type Told = { readonly run: ToRun["run"]; readonly commit: string; readonly command: string };
export const fullTestRunIsTold = tells({
  name: "full-test-run-is-told",
  decides: "Where a full test run or the timed tests are due, the orchestrator is told the command and the commit, to the letter.",
  appliesTo: "tool",
  decide: (runs: DueRuns): Told | null => {
    const now = toRunNow(runs);
    return now === null ? null : { ...now };
  },
});

type Held =
  | { readonly run: ToRun["run"] | "under-way"; /** Empty where it is not known. */ readonly commit: string; readonly landed: number }
  /** One may be under way, and git could not be asked. */
  | { readonly run: "not-known"; readonly why: string };
/** Where a run is due only since nothing else can go on, a start would be something that can, so it is held by that run no longer. */
export const noStartWhileAFullTestRunIsDue = refuses({
  name: "no-start-while-a-full-test-run-is-due",
  decides: "While a full test run or the timed tests are under way, or are due for what has landed, no agent of any role is started: the run has the machine to itself, and new work would put it off for ever. Nor is one while git cannot be asked, for a run may then be under way and nobody knows.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: (runs: DueRuns): Held | null => {
    const { due, timed } = runs;
    if (timed.is === "under-way" && !isNever(due)) return { run: "under-way", commit: timed.commit, landed: 0 };
    if (due.due === false && due.why === "under-way") return { run: "under-way", commit: "", landed: 0 };
    if (due.due === "not-asked") return { run: "not-known", why: due.why };
    const now = due.due === true && due.because !== "landings" ? null : toRunNow(runs);
    return now === null ? null : { run: now.run, commit: now.commit, landed: due.due === true ? due.landed ?? 0 : 0 };
  },
});

type Waits = { readonly commit: string; readonly atWork: readonly string[]; readonly ended: readonly string[]; readonly isRead: boolean };
export const fullTestRunWaitsForWorkUnderWay = refuses({
  name: "full-test-run-waits-for-work-under-way",
  decides: "A full test run that is due is begun only once no agent that writes to the run is at work and what the others left has landed or was given up. Where that cannot be read, it waits.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ work, ...runs }: DueRuns & { readonly work: WorkUnderWay | null }): Waits | null => {
    const now = toRunNow(runs);
    return now === null || isNobody(work) ? null : { commit: now.commit, atWork: work?.atWork ?? [], ended: work?.ended ?? [], isRead: work !== null };
  },
});

interface Start {
  readonly branch: FollowedBranch;
  /** The task an agent is to be started for. */
  readonly task: TaskId;
  /** The tasks an agent was started for whose work has neither landed nor been given up. */
  readonly open: readonly TaskId[];
}
/** How many more tasks may start before the next full test run, and what that is worked out from. */
interface PlacesLeft {
  readonly count: number;
  readonly landed: number;
  readonly free: number;
}
/**
 * Each task at work is a landing to come, so it is counted with those that were made. Landings that owe no full test run are not counted,
 * for no result would ever give their places back. Null where nothing is counted: where the plan has no such count or its work has not begun,
 * where a run that is due or under way holds every start already, and where git did not say how many landed.
 */
export function placesBeforeTheNextFullTestRun({ branch, open }: Pick<Start, "branch" | "open">): PlacesLeft | null {
  const { setting } = branch;
  const due = dueOn(branch);
  if (setting.when !== "after-landings" || !isBuilding(branch) || (due.due === true && due.because === "landings") || (due.due === false && due.why === "under-way")) return null;
  const stands = landedSinceARun(branch);
  if (stands === null) return null;
  const landed = due.due === true || (due.due === false && due.why === "later") ? stands : 0;
  return { count: setting.count, landed, free: Math.max(0, setting.count - landed - open.length) };
}
type NoPlace = { readonly task: string; readonly count: number; readonly landed: number; readonly open: readonly string[] };
export const noStartPastTheNextFullTestRun = refuses({
  name: "no-start-past-the-next-full-test-run",
  decides: "No agent is started for one more task where what has landed since the last full test run, and the tasks at work, are as many as the plan has land between two such runs.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ branch, task, open }: Start): NoPlace | null => {
    const others = open.filter((one) => one !== task);
    const places = placesBeforeTheNextFullTestRun({ branch, open: others });
    return places === null || places.free > 0 ? null : { task, count: places.count, landed: places.landed, open: others };
  },
});

export const fullTestRunRules = [commandOfAFullTestRun, commandOfATasksTestRun, fullTestRunIsDue, fullTestRunIsTold, noStartWhileAFullTestRunIsDue, fullTestRunWaitsForWorkUnderWay, noStartPastTheNextFullTestRun] as const;
