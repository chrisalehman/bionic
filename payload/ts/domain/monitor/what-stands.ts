// What the record, git and the agents show that the orchestrator should know of or must do something about: one rule for each such thing.
// Each is handed what was read and says whether the thing stands. When it is told is no question of theirs.
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, tells } from "../../core/rule.ts";
import { digestOfValue } from "../../core/text/digest.ts";
import { later, type Timestamp } from "../../core/time.ts";
import type { ConfigurationValues } from "../../formats/documents/configuration.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { TaskStart } from "../admission/types.ts";
import type { StartNow } from "../admission/who-starts.ts";
import { agentName, isOpen } from "../agents/entries.ts";
import { isReadOnly } from "../agents/roles.ts";
import { doneAgentsStandDown, noStopConfirmedWithItsProcess } from "../agents/stops.ts";
import type { AgentEntry, Brief, Delivery, Liveness } from "../agents/types.ts";
import type { NextForAReview } from "../evidence/reviews.ts";
import { failedTestsAt, type HeadState } from "../evidence/test-runs.ts";
import type { Goal, Step, Task } from "../plan/types.ts";
import { stateOfTask } from "../report/work.ts";
import type { EntryOf, LandingObjection, RunState, TaskState } from "../run/types.ts";

type Commit = Id<"commit">;
type OfTask = { readonly task: TaskId };

// ---- an agent, as a pass finds it

export interface SeenAgent {
  readonly entry: AgentEntry;
  readonly brief: Brief;
  readonly delivery: Delivery;
  /** Whether the harness shows it among the agents that run. */
  readonly running: Liveness;
  /** The process its brief says it waits for. Null where the brief names none. */
  readonly process: Parameters<typeof noStopConfirmedWithItsProcess.decide>[0]["process"];
  /** Whether its task's work has landed. */
  readonly hasLanded: boolean;
  /** When it last wrote or was answered. */
  readonly lastSign: Timestamp;
}
const hasDelivered = ({ delivery }: SeenAgent): boolean => delivery.is === "delivered" || delivery.is === "waived";
/** Whether it still answers for its task: it works, or it ended and what it left or owes is asked of it. */
const answersForItsTask = ({ entry, delivery }: SeenAgent): boolean => isOpen(entry) || (entry.state.is === "ended" && (delivery.is !== "owed" || !isReadOnly(entry.role)));

/** When its time is over. It begins again each time the agent was given more. Null where its brief gives no time. */
export function endOfItsTime({ entry, brief }: Pick<SeenAgent, "entry" | "brief">): { readonly at: Timestamp; readonly minutes: number } | null {
  const minutes = entry.moreTime.findLast((more) => more.minutes !== null)?.minutes ?? brief.minutes;
  if (minutes === null) return null;
  const from = entry.moreTime.at(-1)?.at ?? entry.at;
  return { at: later(from, minutes * 60), minutes };
}
interface InTime {
  readonly agent: SeenAgent;
  readonly now: Timestamp;
}
type Late = { readonly agent: string; readonly minutes: number };
function lateness({ agent, now }: InTime): Late | null {
  const end = endOfItsTime(agent);
  return end === null || !isOpen(agent.entry) || agent.running === "dead" || end.at >= now ? null : { agent: agentName(agent.entry), minutes: end.minutes };
}

export const lateAgentIsAtWork = tells({
  name: "late-agent-is-at-work",
  decides: "An agent that is past the time of its brief and shows work is named, and is left alone.",
  appliesTo: "monitor",
  decide: (one: InTime): Late | null => (one.agent.delivery.is === "at-work" ? lateness(one) : null),
});
export const lateAgentIsLookedAt = tells({
  name: "late-agent-is-looked-at",
  decides: "An agent that is past the time of its brief, has not delivered and shows no work is looked at and sent a message.",
  appliesTo: "monitor",
  decide: (one: InTime): Late | null => (one.agent.delivery.is === "owed" || one.agent.delivery.is === "waits-for-answer" ? lateness(one) : null),
});

