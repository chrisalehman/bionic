// What the tools on tasks do. Each reads the run, its plan as it is in force and its agents, and lets the rules decide before anything is
// changed. What is changed is an entry of the run's record: the plan stays the person's.
import { consult } from "../../core/consult.ts";
import type { TaskId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import { noStartBeforeItsWaitsAreMet, noStartUnderAHalt } from "../../domain/admission/start-rules.ts";
import type { TaskStart } from "../../domain/admission/types.ts";
import { agentName, agentsHeld, isOpen } from "../../domain/agents/entries.ts";
import type { AgentEntry } from "../../domain/agents/types.ts";
import { commandOfATasksTestRun, noStartWhileAFullTestRunIsDue } from "../../domain/landing/full-test-runs.ts";
import { landingQueueOf } from "../../domain/landing/queue.ts";
import { dropFollowsTheApprovedPlan, namedTaskCanBeRead, namedTaskIsOfThePlan, noDropOfLandedTask, noDropOfTaskAtWork } from "../../domain/plan/drop-rules.ts";
import { titleOf } from "../../domain/plan/tasks.ts";
import type { Plan, PlanFault, Task } from "../../domain/plan/types.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import { runCanBeRead } from "../../domain/run/rules.ts";
import type { RunState, TaskState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { type Called, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { hasRunnerAt } from "../events/before-shell-command.ts";
import { faultOfGit } from "../git-answers.ts";
import { checkOfALanding, joinedBy, placeOfALanding } from "../landings.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { otherSessionsOf } from "../sessions.ts";
import { planUnderWay, worktreesOfRun } from "../step-facts.ts";

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });

// ---- what each of them goes by

interface Work {
  readonly under: RunUnderWay;
  /** The plan as it is in force, with what the principal chose since. */
  readonly document: WrittenDocument;
  /** Its tasks, without a row that is not understood. */
  readonly plan: Plan;
  readonly faults: readonly PlanFault[];
  /** The agents of the run, each once, whoever holds them. */
  readonly agents: readonly AgentEntry[];
}
async function workOf(run: RunState, { caller: { session }, store }: Called): Promise<Work> {
  const under = await runUnderWay(run, session, store);
  const [{ document, reading, plan }, others] = await Promise.all([planUnderWay(under), otherSessionsOf(session, store)]);
  return { under, document, plan, faults: reading.valid ? [] : reading.faults, agents: agentsHeld([under.session, ...others]).map(({ entry }) => entry).filter((entry) => entry.run === run.run) };
}
/** The rows that are not understood, by their ids as they are written. */
const rowsNotRead = (faults: readonly PlanFault[]): readonly string[] => [...new Set(faults.flatMap(({ in: at }) => (at.part === "task" ? [at.task] : [])))];
/** The agents that have a task and have not ended, by their names. */
const agentsWith = (task: TaskId, agents: readonly AgentEntry[]): readonly string[] => agents.filter((entry) => entry.task === task && isOpen(entry)).map(agentName);

const READ = [runCanBeRead] as const;
/** The run a call that only reads is about, which may be closed. */
async function workAskedAbout(called: Called): Promise<{ readonly work: Work } | { readonly answer: ToolAnswer }> {
  const asked = await runAskedAbout(called);
  if (!asked.ok) return { answer: asked.error };
  const { run, plan } = asked.value;
  return plan === null ? { answer: not(...consult(READ, { run: run.run, record: "read", plan: "absent" }, openedIn(READ, called), "never")) } : { work: await workOf(run, called) };
}

// ---- what keeps every task from starting

const HALT = [noStartUnderAHalt] as const;
const DUE = [noStartWhileAFullTestRunIsDue] as const;
const heldBy = ({ under: { run } }: Work, { runs }: BranchFollowed, called: Called): readonly Said[] =>
  [...consult(HALT, { halt: run.halt }, openedIn(HALT, called), "never"), ...consult(DUE, runs, openedIn(DUE, called), "never")];

// ---- drop

const DROPPED = [dropFollowsTheApprovedPlan, namedTaskIsOfThePlan, noDropOfLandedTask, noDropOfTaskAtWork] as const;

export async function dropTask({ given: { task, why }, ...called }: Called & { readonly given: { readonly task: TaskId; readonly why: string } }): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { under, plan, faults, agents } = await workOf(own.value.run, called);
  const { run } = under;
  const { is } = stateOfTask(run, task);
  // A row that is not understood is a row of the plan all the same.
  const tasks = new Map([...plan.tasks.keys(), ...rowsNotRead(faults)].map((id) => [id, null]));
  const refused = consult(DROPPED, { task, step: run.step, plan: { tasks }, hasLanded: is === "landed", agents: agentsWith(task, agents), waitsToLand: is === "ready" }, openedIn(DROPPED, called), "at-first-refusal");
  if (refused.length > 0) return not(...refused);

  const unkept = notKept(await addToRun(run.run, called.caller.session, { kind: "task-dropped", task, reason: why, direction: called.direction }, called, called.call));
  if (unkept !== null) return not({ message: "task-not-recorded", facts: { task, as: "dropped", why: unkept } });
  const worktrees = (await worktreesOfRun(under)).filter((one) => one.task === task).map(({ path }) => path);
  return { did: true, says: [{ message: "task-recorded-as-dropped", facts: { task, worktrees } }] };
}

