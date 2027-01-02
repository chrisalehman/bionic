// What the tools on tasks do. Each reads the run, its plan as it is in force and its agents, and lets the rules decide before anything is
// changed. What is changed is an entry of the run's record: the plan stays the person's.
import { consult } from "../../core/consult.ts";
import { parseId, type TaskId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import {
  noCorrectionBeforeTheMerge, noSecondReaderOfAnUnrecordedReview, noStartBeforeItsWaitsAreMet, noStartUnderAHalt, roleOfATask, taskTellsItsRole,
} from "../../domain/admission/start-rules.ts";
import type { TaskStart } from "../../domain/admission/types.ts";
import { agentTypeOf } from "../../domain/agents/roles.ts";
import { branchForTheTask } from "../../domain/agents/task-brief.ts";
import type { Role, TaskWorktree } from "../../domain/agents/types.ts";
import { noStartWhileAFullTestRunIsDue } from "../../domain/landing/full-test-runs.ts";
import { landingQueueOf } from "../../domain/landing/queue.ts";
import {
  dropFollowsTheApprovedPlan, namedTaskCanBeRead, namedTaskIsOfThePlan, noDropOfLandedTask, noDropOfTaskAtWork, noStartOfLandedTask, noStartOutsideTheApprovedPlan,
} from "../../domain/plan/drop-rules.ts";
import { writesCode } from "../../domain/plan/files.ts";
import { changeOf } from "../../domain/monitor/news-and-actions.ts";
import { titleOf } from "../../domain/plan/tasks.ts";
import type { Task } from "../../domain/plan/types.ts";
import { hasLanded, stateOfTask } from "../../domain/report/work.ts";
import { isOver } from "../../domain/steps/questions.ts";
import type { RunState, TaskState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import { lineOfTheBrief } from "../../messages/tell/task.ts";
import type { Commit } from "../../system/git.ts";
import { notReadTold } from "../agents-named.ts";
import { type Called, did, directed, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { judgeStart } from "../events/before-agent-start.ts";
import { faultOfGit, headOfBranch } from "../git-answers.ts";
import { tried } from "../kept.ts";
import { checkOfThePrepared } from "../landings.ts";
import { unrecordedReadings } from "../review-files.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay } from "../run-read.ts";
import { hasRunnerAt, testRunOfFiles } from "../named-commands.ts";
import { addToRun, openRunOf, planIsGone, runAskedAbout } from "../runs.ts";
import { mergeOf, type SeenMerge, worktreesOfRun } from "../step-facts.ts";
import { agentsWith, approvedPlanOf, briefMade, rowsNotRead, servedBy, tasksIn, type Work, workOf } from "../task-brief.ts";
import { worktreeMade } from "./worktree.ts";

// ---- what each of them goes by

type WorkOfACall = { readonly work: Work } | { readonly answer: ToolAnswer };
async function workIn(run: RunState, called: Called): Promise<WorkOfACall> {
  const work = await workOf(run, called);
  return work.ok ? { work: work.value } : { answer: not(work.error) };
}
/** The run a call that changes something is about, which is open. */
async function workToChange(called: Called): Promise<WorkOfACall> {
  const own = await openRunOf(called);
  return own.ok ? await workIn(own.value.run, called) : { answer: own.error };
}
/** The run a call that only reads is about, which may be closed. */
async function workAskedAbout(called: Called): Promise<WorkOfACall> {
  const asked = await runAskedAbout(called);
  if (!asked.ok) return { answer: asked.error };
  const { run, plan } = asked.value;
  return plan === null ? { answer: planIsGone(run.run, called) } : await workIn(run, called);
}

/** The plan's rows by their ids, as the rules on a named task take them. One that is not understood is a row of the plan all the same, where a call could name it. */
function everyRow({ plan, faults }: Work, ...others: readonly TaskId[]): { readonly tasks: ReadonlyMap<TaskId, null> } {
  const unread = rowsNotRead(faults).flatMap((written) => { const id = parseId("task", written); return id.ok ? [id.value] : []; });
  return { tasks: new Map([...plan.tasks.keys(), ...unread, ...others].map((id) => [id, null])) };
}

// ---- what keeps every task from starting

const HALT = [noStartUnderAHalt] as const;
const DUE = [noStartWhileAFullTestRunIsDue] as const;
const heldBy = ({ under: { run } }: Work, { runs }: BranchFollowed, called: Called): readonly Said[] =>
  [...consult(HALT, { halt: run.halt }, openedIn(HALT, called), "never"), ...consult(DUE, runs, openedIn(DUE, called), "never")];

// ---- start

/** The task and the name of its agent. Null where the next free one is to be taken. */
interface AskedOfABrief {
  readonly task: TaskId;
  readonly agent: string | null;
}
interface AskedStart extends AskedOfABrief {
  readonly role: Role | null;
}
const STARTED = [namedTaskIsOfThePlan, namedTaskCanBeRead, noStartOfLandedTask] as const;
const APPROVED = [noStartOutsideTheApprovedPlan] as const;
const ROLE = [taskTellsItsRole] as const;
const WAITS = [noStartBeforeItsWaitsAreMet] as const;
const MERGED = [noCorrectionBeforeTheMerge] as const;
const RECORDED = [noSecondReaderOfAnUnrecordedReview] as const;

/**
 * What its agent would be refused for is asked as soon as the brief is there that the answer rests on, so a start that is refused leaves
 * that brief and nothing else. The task counts as begun from its entry on, which comes last, once the agent has all it works with.
 */
export async function startTask({ given: { task: id, agent, role }, ...called }: Called & { readonly given: AskedStart }, tools: readonly string[]): Promise<ToolAnswer> {
  const found = await workToChange(called);
  if ("answer" in found) return found.answer;
  const { work } = found;
  const { under: { run, begun: { project } }, plan, faults } = work;
  const unfit = consult(STARTED, { task: id, plan: everyRow(work), faults, hasLanded: hasLanded(run, id) }, openedIn(STARTED, called), "at-first-refusal");
  const task = plan.tasks.get(id);
  if (unfit.length > 0 || task === undefined) return not(...unfit);

  const approved = await approvedPlanOf(work, called);
  if (approved.refused.length > 0) return not(...approved.refused);
  const outside = consult(APPROVED, { task: id, approved: approved.texts.map((text) => ({ tasks: tasksIn(text) })) }, openedIn(APPROVED, called), "never");
  if (outside.length > 0) return not(...outside);

  const does = role ?? roleOfATask.decide({ task, rigor: plan.header.rigor });
  const branch = await followedBranchOf(work.under, plan, work.agents);
  const head = await headOfBranch(project, plan.header.workingBranch);
  if (!head.ok) return not({ message: "working-head-not-told", facts: { task: id, ...faultOfGit(head.error) } });
  const from = await beginningOf(task, work, head.value);
  const start = branch.order.find((one) => one.task === id);
  const stops: readonly Said[] = [
    ...consult(ROLE, { task, rigor: plan.header.rigor, named: role }, openedIn(ROLE, called), "never"),
    // One that was begun waits for nothing any more: its agent is gone, and another goes on with the work.
    ...(start === undefined ? [] : consult(WAITS, { ...start, kind: task.kind }, openedIn(WAITS, called), "never")),
    ...consult(MERGED, { task, merge: from.merge }, openedIn(MERGED, called), "never"),
    ...consult(RECORDED, { task, unrecorded: task.kind === "review" ? await unrecordedReadings({ run, plan, main: project }, work.agents, called.store) : [] }, openedIn(RECORDED, called), "never"), ...heldBy(work, branch, called),
    ...(from.worktree === "none-to-begin-at" && from.merge === "seen" ? [{ message: "task-has-no-base", facts: { task: id, branch: plan.header.workingBranch ?? "" } } as const] : []),
  ];
  if (stops.length > 0 || does === null) return not(...stops);

  const brief = await briefMade(work, { task: id, agent, tools }, called);
  if ("refused" in brief) return not(...brief.refused);
  const { name, path } = brief.made;
  const stopped = (...why: readonly Said[]): ToolAnswer => not({ message: "task-not-started", facts: { task: id, brief: path } }, ...why);
  const agentType = agentTypeOf(does);
  const { caller: { session, agent: by }, folder } = called;
  const judged = await tried(judgeStart({ session, agent: by?.id ?? null, folder, start: { kind: "agent-start", how: "new", agentType, name, model: null, brief: { raw: lineOfTheBrief({ brief: path }) }, background: true } }, called));
  if (!judged.ok) return stopped({ message: "task-start-not-judged", facts: { task: id, why: judged.error } });
  if (judged.value.refusals.length > 0) return stopped(...judged.value.refusals);

  const made = typeof from.worktree === "string" ? null : "id" in from.worktree ? { made: from.worktree, beside: [] } : await worktreeMade({ ...from.worktree, parent: null, agent: name }, called);
  if (made !== null && "refused" in made) return stopped(...made.refused);
  const unkept = notKept(await addToRun(run.run, session, { kind: "task-started", task: id, worktree: made?.made.id ?? null }, called, called.call));
  if (unkept !== null) return stopped({ message: "task-not-recorded", facts: { task: id, as: "started", why: unkept } });
  return did({
    message: "task-started",
    facts: { task: id, step: task.step, title: titleOf(task), name, agentType, brief: path, project, worktree: made?.made.path ?? "", branch: made?.made.branch ?? "", base: made?.made.base ?? "" },
  }, ...(made?.beside ?? []), ...judged.value.context);
}

/** The worktrees of a task that still stand. */
const worktreesOfTask = async (task: TaskId, under: RunUnderWay): Promise<readonly TaskWorktree[]> => (await worktreesOfRun(under)).filter((one) => one.task === task);
/** Where the work of a task is: the worktree it was started in, for only that one holds what was done, or else any made for it. */
function worktreeOfTheWork(task: TaskId, worktrees: readonly TaskWorktree[], { run }: RunUnderWay): TaskWorktree | undefined {
  const state = stateOfTask(run, task);
  return worktrees.find(({ id }) => "started" in state && id === state.started.worktree) ?? worktrees[0];
}

interface Beginning {
  /** Whether the release was merged, which is asked for a correction alone. */
  readonly merge: SeenMerge["is"];
  /** The one the task has, or what one is to be made from. */
  readonly worktree: TaskWorktree | { readonly base: Commit; readonly branch: string } | "none-needed" | "none-to-begin-at";
}
/** A worktree begins at the working branch's head, and that of a correction at the merge of the release. A task that writes no file of the project needs none, and the merge itself is made in the main checkout. */
async function beginningOf(task: Task, { under, plan: { header } }: Work, head: Commit | null): Promise<Beginning> {
  const { run, begun: { project } } = under;
  const merged: SeenMerge = task.kind !== "correction" ? { is: "seen", at: head } : head === null ? { is: "not-known", at: null } : await mergeOf({ main: project, head, integration: header.integrationBranch });
  if (task.kind === "integrate" || !writesCode(task)) return { merge: merged.is, worktree: "none-needed" };
  const standing = worktreeOfTheWork(task.id, await worktreesOfTask(task.id, under), under);
  return { merge: merged.is, worktree: standing ?? (merged.at === null ? "none-to-begin-at" : { base: merged.at, branch: branchForTheTask(task, { run: run.run, epic: header.epic }) }) };
}

// ---- drop

const DROPPED = [dropFollowsTheApprovedPlan, namedTaskIsOfThePlan, noDropOfLandedTask, noDropOfTaskAtWork] as const;

export async function dropTask({ given: { task, why }, ...called }: Called & { readonly given: { readonly task: TaskId; readonly why: string } }): Promise<ToolAnswer> {
  const found = await workToChange(called);
  if ("answer" in found) return found.answer;
  const { work } = found;
  const { under, agents } = work;
  const { run } = under;
  const { is } = stateOfTask(run, task);
  const refused = consult(DROPPED, { task, step: run.step, plan: everyRow(work), hasLanded: is === "landed", agents: agentsWith(task, agents), waitsToLand: is === "ready" }, openedIn(DROPPED, called), "at-first-refusal");
  if (refused.length > 0) return not(...refused);

  const unkept = notKept(await addToRun(run.run, called.caller.session, { kind: "task-dropped", task, reason: why, direction: directed(called) }, called, called.call));
  if (unkept !== null) return not({ message: "task-not-recorded", facts: { task, as: "dropped", why: unkept } });
  const worktrees = (await worktreesOfTask(task, under)).map(({ path }) => path);
  return did({ message: "task-recorded-as-dropped", facts: { task, worktrees } }, ...notReadTold(work.notRead));
}

// ---- brief

/** The names of bionic's tools are the table's, which hands them in: no operation knows it. */
export async function briefTask({ given: { task, agent }, ...called }: Called & { readonly given: AskedOfABrief }, tools: readonly string[]): Promise<ToolAnswer> {
  const found = await workToChange(called);
  if ("answer" in found) return found.answer;
  const { work } = found;
  const brief = await briefMade(work, { task, agent, tools }, called);
  return "refused" in brief ? not(...brief.refused) : did({ message: "task-brief-made", facts: { task, ...brief.made } }, ...notReadTold(work.notRead));
}

// ---- show

const NAMED = [namedTaskIsOfThePlan, namedTaskCanBeRead] as const;

export async function showTask({ given: { task }, ...called }: Called & { readonly given: { readonly task: TaskId } }): Promise<ToolAnswer> {
  const asked = await workAskedAbout(called);
  if ("answer" in asked) return asked.answer;
  const { work } = asked;
  const { under, plan, faults } = work;
  const { run } = under;
  const refused = consult(NAMED, { task, plan: everyRow(work, ...run.tasks.keys()), faults }, openedIn(NAMED, called), "at-first-refusal");
  if (refused.length > 0) return not(...refused);

  const branch = run.closed === null ? await followedBranchOf(under, plan, work.agents) : null;
  const order = branch?.order ?? [];
  const held = branch === null || !order.some((one) => one.task === task) ? [] : heldBy(work, branch, called);
  const planned = plan.tasks.get(task);
  const worktrees = await worktreesOfTask(task, under);
  return did(
    listed(task, work, order, held.length === 0), ...held, ...(planned === undefined ? [] : [rowOf(planned)]),
    ...worktrees.map(({ path, branch: on, base, agentName: agent }): Said => ({ message: "worktree-of-task", facts: { path, branch: on, base, agent: agent ?? "" } })),
    ...(planned === undefined ? [] : [await testRunOf(planned, worktreeOfTheWork(task, worktrees, under)?.path ?? null, under)]), ...await checkOf(task, work), ...notReadTold(work.notRead),
  );
}
const rowOf = (task: Task): Said => ({ message: "task-in-plan", facts: { task: task.id, does: task.does, serves: servedBy(task), files: task.files.map(({ path }) => path), artifact: task.artifact ?? "" } });

/** The test run of a task is typed where its work is, and before it has a worktree in the main checkout. */
async function testRunOf({ id, files }: Task, worktree: string | null, { begun: { project }, configuration: { values } }: RunUnderWay): Promise<Said> {
  const folder = worktree ?? project;
  const { command, tests } = testRunOfFiles(files.map(({ path }) => path), values, await hasRunnerAt(folder));
  return command === null ? { message: "task-has-no-test-run", facts: { task: id, tests } } : { message: "task-test-run", facts: { task: id, command, folder } };
}

/** The check of a landing that is prepared and has not ended, as the one who lands it is to type it. */
async function checkOf(task: TaskId, { under, plan: { header } }: Work): Promise<readonly Said[]> {
  const { run } = under;
  const prepared = landingQueueOf(run).find((one) => one.task === task)?.prepared ?? null;
  if (prepared === null || run.closed !== null) return [];
  const check = await checkOfThePrepared(prepared, { ...under, header });
  if (!check.ok) return [{ message: "landing-check-not-known", facts: { task, ...faultOfGit(check.error) } }];
  if (check.value === null) return [{ message: "landing-check-not-known", facts: { task, why: "its-merge-was-not-read", said: prepared.commit } }];
  const { place: { folder }, command } = check.value;
  return [{ message: "landing-check-of-task", facts: { task, command: command ?? "", folder } }];
}

// ---- list

interface AskedList {
  readonly landed: boolean | null;
  readonly ordered: boolean | null;
}
export async function listTasks({ given: { landed, ordered }, ...called }: Called & { readonly given: AskedList }): Promise<ToolAnswer> {
  const asked = await workAskedAbout(called);
  if ("answer" in asked) return asked.answer;
  const { work } = asked;
  const { under: { run }, plan, faults } = work;
  const all: readonly TaskId[] = [...new Set([...plan.tasks.keys(), ...run.tasks.keys()])];
  const told = landed === true ? all.filter((id) => hasLanded(run, id)) : all;
  if (landed === true && told.length === 0) return did({ message: "no-task-landed", facts: { run: run.run } });

  // In a closed run nothing starts, so nothing waits.
  const branch = run.closed === null ? await followedBranchOf(work.under, plan, work.agents) : null;
  const held = branch === null ? [] : heldBy(work, branch, called);
  const order = branch?.order ?? [];
  const notRead = rowsNotRead(faults);
  return did(
    { message: "tasks-of-run", facts: { run: run.run, count: told.length, which: landed === true ? "landed" : "all" } },
    ...(ordered === true ? inOrder(told, run, order) : told).map((id) => listed(id, work, order, held.length === 0 && branch !== null)),
    ...(notRead.length === 0 ? [] : [{ message: "tasks-not-understood", facts: { rows: notRead } } as const]), ...(landed === true ? [] : held), ...notReadTold(work.notRead),
  );
}

/** What is over comes first, as it ended, then what is at work, and then what has not started, as it is to start. */
function inOrder(tasks: readonly TaskId[], run: RunState, order: readonly TaskStart[]): readonly TaskId[] {
  const over = tasks.flatMap((id) => { const state = stateOfTask(run, id); return isOver(state.is) ? changeOf(state).map((at) => ({ id, at })) : []; }).toSorted((one, other) => byBytes(one.at, other.at)).map(({ id }) => id);
  const toStart = order.map(({ task }) => task).filter((id) => tasks.includes(id));
  return [...over, ...tasks.filter((id) => !over.includes(id) && !toStart.includes(id)), ...toStart];
}

const NOTHING_WAITED_FOR = { tasks: [], outside: [], decisions: [], files: [], also: [] };
function listed(task: TaskId, { under: { run }, plan, agents }: Work, order: readonly TaskStart[], canStart: boolean): Said {
  const planned = plan.tasks.get(task);
  const state = stateOfTask(run, task);
  const start = order.find((one) => one.task === task);
  const waits = start === undefined || planned === undefined ? null : noStartBeforeItsWaitsAreMet.decide({ ...start, kind: planned.kind });
  const { task: _, ...waitsFor } = waits ?? { task, ...NOTHING_WAITED_FOR };
  return {
    message: "task-listed",
    facts: {
      task, title: planned === undefined ? "" : titleOf(planned), kind: planned?.kind ?? "", step: planned?.step ?? 0, minutes: planned?.minutes ?? 0,
      // A review is read again each time it is owed, so one that was read stands among those to start.
      state: start !== undefined && state.is !== "pending" ? "read" : state.is, because: becauseOf(state), agents: agentsWith(task, agents),
      ...waitsFor, mayStart: canStart && start !== undefined && waits === null,
    },
  };
}
const becauseOf = (state: TaskState): string =>
  (state.is === "landed" ? state.landed.commit : state.is === "dropped" ? state.dropped.reason : state.is === "returned" ? state.returned.reason : "");