/** An agent that was stopped owes nothing more: the stop was the answer to what it owed. */
export const endedAgentOwesItsWork = tells({
  name: "ended-agent-owes-its-work",
  decides: "An agent that ended without what its brief asks for is sent to finish it, or is stopped. One of a role that changes no file owes none, nor does one that was stopped or whose task has landed.",
  appliesTo: "monitor",
  decide: ({ entry, delivery, hasLanded }: SeenAgent): { readonly agent: string; readonly artifact: string } | null =>
    (entry.state.is !== "ended" || delivery.is !== "owed" || hasLanded || isReadOnly(entry.role) ? null : { agent: agentName(entry), artifact: delivery.artifact ?? "" }),
});

type Finished = { readonly agent: string; readonly because: string };
export const finishedAgentIsStopped = tells({
  name: "finished-agent-is-stopped",
  decides: "An agent that may be stopped and whose entry is open is stopped, for it may hold a place until then. What it leaves on its branch keeps it until that has landed.",
  appliesTo: "monitor",
  decide: ({ entry, delivery, hasLanded, running }: SeenAgent): Finished | null => {
    if (!isOpen(entry) || running === "dead") return null;
    const found = doneAgentsStandDown.decide({ entry, delivery, hasLanded });
    return found.may === "stop" ? { agent: agentName(entry), because: found.because } : null;
  },
});

/** What cannot be seen is not taken for the end of an agent. */
export const goneAgentIsRecorded = tells({
  name: "gone-agent-is-recorded",
  decides: "An agent whose entry is open and that the harness shows no more is recorded as stopped. While the process it waited for lives, that process is ended first.",
  appliesTo: "monitor",
  decide: ({ entry, delivery, hasLanded, running, process }: SeenAgent): { readonly agent: string; readonly process: string } | null =>
    (!isOpen(entry) || running !== "dead" ? null : { agent: agentName(entry), process: noStopConfirmedWithItsProcess.decide({ given: agentName(entry), hasLanded, delivery, process })?.process ?? "" }),
});

/** An agent that runs in this session and is joined to no entry of any session's list. */
export interface AgentOnNoList {
  readonly agent: string;
  readonly since: Timestamp;
  readonly running: Liveness;
  /** The starts it could be of, where several waited as it began. */
  readonly couldBe: readonly string[];
}
export const agentOnNoListIsLookedAt = tells({
  name: "agent-on-no-list-is-looked-at",
  decides: "An agent that runs and is on no agent list, or that could be of several starts, is looked at. It is never stopped unseen: another session may have started it.",
  appliesTo: "monitor",
  decide: ({ agent, running, couldBe }: AgentOnNoList): { readonly agent: string; readonly couldBe: readonly string[] } | null => (running === "alive" ? { agent, couldBe } : null),
});

// ---- the tasks

/** The agents that are or were on one task. */
interface WithAgents {
  readonly agents: readonly SeenAgent[];
}
const on = (task: TaskId, agents: readonly SeenAgent[]): readonly SeenAgent[] => agents.filter(({ entry }) => entry.task === task);

/** A task that an edit of the plan added and that the run does not know. */
export interface AddedTask extends OfTask {
  /** The tasks that wait for it. */
  readonly holds: readonly TaskId[];
  /** The change of the plan waits for the principal's answer. */
  readonly isAsked: boolean;
}
export const addedTaskIsRegistered = tells({
  name: "added-task-is-registered",
  decides: "A task that was added to the plan and was not registered cannot start. Where others wait for it, it is registered or taken out of the plan, unless the principal is still to answer for the change.",
  appliesTo: "monitor",
  decide: ({ task, holds, isAsked }: AddedTask): { readonly task: string; readonly holds: readonly string[] } | null => (isAsked || holds.length === 0 ? null : { task, holds }),
});

export const readyTaskIsStarted = tells({
  name: "ready-task-is-started",
  decides: "A task that waits for nothing and has a place is started, unless its agent is on its way already.",
  appliesTo: "monitor",
  decide: ({ start: { task, by }, agents }: WithAgents & { readonly start: StartNow }): { readonly task: string; readonly by: StartNow["by"] } | null =>
    (on(task, agents).some(({ entry }) => isOpen(entry)) ? null : { task, by }),
});