// ---- show

const NAMED = [namedTaskIsOfThePlan, namedTaskCanBeRead] as const;

export async function showTask({ given: { task }, ...called }: Called & { readonly given: { readonly task: TaskId } }): Promise<ToolAnswer> {
  const asked = await workAskedAbout(called);
  if ("answer" in asked) return asked.answer;
  const { work } = asked;
  const { under, plan, faults } = work;
  const { run } = under;
  const tasks = new Map([...plan.tasks.keys(), ...rowsNotRead(faults), ...run.tasks.keys()].map((id) => [id, null]));
  const refused = consult(NAMED, { task, plan: { tasks }, faults }, openedIn(NAMED, called), "at-first-refusal");
  if (refused.length > 0) return not(...refused);

  const branch = run.closed === null ? await followedBranchOf(under, plan, work.agents) : null;
  const order = branch?.order ?? [];
  const held = branch === null || !order.some((one) => one.task === task) ? [] : heldBy(work, branch, called);
  const planned = plan.tasks.get(task);
  const worktrees = (await worktreesOfRun(under)).filter((one) => one.task === task);
  return {
    did: true,
    says: [
      listed(task, work, order, held.length === 0), ...held, ...(planned === undefined ? [] : [rowOf(planned)]),
      ...worktrees.map(({ path, branch: on, base, agentName: agent }): Said => ({ message: "worktree-of-task", facts: { path, branch: on, base, agent: agent ?? "" } })),
      ...(planned === undefined ? [] : [await testRunOf(planned, worktrees.at(-1)?.path ?? null, under)]), ...await checkOf(task, work),
    ],
  };
}
/** What a task is for. A cell that says there is nothing has a sign and no letter. */
const servedBy = ({ serves }: Task): readonly string[] => serves.filter((one) => /[A-Za-z0-9]/.test(one));
const rowOf = (task: Task): Said => ({ message: "task-in-plan", facts: { task: task.id, does: task.does, serves: servedBy(task), files: task.files.map(({ path }) => path), artifact: task.artifact ?? "" } });

/** The test run of a task is typed where its work is, and before it has a worktree in the main checkout. */
async function testRunOf({ id, files }: Task, worktree: string | null, { begun: { project }, configuration: { values } }: RunUnderWay): Promise<Said> {
  const folder = worktree ?? project;
  const { command, tests } = commandOfATasksTestRun.decide({
    files: files.map(({ path }) => path), named: values["test-files"] ?? null, testCommand: values["test-command"] ?? null, runsTheseAlone: await hasRunnerAt(folder),
  });
  return command === null ? { message: "task-has-no-test-run", facts: { task: id, tests } } : { message: "task-test-run", facts: { task: id, command, folder } };
}

/** The check of a landing that is prepared and has not ended, as the one who lands it is to type it. */
async function checkOf(task: TaskId, { under, plan: { header } }: Work): Promise<readonly Said[]> {
  const { run, begun: { project } } = under;
  const prepared = landingQueueOf(run).find((one) => one.task === task)?.prepared ?? null;
  const joins = prepared === null || run.closed !== null ? null : await joinedBy(project, prepared);
  if (prepared === null || joins === null) return [];
  const place = placeOfALanding(project, { base: prepared.base, joins });
  if (!place.ok) return [{ message: "landing-check-not-known", facts: { task, ...faultOfGit(place.error) } }];
  const { folder } = place.value;
  const check = await checkOfALanding({ ...under, header, joined: prepared, folder });
  return [check.ok ? { message: "landing-check-of-task", facts: { task, command: check.value.command ?? "", folder } } : { message: "landing-check-not-known", facts: { task, ...faultOfGit(check.error) } }];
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
  const told = landed === true ? all.filter((id) => stateOfTask(run, id).is === "landed") : all;
  if (landed === true && told.length === 0) return { did: true, says: [{ message: "no-task-landed", facts: { run: run.run } }] };

  // In a closed run nothing starts, so nothing waits.
  const branch = run.closed === null ? await followedBranchOf(work.under, plan, work.agents) : null;
  const held = branch === null ? [] : heldBy(work, branch, called);
  const order = branch?.order ?? [];
  const notRead = rowsNotRead(faults);
  return {
    did: true,
    says: [
      { message: "tasks-of-run", facts: { run: run.run, count: told.length, which: landed === true ? "landed" : "all" } },
      ...(ordered === true ? inOrder(told, run, order) : told).map((id) => listed(id, work, order, held.length === 0 && branch !== null)),
      ...(notRead.length === 0 ? [] : [{ message: "task-rows-not-understood", facts: { rows: notRead } } as const]), ...(landed === true ? [] : held),
    ],
  };
}

/** When a task was over. Null where it is not. */
const overAt = (state: TaskState): string | null => (state.is === "landed" ? state.landed.at : state.is === "dropped" ? state.dropped.at : null);
/** What is over comes first, as it ended, then what is at work, and then what has not started, as it is to start. */
function inOrder(tasks: readonly TaskId[], run: RunState, order: readonly TaskStart[]): readonly TaskId[] {
  const over = tasks.flatMap((id) => { const at = overAt(stateOfTask(run, id)); return at === null ? [] : [{ id, at }]; }).toSorted((one, other) => byBytes(one.at, other.at)).map(({ id }) => id);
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