interface StartedTask extends OfTask, WithAgents {
  readonly state: TaskState;
  /** The orchestrator does it itself. */
  readonly isOwn: boolean;
}
export const startedTaskHasItsAgent = tells({
  name: "started-task-has-its-agent",
  decides: "A task that was started and has no agent that answers for it gets one, or is dropped: until then it keeps its place and nobody does it.",
  appliesTo: "monitor",
  decide: ({ task, state, isOwn, agents }: StartedTask): { readonly task: string; readonly last: string } | null => {
    if (state.is !== "working" || isOwn) return null;
    const its = on(task, agents);
    const last = its.at(-1);
    return its.some(answersForItsTask) ? null : { task, last: last === undefined ? "" : agentName(last.entry) };
  },
});

/** The worktree of a task, as git has it. */
export interface SeenWorktree {
  readonly head: Commit;
  /** No tracked file in it is changed. */
  readonly isClean: boolean;
  /** How many commits it holds past the working branch. */
  readonly ahead: number;
}
interface ReturnedTask extends OfTask, WithAgents {
  readonly state: TaskState;
  /** The commit that was said ready last. */
  readonly saidReady: Commit | null;
  /** Null where it has none or git could not be asked, which is not taken for work that goes on. */
  readonly worktree: SeenWorktree | null;
}
export const returnedTaskIsMended = tells({
  name: "returned-task-is-mended",
  decides: "A task that came back from its landing is mended by its agent, or by a new one, which is told why. Once its worktree has moved on from the commit that came back, somebody is at it.",
  appliesTo: "monitor",
  decide: ({ task, state, saidReady, worktree, agents }: ReturnedTask): { readonly task: string; readonly agent: string; readonly reason: string } | null => {
    if (state.is !== "returned" || (worktree !== null && (worktree.head !== saidReady || !worktree.isClean))) return null;
    const agent = on(task, agents).findLast(({ entry }) => isOpen(entry));
    return { task, agent: agent === undefined ? "" : agentName(agent.entry), reason: state.returned.reason };
  },
});

/** A rule that refuses the landing of a task, and whether something under way will meet it. */
export interface LandingWait {
  readonly rule: string;
  readonly isComing: boolean;
}
interface DoneTask extends OfTask, WithAgents {
  readonly state: TaskState;
  readonly worktree: SeenWorktree | null;
  /** For a task the orchestrator does itself: what the task leaves is there. */
  readonly isLeft: boolean;
  readonly waits: readonly LandingWait[];
}
type NotLanded = { readonly task: string; readonly agent: string; readonly commit: string; readonly waits: readonly string[] };
export const finishedTaskIsLanded = tells({
  name: "finished-task-is-landed",
  decides: "A task whose work is done and was not said ready is brought to its landing: a clean worktree with commits past the working branch, or a record. What something under way will bring is waited for.",
  appliesTo: "monitor",
  decide: ({ task, state, worktree, isLeft, waits, agents }: DoneTask): NotLanded | null => {
    if (state.is !== "working" || (waits.length > 0 && waits.every(({ isComing }) => isComing))) return null;
    const agent = on(task, agents).findLast(hasDelivered);
    if (agent === undefined && !isLeft) return null;
    const isCommitted = worktree !== null && worktree.isClean && worktree.ahead > 0;
    if (state.started.worktree !== null && !isCommitted) return null;
    return { task, agent: agent === undefined ? "" : agentName(agent.entry), commit: worktree?.head ?? "", waits: waits.filter(({ isComing }) => !isComing).map(({ rule }) => rule) };
  },
});

export const landedTaskIsTold = tells({
  name: "landed-task-is-told",
  decides: "A task that landed since the session took up the run is told once, so that the list of tasks Claude keeps agrees with the run.",
  appliesTo: "monitor",
  decide: ({ task, state, takenUpAt }: OfTask & { readonly state: TaskState; readonly takenUpAt: Timestamp }): { readonly task: string; readonly commit: string } | null =>
    (state.is === "landed" && state.landed.at >= takenUpAt ? { task, commit: state.landed.commit } : null),
});

interface ObjectedLanding {
  readonly objection: LandingObjection;
  readonly opinion: RunState["opinions"][number] | undefined;
  /** How the task stands that the objection was given to. Null where it was given to none. */
  readonly to: TaskState | null;
}
type Objected = { readonly task: string; readonly commit: string; readonly reason: string; readonly dropped: string };
export const objectionToALandingIsAnswered = tells({
  name: "objection-to-a-landing-is-answered",
  decides: "A change that landed though a second opinion objects to it is answered: a task mends it, or the reason is given why the objection does not hold. A task that was dropped mends nothing.",
  appliesTo: "monitor",
  decide: ({ objection: { task, commit, givenTo }, opinion, to }: ObjectedLanding): Objected | null =>
    ((opinion !== undefined && opinion.kept !== null) || (to !== null && to.is !== "dropped") ? null : { task, commit, reason: opinion?.given?.reason ?? "", dropped: givenTo?.task ?? "" }),
});

interface Places {
  /** How many more agents that write may start. Null where nothing limits them. */
  readonly free: number | null;
  readonly startNow: readonly StartNow[];
  /** The tasks not yet started that take a place. */
  readonly writing: readonly TaskStart[];
}
const waitsOnWork = ({ waits }: TaskStart): boolean => waits.some((wait) => wait.for !== "dependency" || wait.dependency.on !== "approval");
const holdsEveryStart = ({ waits }: TaskStart): boolean => waits.some((wait) => wait.for === "halt" || wait.for === "full-test-run");
export const freePlacesAreTold = tells({
  name: "free-places-are-told",
  decides: "Where places for writing agents are free and every task that could take one waits for other work, the orchestrator is told, who may split or reorder the tasks.",
  appliesTo: "monitor",
  decide: ({ free, startNow, writing }: Places): { readonly free: number; readonly waiting: readonly string[] } | null => {
    const waiting = writing.filter(waitsOnWork).map(({ task }) => task);
    if (free === null || free < 1 || waiting.length === 0 || writing.some(holdsEveryStart)) return null;
    return startNow.some(({ by }) => by === "writing-agent") ? null : { free, waiting };
  },
});

// ---- tests, reviews and goals

interface FailedRun {
  readonly state: HeadState;
  /** The test files that failed in it, as the run names them. */
  readonly failed: readonly string[];
  /** Those that a task made since mends. A dropped task mends none. */
  readonly mended: readonly string[];
}
/** The tests of the full test run that failed last which a task names, in its words or its files. One that landed before that run did not mend them. */
export function mendedSince(state: HeadState, run: Pick<RunState, "tasks" | "evidence">, tasks: readonly Pick<Task, "id" | "does" | "files">[]): readonly string[] {
  if (state.is !== "failed") return [];
  const { commit, at } = state.run;
  const mends = tasks.filter(({ id }) => { const its = stateOfTask(run, id); return its.is !== "dropped" && !(its.is === "landed" && its.landed.at < at); });
  return failedTestsAt(commit, run).filter((test) => mends.some(({ does, files }) => does.includes(test) || files.some(({ path }) => path === test)));
}
export const failedTestRunIsMended = tells({
  name: "failed-test-run-is-mended",
  decides: "Each test that failed in the last full test run gets a task that mends it. A run that names no test gets one task.",
  appliesTo: "monitor",
  decide: ({ state, failed, mended }: FailedRun): { readonly commit: string; readonly failed: readonly string[] } | null => {
    if (state.is !== "failed") return null;
    const open = failed.filter((test) => !mended.includes(test));
    return open.length > 0 || (failed.length === 0 && mended.length === 0) ? { commit: state.run.commit, failed: open } : null;
  },
});

const WAITS_BY_ITSELF: ReadonlySet<NextForAReview["next"]> = new Set<NextForAReview["next"]>(["wait-for-the-tasks", "wait-for-a-full-test-run", "wait-for-a-ruling"]);
const MAY_BE_UNDER_WAY: ReadonlySet<NextForAReview["next"]> = new Set<NextForAReview["next"]>(["have-it-read", "have-it-read-again", "make-fix-tasks"]);
export const reviewIsTheOrchestrators = chooses({
  name: "review-is-the-orchestrators",
  decides: "What a review waits on is for the orchestrator to do, unless it is a task, a full test run or a ruling that is to come, or a reading while an agent reads or may start.",
  appliesTo: "monitor",
  decide: ({ next, isComing }: Pick<NextForAReview, "next"> & { /** A review task is at work or may start now. */ readonly isComing: boolean }): boolean =>
    !WAITS_BY_ITSELF.has(next) && !(MAY_BE_UNDER_WAY.has(next) && isComing),
});

export interface GoalOfRun {
  readonly goal: Pick<Goal, "theme" | "measure">;
  /** What the record of its task says. Null where no such task has landed. */
  readonly result: { readonly is: "reached" | "missed"; readonly at: Timestamp } | null;
  /** Since that result it was put to the principal, or they ruled on it. */
  readonly isPut: boolean;
}
export const missedGoalIsPut = tells({
  name: "missed-goal-is-put",
  decides: "A goal of the plan that was missed is put to the principal: whether the target stays or the course changes is theirs to say.",
  appliesTo: "monitor",
  decide: ({ goal, result, isPut }: GoalOfRun): { readonly goal: string; readonly measure: string } | null => (result?.is === "missed" && !isPut ? { goal: goal.theme, measure: goal.measure ?? "" } : null),
});

// ---- the settings of the monitor

/** The seconds between two passes where the project sets none that can be taken, and the most it may set. Null where nothing limits it. */
const PASSES = { "watch-interval": { usual: 300, atMost: 1200 }, "poker-interval": { usual: 1200, atMost: null } } as const satisfies
  { readonly [Setting in keyof ConfigurationValues]?: { readonly usual: number; readonly atMost: number | null } };
/** A time between two passes, as the project's configuration sets it. Null where its words give no span of time. */
interface TimeSet {
  readonly setting: keyof typeof PASSES;
  readonly seconds: number | null;
}
export interface StatedInterval extends TimeSet {
  /** When the configuration was changed last. */
  readonly at: Timestamp;
}
function canBeTaken({ setting, seconds }: TimeSet): boolean {
  const { atMost } = PASSES[setting];
  return seconds !== null && (atMost === null || seconds <= atMost);
}
export const timeBetweenPasses = chooses({
  name: "time-between-passes",
  decides: "Two passes of the monitor are as far apart as the project sets, where that can be taken, and else 5 minutes. Two passes of an open session's own timer are 20 minutes apart where the project sets nothing that can be taken.",
  appliesTo: "monitor",
  decide: (set: TimeSet): number => (set.seconds !== null && canBeTaken(set) ? set.seconds : PASSES[set.setting].usual),
});
/** The seconds a pass may take at least before it is given up, also where the next would be due long before. */
const PASS_MAY_TAKE = 900;
/** The seconds after which a pass is given up. One that takes longer than the time between two holds the next one back, and three times that is no slow machine any more. */
export const longestPass = (interval: number): number => Math.max(3 * interval, PASS_MAY_TAKE);
/** With 0 seconds where its words give no span of time, and at most 0 where nothing limits it. */
type NotTaken = { readonly setting: TimeSet["setting"]; readonly seconds: number; readonly atMost: number; readonly usual: number };
export const intervalCanBeTaken = tells({
  name: "interval-can-be-taken",
  decides: "A time between two passes that the project sets and that is no span of time, or is above 20 minutes for the monitor, is not taken, and the orchestrator is told.",
  appliesTo: "monitor",
  decide: (set: TimeSet): NotTaken | null => (canBeTaken(set) ? null : { setting: set.setting, seconds: set.seconds ?? 0, atMost: PASSES[set.setting].atMost ?? 0, usual: PASSES[set.setting].usual }),
});

// ---- the run as a whole

/** An action of an agent that a guardrail refused and that only the principal can let through. */
export interface RefusedAction extends EntryOf<SessionEntry, "refused"> {
  /** Null where the orchestrator tried it itself: it was told as it was refused. */
  readonly agent: SeenAgent | null;
  /** The principal was asked for it, or has answered. */
  readonly isPut: boolean;
}
export const refusedActionIsPut = tells({
  name: "refused-action-is-put",
  decides: "An action an agent was refused, and that the principal may let through, is put to them while the agent is at work. Nobody else performs it.",
  appliesTo: "monitor",
  decide: ({ agent, rules, key, isPut }: RefusedAction): { readonly agent: string; readonly rules: readonly string[]; readonly key: string } | null =>
    (agent === null || key === null || isPut || !isOpen(agent.entry) ? null : { agent: agentName(agent.entry), rules, key: digestOfValue(key) }),
});

export const lateAnswerIsTold = tells({
  name: "late-answer-is-told",
  decides: "A guardrail that could not decide in its time refused for that alone. It is told until it is acknowledged, so that the principal hears of it.",
  appliesTo: "monitor",
  decide: (late: readonly EntryOf<SessionEntry, "answer-was-late">[]): { readonly event: string; readonly times: number } | null => {
    const last = late.at(-1);
    return last === undefined ? null : { event: last.event, times: late.length };
  },
});

interface MergedRun extends Pick<RunState, "run" | "closed"> {
  /** The commit that brought the release into its target branch. Null while none is known to. */
  readonly merged: Commit | null;
  /** The agents whose entries are open. */
  readonly atWork: readonly string[];
}
export const mergedRunIsClosed = tells({
  name: "merged-run-is-closed",
  decides: "A run whose release was merged is closed, once no agent of it is at work.",
  appliesTo: "monitor",
  decide: ({ run, closed, merged, atWork }: MergedRun): { readonly run: string; readonly commit: string } | null => (merged === null || closed !== null || atWork.length > 0 ? null : { run, commit: merged }),
});

interface RestingRun {
  readonly step: Step;
  readonly planIsApproved: boolean;
  /** Before the plan is approved: the document the step is for is written. */
  readonly isWritten: boolean;
  /** What the step lacks before the next may be taken, each by the rule that asks for it. */
  readonly lacks: readonly string[];
  /** An agent is at work, a task waits to land or a test run is under way. */
  readonly isMoving: boolean;
  /** It is halted, or waits for an answer of the principal's. */
  readonly isHeld: boolean;
  /** Something else is to be done. */
  readonly hasActions: boolean;
}
type Resting = { readonly step: number; readonly next: "supply" | "put" | "advance"; readonly lacks: readonly string[] };
export const restingRunGoesOn = tells({
  name: "resting-run-goes-on",
  decides: "Where nobody is at work, nothing waits to land, nothing is asked and nothing else is to be done, the orchestrator takes the run on: it supplies what the step lacks, puts the step to the principal, or takes the next.",
  appliesTo: "monitor",
  decide: ({ step, planIsApproved, isWritten, lacks, isMoving, isHeld, hasActions }: RestingRun): Resting | null => {
    if (isMoving || isHeld || hasActions || (!planIsApproved && !isWritten)) return null;
    return { step, next: lacks.length > 0 ? "supply" : planIsApproved ? "advance" : "put", lacks };
  },
});

export const whatStandsRules = [
  lateAgentIsAtWork, lateAgentIsLookedAt, endedAgentOwesItsWork, finishedAgentIsStopped, goneAgentIsRecorded, agentOnNoListIsLookedAt,
  addedTaskIsRegistered, readyTaskIsStarted, startedTaskHasItsAgent, returnedTaskIsMended, finishedTaskIsLanded, landedTaskIsTold, objectionToALandingIsAnswered, freePlacesAreTold,
  failedTestRunIsMended, reviewIsTheOrchestrators, missedGoalIsPut, timeBetweenPasses, intervalCanBeTaken,
  refusedActionIsPut, lateAnswerIsTold, mergedRunIsClosed, restingRunGoesOn,
] as const;
