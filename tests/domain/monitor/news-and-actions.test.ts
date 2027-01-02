// What a session has to be told: for each rule on what stands a case it speaks on and one it lets pass, what the one function takes for
// news and what for an action, when each is due, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../../payload/ts/core/ids.ts";
import { digestOf, digestOfValue } from "../../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../../payload/ts/core/time.ts";
import { readBrief } from "../../../payload/ts/domain/agents/brief-reader.ts";
import type { AgentEntry, AgentState } from "../../../payload/ts/domain/agents/types.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { type Diagnosis, type NextForAReview, type Reading, reviewLoop } from "../../../payload/ts/domain/evidence/reviews.ts";
import type { HeadState } from "../../../payload/ts/domain/evidence/test-runs.ts";
import {
  actionIsToldAtAPrompt, actionStandsToBeAcknowledged, factsOf, type FoundMessage, movedAt, type NewsAndActions, newsAndActions, newsAndActionsRules, objectionGoesToATaskThatCanAnswerIt, type PlannedWork, promptIsToldWhatStands, type Seen, type SeenTask, turnEndsWithNothingDue,
} from "../../../payload/ts/domain/monitor/news-and-actions.ts";
import { rules } from "../../../payload/ts/domain/monitor/rules.ts";
import type { WeighedAction } from "../../../payload/ts/domain/monitor/turn-and-notice.ts";
import {
  addedTaskIsRegistered, agentOnNoListIsLookedAt, endedAgentOwesItsWork, endOfItsTime, failedTestRunIsMended, finishedAgentIsStopped, finishedTaskIsLanded, freePlacesAreTold, type GoalOfRun, goneAgentIsRecorded, intervalCanBeTaken,
  landedTaskIsTold, lateAgentIsAtWork, lateAgentIsLookedAt, lateAnswerIsTold, longestPass, mendedSince, mergedRunIsClosed, missedGoalIsPut, objectionToALandingIsAnswered, readyTaskIsStarted, type RefusedAction, refusedActionIsPut, restingRunGoesOn,
  returnedTaskIsMended, reviewIsTheOrchestrators, type SeenAgent, type SeenWorktree, startedTaskHasItsAgent, timeBetweenPasses, whatStandsRules,
} from "../../../payload/ts/domain/monitor/what-stands.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import type { Plan } from "../../../payload/ts/domain/plan/types.ts";
import type { RunState, TaskState } from "../../../payload/ts/domain/run/types.ts";
import { TASK_COLUMNS } from "../../../payload/ts/formats/documents/tasks-table.ts";
import { wordingOfRule } from "../../../payload/ts/messages/rule.ts";
import { wordings } from "../../../payload/ts/messages/rules/monitor.ts";
import { documentOf } from "../../formats/documents/reading.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();
const NO_DIAGNOSIS: readonly Diagnosis[] = [];
const namesOf = (of: readonly { readonly name: string }[]): readonly string[] => of.map(({ name }) => name);
const MINUTE = 60;
const HOUR = 3600;
const NOW = at(0);
/** The moment so many seconds before now. */
const ago = (seconds: number): Timestamp => at(-seconds);

const task = (name: string) => idOf("task", name);
const [T1, T2, T3] = [task("T1"), task("T2"), task("T3")];
const [A, B] = [idOf("commit", "a".repeat(40)), idOf("commit", "b".repeat(40))];
const TREE = idOf("worktree", "w1");
const RUN = idOf("run", "wave-7");

// ---- the agents and the tasks these cases are of

const WRITER = "bionic:implementor";
const READER = "bionic:critic";
interface AgentOf extends Partial<Omit<SeenAgent, "entry">> {
  readonly name?: string | null;
  readonly role?: string;
  readonly task?: typeof T1 | null;
  readonly state?: AgentState;
  readonly started?: number;
  readonly moreTime?: readonly (readonly [second: number, minutes: number | null])[];
}
const ENDED: AgentState = { is: "ended", at: ago(300) };
const STOPPED: AgentState = { is: "confirmed-stopped", at: ago(200) };
/** An agent that works on T1 since half an hour, with an hour for it. */
function agent({ name = "T1", role = WRITER, task: of = T1, state = { is: "working" }, started = 1800, moreTime = [], ...seen }: AgentOf = {}): SeenAgent {
  const agentCall = idOf("tool-call", "c1");
  const entry: AgentEntry = {
    at: ago(started), agentCall, name, role, run: RUN, task: of, worktree: TREE, brief: null, joined: null, state,
    moreTime: moreTime.map(([second, minutes]) => ({ at: ago(second), agentCall, minutes, reason: "more to do" })), moreFiles: [], takenOver: [],
  };
  return { entry, brief: readBrief("Expected duration: 60 min"), delivery: { is: "at-work", artifact: "record/T1.md", because: "missing" }, running: "alive", process: null, hasLanded: false, lastSign: ago(10), ...seen };
}
const OWED = { is: "owed", artifact: "record/T1.md", because: "missing" } as const;
const DELIVERED = { is: "delivered", artifact: "record/T1.md" } as const;

const started = (second = 1800, worktree: typeof TREE | null = TREE) => ({ at: ago(second), task: T1, worktree });
const WORKING: TaskState = { is: "working", started: started() };
const returnedOnce = (second: number): TaskState => ({ is: "returned", started: started(), returned: { at: ago(second), task: T1, reason: "the check is red", direction: null } });
const RETURNED = returnedOnce(400);
const LANDED: TaskState = { is: "landed", landed: { at: ago(500), task: T1, commit: A, how: "queue" } };
const READY: TaskState = { is: "ready", started: started(), ready: { at: ago(450), task: T1, commit: A }, place: 1, prepared: null };
const tree = (more: Partial<SeenWorktree> = {}): SeenWorktree => ({ head: A, isClean: true, ahead: 2, ...more });

// ---- an agent

describe("the time of an agent", () => {
  const end = (moreTime: NonNullable<AgentOf["moreTime"]>, brief = "Expected duration: 60 min") => endOfItsTime(agent({ moreTime, brief: readBrief(brief) }));
  test("is its brief's from its start, and begins again each time it was given more", () => {
    expect(end([])).toEqual({ at: at(1800), minutes: 60 });
    expect(end([[1000, null]])).toEqual({ at: at(2600), minutes: 60 });
    expect(end([[1000, 20], [500, null]])).toEqual({ at: at(700), minutes: 20 });
  });
  test("is none where neither gives one", () => {
    expect(end([], "")).toBeNull();
    expect(end([[1000, 5]], "")).toEqual({ at: ago(700), minutes: 5 });
  });
});

const late = (more: AgentOf = {}) => ({ agent: agent({ started: 3601, ...more }), now: NOW });
const LATE = { agent: "T1", minutes: 60 };
rule(lateAgentIsAtWork, wordings["late-agent-is-at-work"], [
  ["an agent past its time that shows work", late(), LATE, ["T1", "60 min", "leave it"]],
  ["one with no name, by the call that started it", late({ name: null }), { ...LATE, agent: "c1" }, ["c1"]],
  ["one of which nobody can say whether it runs", late({ running: "unknown" }), LATE, []],
], [
  ["one in its time to the second", late({ started: 3600 })],
  ["one that was given more time", late({ moreTime: [[1000, null]] })],
  ["one whose brief gives no time", late({ brief: readBrief("") })],
  ["one that shows no work", late({ delivery: OWED })],
  ["one whose entry is closed", late({ state: ENDED })],
]);
rule(lateAgentIsLookedAt, wordings["late-agent-is-looked-at"], [
  ["an agent past its time that shows no work", late({ delivery: OWED }), LATE, ["T1", "60 min", "message"]],
  ["one that has not answered a message", late({ delivery: { is: "waits-for-answer" } }), LATE, []],
], [
  ["one that shows work", late()],
  ["one that has delivered", late({ delivery: DELIVERED })],
  ["one in its time", late({ delivery: OWED, started: 60 })],
  ["one that runs no more, which is another matter", late({ delivery: OWED, running: "dead" })],
]);
rule(endedAgentOwesItsWork, wordings["ended-agent-owes-its-work"], [
  ["an agent that ended without its artifact", agent({ state: ENDED, delivery: OWED }), { agent: "T1", artifact: "record/T1.md" }, ["T1", "record/T1.md"]],
  ["one whose brief names none", agent({ state: ENDED, delivery: { ...OWED, artifact: null } }), { agent: "T1", artifact: "" }, ["T1", "what its brief asks for"]],
], [
  ["one that works", agent({ delivery: OWED })],
  ["one that was stopped", agent({ state: STOPPED, delivery: OWED })],
  ["one that delivered", agent({ state: ENDED, delivery: DELIVERED })],
  ["one whose task has landed", agent({ state: ENDED, delivery: OWED, hasLanded: true })],
  ["one of a role that changes no file", agent({ state: ENDED, delivery: OWED, role: READER })],
]);
rule(finishedAgentIsStopped, wordings["finished-agent-is-stopped"], [
  ["a writer whose task has landed", agent({ delivery: DELIVERED, hasLanded: true }), { agent: "T1", because: "landed" }, ["T1", "has landed"]],
  ["a reader that has delivered", agent({ delivery: DELIVERED, role: READER }), { agent: "T1", because: "read" }, ["T1"]],
], [
  ["a writer whose work is not landed", agent({ delivery: DELIVERED })],
  ["one that works", agent()],
  ["one that has a message to answer", agent({ delivery: { is: "waits-for-answer" }, hasLanded: true })],
  ["one whose entry is closed", agent({ delivery: DELIVERED, hasLanded: true, state: ENDED })],
  ["one that runs no more", agent({ delivery: DELIVERED, hasLanded: true, running: "dead" })],
]);
rule(goneAgentIsRecorded, wordings["gone-agent-is-recorded"], [
  ["an agent that runs no more", agent({ running: "dead" }), { agent: "T1", process: "" }, ["T1", "agent confirm-stopped"]],
  ["one whose process still lives", agent({ running: "dead", process: { words: "bun test", is: "alive" } }), { agent: "T1", process: "bun test" }, ["bun test"]],
], [
  ["one that runs", agent()],
  ["one of which nobody can say", agent({ running: "unknown" })],
  ["one that was recorded as stopped", agent({ running: "dead", state: STOPPED })],
]);
const stranger = { agent: "a-9", since: ago(90), running: "alive", couldBe: [] } as const;
rule(agentOnNoListIsLookedAt, wordings["agent-on-no-list-is-looked-at"], [
  ["an agent that runs and is on no list", stranger, { agent: "a-9", couldBe: [] }, ["a-9", "on no agent list"]],
  ["one that could be of two starts", { ...stranger, couldBe: ["T1", "T2"] }, { agent: "a-9", couldBe: ["T1", "T2"] }, ["T1, T2"]],
], [["one that has ended", { ...stranger, running: "dead" }], ["one of which nobody can say", { ...stranger, running: "unknown" }]]);

// ---- the tasks

const added = { task: T3, holds: [T1, T2], isAsked: false };
rule(addedTaskIsRegistered, wordings["added-task-is-registered"], [["a task of the plan that the run does not know and that others wait for", added, { task: "T3", holds: ["T1", "T2"] }, ["T3", "T1, T2", "task add"]]], [
  ["one nothing waits for", { ...added, holds: [] }], ["one whose change waits for the principal", { ...added, isAsked: true }],
]);
const start = { task: T1, by: "writing-agent" } as const;
rule(readyTaskIsStarted, wordings["ready-task-is-started"], [
  ["a task that may start and has no agent", { start, agents: [agent({ task: T2 })] }, start, ["T1", "task start"]],
  ["one whose agent was stopped", { start, agents: [agent({ state: STOPPED })] }, start, []],
  ["the merge, which the orchestrator does itself", { start: { task: T1, by: "orchestrator" }, agents: [] }, { task: "T1", by: "orchestrator" }, ["yourself"]],
], [["one whose agent is on its way", { start, agents: [agent({ state: { is: "starting" } })] }]]);

const begun = (state: TaskState, ...agents: readonly SeenAgent[]) => ({ task: T1, state, isOwn: false, agents });
rule(startedTaskHasItsAgent, wordings["started-task-has-its-agent"], [
  ["a started task no agent was started for", begun(WORKING, agent({ task: T2 })), { task: "T1", last: "" }, ["T1", "no agent was started", "task drop"]],
  ["one whose agent was stopped", begun(WORKING, agent({ state: STOPPED })), { task: "T1", last: "T1" }, ["is gone"]],
  ["one whose reader ended and left nothing", begun(WORKING, agent({ state: ENDED, role: READER, delivery: OWED })), { task: "T1", last: "T1" }, []],
], [
  ["one with an agent at work", begun(WORKING, agent())],
  ["one whose agent ended with its work done", begun(WORKING, agent({ state: ENDED, delivery: DELIVERED }))],
  ["one whose writer ended and owes its work", begun(WORKING, agent({ state: ENDED, delivery: OWED }))],
  ["one the orchestrator does itself", { ...begun(WORKING), isOwn: true }],
  ["one not started, and one that landed", begun({ is: "pending" })], ["one that landed", begun(LANDED)],
]);

const returned = (worktree: SeenWorktree | null, ...agents: readonly SeenAgent[]) => ({ task: T1, state: RETURNED, saidReady: A, worktree, agents });
rule(returnedTaskIsMended, wordings["returned-task-is-mended"], [
  ["a task that came back and whose agent can mend it", returned(tree(), agent()), { task: "T1", agent: "T1", reason: "the check is red" }, ["T1", "the check is red", "Send"]],
  ["one whose agent is gone", returned(tree(), agent({ state: STOPPED })), { task: "T1", agent: "", reason: "the check is red" }, ["Start an agent"]],
  ["one whose worktree cannot be asked", returned(null), { task: "T1", agent: "", reason: "the check is red" }, []],
], [
  ["one whose agent has committed since", returned(tree({ head: B }), agent())],
  ["one whose worktree is being changed", returned(tree({ isClean: false }), agent())],
  ["one that waits to land again", { ...returned(tree(), agent()), state: READY }],
]);

const done = (more: Partial<Parameters<typeof finishedTaskIsLanded.decide>[0]> = {}) => ({ task: T1, state: WORKING, worktree: tree(), isLeft: false, waits: [], agents: [agent({ state: ENDED, delivery: DELIVERED })], ...more });
const RECORD_TASK: TaskState = { is: "working", started: started(1800, null) };
const LATE_WAIT = { rule: "review-task-has-its-review", isComing: false };
rule(finishedTaskIsLanded, wordings["finished-task-is-landed"], [
  ["a task whose agent delivered and committed", done(), { task: "T1", agent: "T1", commit: A, waits: [] }, ["T1", "landing submit", "aaaaaaaaaaaa"]],
  ["one whose agent still runs", done({ agents: [agent({ delivery: DELIVERED })] }), { task: "T1", agent: "T1", commit: A, waits: [] }, []],
  ["one whose brief asks for no artifact", done({ agents: [agent({ delivery: { is: "waived", why: "told by message" } })] }), { task: "T1", agent: "T1", commit: A, waits: [] }, []],
  ["a record that nothing under way lands", done({ state: RECORD_TASK, worktree: null, waits: [{ rule: "b", isComing: true }, LATE_WAIT] }), { task: "T1", agent: "T1", commit: "", waits: ["review-task-has-its-review"] }, ["review-task-has-its-review"]],
  ["the orchestrator's own, once what it leaves is there", done({ state: RECORD_TASK, worktree: null, agents: [], isLeft: true }), { task: "T1", agent: "", commit: "", waits: [] }, ["your own"]],
], [
  ["one whose agent has not delivered", done({ agents: [agent({ delivery: OWED })] })],
  ["one that waits for what is on its way", done({ state: RECORD_TASK, worktree: null, waits: [{ ...LATE_WAIT, isComing: true }] })],
  ["a worktree with no commit of its own", done({ worktree: tree({ ahead: 0 }) })],
  ["a worktree that is not clean", done({ worktree: tree({ isClean: false }) })],
  ["a worktree that cannot be asked", done({ worktree: null })],
  ["one that waits to land", done({ state: READY })], ["one that came back", done({ state: RETURNED })],
  ["the orchestrator's own, before it is done", done({ state: RECORD_TASK, worktree: null, agents: [] })],
]);
rule(landedTaskIsTold, wordings["landed-task-is-told"], [
  ["a task that landed", { task: T1, state: LANDED, takenUpAt: ago(500) }, { task: "T1", commit: A }, ["T1", "aaaaaaaaaaaa", "task list"]],
], [["one that landed before the session took up the run", { task: T1, state: LANDED, takenUpAt: ago(499) }], ["one that waits to land", { task: T1, state: READY, takenUpAt: ago(HOUR) }]]);

// ---- a change that landed over an objection

const O1 = idOf("opinion", "o1");
const REASON = "The queue has two owners";
const objected = (givenTo: TaskId | null = null): RunState["landingObjections"][number] =>
  ({ at: ago(450), task: T1, commit: A, opinion: O1, givenTo: givenTo === null ? null : { at: ago(440), opinion: O1, task: givenTo, reason: "it is mended there" } });
const objecting = (kept: string | null = null, reason: string | null = REASON): RunState["opinions"][number] => ({
  asked: { at: ago(600), opinion: O1, question: "T1", documents: [] }, given: { at: ago(550), opinion: O1, result: "objects", reason, stands: null, file: null },
  kept: kept === null ? null : { at: ago(430), opinion: O1, reason: kept },
});
const DROPPED: TaskState = { is: "dropped", dropped: { at: ago(100), task: T2, reason: "no", direction: null } };
rule(objectionToALandingIsAnswered, wordings["objection-to-a-landing-is-answered"], [
  ["a change that landed over an objection nobody answered", { objection: objected(), opinion: objecting(), to: null }, { task: "T1", commit: A, reason: REASON, dropped: "" },
    ["T1", "aaaaaaaaaaaa", "two owners. Answer", "session acknowledge"]],
  ["one whose objection ends on its own stop", { objection: objected(), opinion: objecting(null, "Two owners?"), to: null }, { task: "T1", commit: A, reason: "Two owners?", dropped: "" }, ["Two owners? Answer"]],
  ["one that gave no reason", { objection: objected(), opinion: objecting(null, null), to: null }, { task: "T1", commit: A, reason: "", dropped: "" }, ["objects to it. Answer"]],
  ["one given to a task that was dropped", { objection: objected(T2), opinion: objecting(), to: DROPPED }, { task: "T1", commit: A, reason: REASON, dropped: "T2" }, ["T2, which was to answer it, was dropped"]],
], [
  ["one that is kept over the objection, with the reason", { objection: objected(), opinion: objecting("it has one"), to: null }],
  ["one given to a task nobody began yet", { objection: objected(T2), opinion: objecting(), to: { is: "pending" } }], ["one whose task landed", { objection: objected(T2), opinion: objecting(), to: LANDED }],
]);

const onTask = { for: "dependency", dependency: { on: "task", task: T3 }, tasks: [T3] } as const;
const onApproval = { for: "dependency", dependency: { on: "approval", name: "plan" }, tasks: [] } as const;
const waiting = (one: typeof T1, ...waits: PlannedWork["order"][number]["waits"]): PlannedWork["order"][number] => ({ task: one, place: 1, waits });
rule(freePlacesAreTold, wordings["free-places-are-told"], [
  ["free places while every task waits for another", { free: 2, startNow: [], writing: [waiting(T1, onTask), waiting(T2, onApproval)] }, { free: 2, waiting: ["T1"] }, ["2 more", "T1"]],
  ["the same while a reader may start", { free: 1, startNow: [{ task: T2, by: "read-only-agent" }], writing: [waiting(T1, onTask)] }, { free: 1, waiting: ["T1"] }, []],
], [
  ["no free place", { free: 0, startNow: [], writing: [waiting(T1, onTask)] }], ["no limit, where no place is counted", { free: null, startNow: [], writing: [waiting(T1, onTask)] }],
  ["a writer that may start", { free: 1, startNow: [start], writing: [waiting(T1, onTask)] }],
  ["tasks that wait for an approval alone", { free: 1, startNow: [], writing: [waiting(T1, onApproval)] }],
  ["a halted run", { free: 1, startNow: [], writing: [waiting(T1, onTask, { for: "halt" })] }],
  ["a test run that holds every start", { free: 1, startNow: [], writing: [waiting(T1, onTask, { for: "full-test-run" })] }],
]);

// ---- tests, reviews and goals

const FAILED: HeadState = { is: "failed", run: { commit: A, at: ago(600), passed: false } };
rule(failedTestRunIsMended, wordings["failed-test-run-is-mended"], [
  ["each test nothing mends", { state: FAILED, failed: ["a.test.ts", "b.test.ts"], mended: ["a.test.ts"] }, { commit: A, failed: ["b.test.ts"] }, ["aaaaaaaaaaaa", "b.test.ts"]],
  ["a run that names no test", { state: FAILED, failed: [], mended: [] }, { commit: A, failed: [] }, ["names no test"]],
], [
  ["a run whose every failure has its task", { state: FAILED, failed: ["a.test.ts"], mended: ["a.test.ts"] }], ["a run that names no test and has a task", { state: FAILED, failed: [], mended: ["a.test.ts"] }],
  ["a run that passed", { state: { ...FAILED, is: "passed" }, failed: [], mended: [] }], ["a head the principal releases over its failure", { state: { is: "released-over", commit: A }, failed: ["a.test.ts"], mended: [] }],
]);

describe(reviewIsTheOrchestrators.name, () => {
  tried.add(reviewIsTheOrchestrators.name);
  const ACTS = ["ask-the-principal", "record-the-reading", "decide-the-causes", "diagnose"] as const;
  const MAY_COME = ["make-fix-tasks", "have-it-read-again", "have-it-read"] as const;
  const COMES = ["wait-for-the-tasks", "wait-for-a-full-test-run", "wait-for-a-ruling"] as const;
  const answers = (all: readonly NextForAReview["next"][], isComing: boolean): readonly boolean[] => all.map((next) => reviewIsTheOrchestrators.decide({ next, isComing }));
  test("says yes to what only the orchestrator can do, whatever else goes on", () => expect([...answers(ACTS, false), ...answers(ACTS, true)]).toEqual(Array<boolean>(8).fill(true)));
  test("says yes to a reading or its fix tasks only while no reading is on its way", () => expect([...answers(MAY_COME, false), ...answers(MAY_COME, true)]).toEqual([true, true, true, false, false, false]));
  test("says no to what comes by itself", () => expect([...answers(COMES, false), ...answers(COMES, true)]).toEqual(Array<boolean>(6).fill(false)));
});

const goal: GoalOfRun = { goal: { theme: "speed", measure: "under 2 s" }, result: { is: "missed", at: ago(700) }, isPut: false };
rule(missedGoalIsPut, wordings["missed-goal-is-put"], [
  ["a goal that was missed", goal, { goal: "speed", measure: "under 2 s" }, ["speed", "under 2 s", "principal"]],
  ["one with no measure", { ...goal, goal: { theme: "speed", measure: null } }, { goal: "speed", measure: "" }, ["speed"]],
], [["one that was put to them", { ...goal, isPut: true }], ["one that was reached", { ...goal, result: { is: "reached", at: ago(1) } }], ["one nothing was measured of", { ...goal, result: null }]]);

// ---- the settings of the monitor

describe(timeBetweenPasses.name, () => {
  tried.add(timeBetweenPasses.name);
  test("is what the project sets where that can be taken, and else the usual time", () => {
    const of = (setting: "watch-interval" | "poker-interval") => [null, 30, 1200, 1201].map((seconds) => timeBetweenPasses.decide({ setting, seconds }));
    expect(of("watch-interval")).toEqual([300, 30, 1200, 300]);
    expect(of("poker-interval")).toEqual([1200, 30, 1200, 1201]);
  });
});
test("a pass has three times the time between two, and a quarter of an hour at least", () => {
  expect([1, 60, 300, 301, 1200].map(longestPass)).toEqual([900, 900, 900, 903, 3600]);
});
const interval = { setting: "watch-interval", seconds: 1201, at: ago(600) } as const;
rule(intervalCanBeTaken, wordings["interval-can-be-taken"], [
  ["one that is too long", interval, { setting: "watch-interval", seconds: 1201, atMost: 1200, usual: 300 }, ["watch-interval", "1201 s", "20 min", "5 min is used"]],
  ["one that is no span of time", { ...interval, seconds: null }, { setting: "watch-interval", seconds: 0, atMost: 1200, usual: 300 }, ["watch-interval", "no span of time"]],
  ["one of the setting that has no longest", { ...interval, setting: "poker-interval", seconds: null }, { setting: "poker-interval", seconds: 0, atMost: 0, usual: 1200 }, ["poker-interval", "no span of time", "20 min is used"]],
], [["the longest there may be", { ...interval, seconds: 1200 }], ["a longer one of the setting that has no longest", { ...interval, setting: "poker-interval" }]]);

// ---- the run as a whole

const KEY = { rules: ["no-force-push"], action: { kind: "shell-command", digest: digestOf("git push -f") }, facts: digestOf("x") };
const refusedOne: RefusedAction = { at: ago(800), rules: ["no-force-push"], key: KEY, action: null, said: [], agent: agent(), isPut: false };
const REFUSED = { agent: "T1", rules: ["no-force-push"], key: digestOfValue(KEY) };
rule(refusedActionIsPut, wordings["refused-action-is-put"], [["an agent's action that the principal may let through", refusedOne, REFUSED, ["T1", "no-force-push", "override request", REFUSED.key]]], [
  ["one the orchestrator tried itself", { ...refusedOne, agent: null }], ["one nobody can let through", { ...refusedOne, key: null }], ["one the principal was asked for", { ...refusedOne, isPut: true }],
  ["one of an agent that has ended", { ...refusedOne, agent: agent({ state: ENDED }) }],
]);
const lateAt = (...seconds: readonly number[]) => seconds.map((second) => ({ at: ago(second), event: "before-shell-command" }));
rule(lateAnswerIsTold, wordings["late-answer-is-told"], [["guardrails that answered late, with how often", lateAt(90, 50), { event: "before-shell-command", times: 2 }, ["before-shell-command", "twice"]]], [["none that did", []]]);
const merged = { run: RUN, closed: null, merged: A, atWork: [] };
const CLOSED: RunState["closed"] = { at: ago(5), how: "finished", reason: null };
rule(mergedRunIsClosed, wordings["merged-run-is-closed"], [["a run whose release was merged", merged, { run: "wave-7", commit: A }, ["wave-7", "run close-out"]]], [
  ["one whose release is not known to be", { ...merged, merged: null }], ["one with an agent at work", { ...merged, atWork: ["T1"] }], ["one that is closed", { ...merged, closed: CLOSED }],
]);
const resting = { step: 4, planIsApproved: true, isWritten: true, lacks: [], isMoving: false, isHeld: false, hasActions: false } as const;
rule(restingRunGoesOn, wordings["resting-run-goes-on"], [
  ["a run that could take its next step", resting, { step: 4, next: "advance", lacks: [] }, ["step 4", "run advance"]],
  ["one whose step lacks something", { ...resting, lacks: ["step-has-its-reviews"] }, { step: 4, next: "supply", lacks: ["step-has-its-reviews"] }, ["step-has-its-reviews"]],
  ["one whose document is written and not put", { ...resting, step: 2, planIsApproved: false }, { step: 2, next: "put", lacks: [] }, ["principal"]],
], [
  ["one where somebody is at work", { ...resting, isMoving: true }], ["one that waits for the principal", { ...resting, isHeld: true }], ["one with something else to do", { ...resting, hasActions: true }],
  ["one whose document is being written", { ...resting, step: 2, planIsApproved: false, isWritten: false }],
]);

// ---- the one function

const EMPTY: RunState = {
  run: RUN, begunAt: ago(9 * HOUR), orchestrator: null, takenUp: [], step: 4, settings: [],
  halt: null, instructions: [], instructionsTakenBack: [], standingRulings: [], allowances: [], approvals: [], permissions: [], permittedActions: [], overrides: [], waivers: [],
  replies: new Map(), decisions: new Map(), questions: [], tasks: new Map(),
  planChanges: [], evidence: [], walks: [], criterionTests: [], reviews: [], findings: [], resolutions: [], causeLinks: [], causeSentences: [], diagnoses: [], opinions: [], landingObjections: [],
  pendingActionsTold: [], pendingActionsAcknowledged: [], notifications: [], handoffs: [], unadmittedCommits: [], closeOutParts: [], closeOutCallsEnded: [], closed: null, notCounted: [],
};
/** A plan read from its own text: T1 and T2 write code, and T3 is a review. */
const PLAN: Plan = (() => {
  const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const row = (name: string, step: string, kind: string, files: string): string => line([name, step, kind, "dig", "-", "30m", "REQ-1", files, "none"]);
  const read = readPlan(documentOf([
    "---", "canonical_sdlc_version: 15", "rigor: double", "scale: wave", "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")),
    row("T1", "4", "build", "lib/a.ts"), row("T2", "4", "build", "lib/b.ts"), row("T3", "6", "review", "record/T3.md"), "",
  ].join("\n")));
  if (!read.valid) throw new Error(`no plan: ${Bun.inspect(read.faults)}`);
  return read.plan;
})();
describe("the failed tests that a task mends", () => {
  const ofRun: RunState["evidence"][number] = { at: ago(500), step: 4, name: "full-test-run", value: "2 failed", failed: ["lib/a.ts", "dig.test.ts"], commit: A, file: null };
  const failedThen: HeadState = { is: "failed", run: { commit: A, at: ago(500), passed: false } };
  const mended = (state: TaskState | null, does = "dig", head: HeadState = failedThen) =>
    mendedSince(head, { evidence: [ofRun], tasks: new Map(state === null ? [] : [[T1, state]]) }, [...PLAN.tasks.values()].map((one) => ({ ...one, does })));
  test("are those a task names in its words or its files", () => {
    expect(mended(null)).toEqual(["lib/a.ts"]);
    expect(mended(null, "mend dig.test.ts")).toEqual(["lib/a.ts", "dig.test.ts"]);
  });
  test("a task that was dropped or had landed before the run mends none, and one that landed after it does", () => {
    const landedAt = (second: number): TaskState => ({ is: "landed", landed: { at: ago(second), task: T1, commit: B, how: "queue" } });
    expect(mended({ is: "dropped", dropped: { at: ago(100), task: T1, reason: "no", direction: null } })).toEqual([]);
    expect([mended(landedAt(501)), mended(landedAt(499))]).toEqual([[], ["lib/a.ts"]]);
  });
  test("are none where the head has not failed", () => {
    expect(mended(null, "dig", { is: "passed", run: { commit: A, at: ago(500), passed: true } })).toEqual([]);
  });
});
const NOT_DUE = { due: { due: false, why: "later" }, timed: { is: "none" }, work: { atWork: [], ended: [] }, said: [], mended: [] } as const;
const DUE = { due: true, commit: B, command: "bun test", last: null, because: "landings", landed: 5 } as const;
const work = (more: Partial<PlannedWork> = {}): PlannedWork => ({
  plan: PLAN, order: [], startNow: [], added: [], free: 3, tasks: [], testRuns: NOT_DUE, reviews: [], goals: [], step: { planIsApproved: true, isWritten: true, lacks: [] }, ...more,
});
const seen = ({ run = {}, ...more }: Partial<Omit<Seen, "run">> & { readonly run?: Partial<RunState> } = {}): Seen => ({
  now: NOW, interval: 300, stated: [], reading: { run: RUN, record: "read", plan: "read" }, run: { ...EMPTY, ...run }, takenUpAt: ago(8 * HOUR), told: [], late: [], refused: [], questions: [],
  agents: [], onNoList: [], changed: null, merged: null, work: work(), ...more,
});
const taskSeen = (more: Partial<SeenTask> = {}): SeenTask => ({ task: T1, isOwn: false, saidReady: A, worktree: tree(), isLeft: false, waits: [], ...more });
const named = ({ news, actions }: NewsAndActions) => ({ news: news.map((one) => `${one.message.message} ${one.about}`), actions: actions.map((one) => `${one.message.message} ${one.about}`) });
const told = (one: Seen) => named(newsAndActions(one));
const QUIET: Seen["agents"] = [agent({ name: "other", task: T2 })];

/** Each thing a pass can find: what has to be read for it, whether it is news, its subject and since when it stands. */
const FINDS: readonly (readonly [message: FoundMessage["message"], is: "news" | "actions", about: string, since: Timestamp, read: Parameters<typeof seen>[0]])[] = [
  ["run-can-be-read", "actions", "wave-7", EMPTY.begunAt, { reading: { run: RUN, record: "read", plan: "not-read" }, work: null }],
  ["late-answer-is-told", "actions", "before-shell-command", ago(50), { agents: QUIET, late: lateAt(90, 50) }],
  ["interval-can-be-taken", "actions", "watch-interval", ago(600), { agents: QUIET, stated: [interval] }],
  ["refused-action-is-put", "actions", REFUSED.key, ago(800), { agents: QUIET, refused: [refusedOne] }],
  ["agent-on-no-list-is-looked-at", "actions", "a-9", ago(90), { agents: QUIET, onNoList: [stranger] }],
  ["ended-agent-owes-its-work", "actions", "T1", ago(300), { agents: [agent({ state: ENDED, delivery: OWED })] }],
  ["gone-agent-is-recorded", "actions", "T1", ago(10), { agents: [agent({ running: "dead" })] }],
  ["late-agent-is-looked-at", "actions", "T1", ago(60), { agents: [agent({ started: HOUR + 60, delivery: OWED, lastSign: ago(900) })] }],
  ["late-agent-is-at-work", "news", "T1", ago(60), { agents: [agent({ started: HOUR + 60 })] }],
  ["finished-agent-is-stopped", "news", "T1", ago(10), { agents: [agent({ delivery: DELIVERED, hasLanded: true })] }],
  ["missed-goal-is-put", "actions", "speed", ago(700), { agents: QUIET, work: work({ goals: [goal] }) }],
  ["failed-test-run-is-mended", "actions", A, ago(600), { agents: QUIET, work: work({ testRuns: { ...NOT_DUE, said: [{ kind: "full-test-run", run: { commit: A, at: ago(600), passed: false }, failedBefore: false, since: [] }] } }) }],
  ["returned-task-is-mended", "actions", "T1", ago(400), { agents: QUIET, run: { tasks: new Map([[T1, RETURNED]]) }, work: work({ tasks: [taskSeen()] }) }],
  ["finished-task-is-landed", "actions", "T1", ago(290), { agents: [...QUIET, agent({ state: ENDED, delivery: DELIVERED, lastSign: ago(290) })], run: { tasks: new Map([[T1, WORKING]]) }, work: work({ tasks: [taskSeen()] }) }],
  ["started-task-has-its-agent", "actions", "T1", ago(1800), { agents: QUIET, run: { tasks: new Map([[T1, WORKING]]) }, work: work({ tasks: [taskSeen()] }) }],
  ["full-test-run-waits-for-work-under-way", "news", B, ago(1800), { agents: QUIET, work: work({ testRuns: { ...NOT_DUE, due: DUE, work: { atWork: ["T2"], ended: [] } } }) }],
  ["full-test-run-is-told", "actions", B, ago(1800), { agents: QUIET, work: work({ testRuns: { ...NOT_DUE, due: DUE } }) }],
  ["added-task-is-registered", "actions", "T3", ago(1800), { agents: QUIET, work: work({ added: [added] }) }],
  ["ready-task-is-started", "actions", "T1", ago(1800), { agents: QUIET, work: work({ startNow: [start] }) }],
  ["review-waits-on", "actions", "structure", ago(1800), { agents: QUIET, work: work({ reviews: [{ question: "structure", loop: reviewLoop({ question: "structure", links: [] }, NO_DIAGNOSIS, 0), unrecorded: null, causes: [], heldBy: null, fullTestRuns: true, state: { is: "not-read" }, isComing: false }] }) }],
  ["free-places-are-told", "news", "3: T1", EMPTY.begunAt, { agents: QUIET, work: work({ order: [waiting(T1, onTask), waiting(T3, onTask)] }) }],
  ["landed-task-is-told", "news", "T1", ago(500), { agents: QUIET, run: { tasks: new Map([[T1, LANDED]]) } }],
  ["objection-to-a-landing-is-answered", "actions", "T1", ago(450), { agents: QUIET, takenUpAt: ago(5), run: { tasks: new Map([[T1, LANDED]]), opinions: [objecting()], landingObjections: [objected()] }, work: null }],
  ["session-has-the-plugin-as-it-is", "news", "hooks/hooks.json", ago(70), { questions: [{ question: idOf("open-question", "q1"), words: "Which?", at: ago(5), holds: [] }], changed: { files: ["hooks/hooks.json"], at: ago(70) } }],
  ["merged-run-is-closed", "actions", "wave-7", ago(40), { merged: { commit: A, at: ago(40) } }],
  ["resting-run-goes-on", "actions", "4", EMPTY.begunAt, {}],
];

describe("what stands", () => {
  test("is nothing in a run where somebody works and nothing is owed", () => expect(told(seen({ agents: QUIET }))).toEqual({ news: [], actions: [] }));
  test("is nothing at all in a closed run", () => {
    const all = { agents: [agent({ running: "dead" })], late: lateAt(5), work: work({ goals: [goal] }) };
    expect(told(seen(all)).actions).toEqual(["late-answer-is-told before-shell-command", "gone-agent-is-recorded T1", "missed-goal-is-put speed"]);
    expect(told(seen({ ...all, run: { closed: CLOSED } }))).toEqual({ news: [], actions: [] });
  });
  for (const [message, is, about, since, read] of FINDS) {
    test(`has ${message} among its ${is}, with its subject and since when`, () => {
      const given = newsAndActions(seen(read));
      expect(named(given)).toEqual({ news: [], actions: [], [is]: [`${message} ${about}`] });
      expect([...given.news.map((one) => one.at), ...given.actions.map((one) => one.since)]).toEqual([since]);
    });
  }
  test("owes the answer to an objection anew from the moment the task that was to give it was dropped", () => {
    const { actions } = newsAndActions(seen({ agents: QUIET, takenUpAt: ago(5), run: { tasks: new Map<TaskId, TaskState>([[T1, LANDED], [T2, DROPPED]]), opinions: [objecting()], landingObjections: [objected(T2)] }, work: null }));
    expect(actions.map(({ message, since }) => [message.message, since])).toEqual([["objection-to-a-landing-is-answered", ago(100)]]);
  });
  test("has a case for each thing a pass can find", () => {
    const own = namesOf(whatStandsRules.filter(({ says }) => says === "tell"));
    expect(FINDS.map(([name]): string => name).filter((name) => !own.includes(name))).toEqual(["run-can-be-read", "full-test-run-waits-for-work-under-way", "full-test-run-is-told", "review-waits-on", "session-has-the-plugin-as-it-is"]);
    expect(own.filter((name) => !FINDS.some(([one]) => one === name))).toEqual([]);
  });
  test("has words for each of them", () => {
    for (const [, , , , read] of FINDS) {
      const { news, actions } = newsAndActions(seen(read));
      for (const one of [...news, ...actions]) expect(wordingOfRule({ rule: one.message.message, facts: one.message.facts })).not.toMatch(/undefined|null|NaN|\[object/);
    }
  });
});

describe("what-is-news", () => {
  tried.add("what-is-news");
  const finished = [agent({ delivery: DELIVERED, hasLanded: true })];
  test("takes a finished agent for news, and for an action while a task waits for its place alone", () => {
    expect(told(seen({ agents: finished, work: work({ order: [waiting(T2, onTask)], free: 0 }) })).news).toEqual(["finished-agent-is-stopped T1"]);
    expect(told(seen({ agents: finished, work: work({ order: [waiting(T2)], free: 0 }) }))).toEqual({ news: [], actions: ["finished-agent-is-stopped T1"] });
    expect(told(seen({ agents: finished, work: work({ order: [waiting(T2)], startNow: [{ task: T2, by: "writing-agent" }] }) })).news).toEqual(["finished-agent-is-stopped T1"]);
  });
  test("takes a test run that waits for news, and for an action while it waits for what an ended agent left", () => {
    const held = (ended: readonly string[]) => told(seen({ agents: QUIET, work: work({ testRuns: { ...NOT_DUE, due: DUE, work: { atWork: ["T2"], ended } } }) }));
    expect(held([]).news).toEqual([`full-test-run-waits-for-work-under-way ${B}`]);
    expect(held(["T1"])).toEqual({ news: [], actions: [`full-test-run-waits-for-work-under-way ${B}`] });
  });
  test("tells what is news once, and again only when it comes about anew or is about something else", () => {
    const landed = (what: string, about: string, second: number) => told(seen({ agents: QUIET, run: { tasks: new Map([[T1, LANDED]]) }, told: [{ at: ago(second), what, about }] })).news;
    expect(landed("landed-task-is-told", "T1", 500)).toEqual([]);
    expect([landed("landed-task-is-told", "T1", 501), landed("landed-task-is-told", "T2", 5), landed("late-agent-is-at-work", "T1", 5)]).toEqual(Array(3).fill(["landed-task-is-told T1"]));
  });
  test("tells of changed files of the plugin only while no agent works, since a new start ends each", () => {
    const changed = { files: ["hooks/hooks.json"], at: ago(70) };
    expect(told(seen({ changed, agents: QUIET })).news).toEqual([]);
    expect(told(seen({ changed, agents: [agent({ state: STOPPED, hasLanded: true })] })).news).toEqual(["session-has-the-plugin-as-it-is hooks/hooks.json"]);
  });
});

describe("a run that rests", () => {
  const rests = (read: Parameters<typeof seen>[0]): boolean => told(seen(read)).actions.includes("resting-run-goes-on 4");
  test("is one where nothing moves, nothing is asked and nothing else is to be done; news alone does not move it", () => {
    expect(rests({})).toBe(true);
    expect(rests({ run: { tasks: new Map([[T1, LANDED]]) } })).toBe(true);
  });
  test("is none while an agent works, a task waits to land, a test run is under way, a halt stands or a question is open", () => {
    const question = { question: idOf("open-question", "q1"), words: "Which?", at: ago(5), holds: [] };
    const halt: RunState["halt"] = { at: ago(5), words: "stop", direction: { how: "permission-prompt", call: idOf("tool-call", "c") } };
    expect([
      rests({ agents: QUIET }), rests({ run: { tasks: new Map([[T1, READY]]) } }), rests({ work: work({ testRuns: { ...NOT_DUE, due: { due: false, why: "under-way" } } }) }),
      rests({ work: work({ testRuns: { ...NOT_DUE, timed: { is: "under-way", commit: A } } }) }), rests({ run: { halt } }), rests({ questions: [question] }),
      rests({ late: lateAt(5) }), rests({ merged: { commit: A, at: ago(5) } }), rests({ work: null }),
    ]).toEqual(Array<boolean>(9).fill(false));
  });
});

describe("when an action is due", () => {
  const ready = (run: Partial<RunState>, more: Parameters<typeof seen>[0] = {}) => newsAndActions(seen({ agents: [agent({ name: "other", task: T2, started: HOUR })], work: work({ startNow: [start] }), ...more, run })).actions;
  const tellings = (...seconds: readonly number[]) => ({ pendingActionsTold: seconds.map((second) => ({ at: ago(second), action: "ready-task-is-started", about: "T1" })) });
  test("is a minute after it came about, and a growing gap after each time a turn was told of it", () => {
    expect([ready({}), ready(tellings(1000)), ready(tellings(1000, 500))].map(([one]) => one?.due)).toEqual([ago(HOUR - MINUTE), ago(700), at(100)]);
  });
  test("is no earlier for what was told before the run moved", () => {
    const planChanges = [{ at: ago(900), digest: digestOf("plan"), reason: "a task more" }];
    expect(ready({ ...tellings(1000), planChanges }).map(({ since, due }) => [since, due])).toEqual([[ago(900), ago(840)]]);
  });
  test("is for later where an open question holds what it is about", () => {
    const question = (holds: readonly string[]) => [{ question: idOf("open-question", "q1"), words: "Which?", at: ago(5), holds }];
    expect([ready({}, { questions: question(["T1"]) }), ready({}, { questions: question(["T2"]) })].map(([one]) => one?.isHeld)).toEqual([true, false]);
  });
});

describe("the last change of a run", () => {
  const moment = (run: Partial<RunState>, agents: readonly SeenAgent[] = []) => movedAt({ ...EMPTY, ...run }, agents);
  const decision = (ruled: number | null) => {
    const name = idOf("decision", "D1");
    return new Map([[name, { at: ago(90), decision: name, question: "Which?", options: [], recommended: null, whole: null, isAsked: true, earlier: [], ruled: ruled === null ? null : { at: ago(ruled), decision: name, ruling: "the first", settled: null, direction: null } }]]);
  };
  test("is its beginning, or the latest of what was recorded of its plan, its tasks, its decisions and its agents", () => {
    const dropped: TaskState = { is: "dropped", dropped: { at: ago(33), task: T1, reason: "not needed", direction: null } };
    expect(moment({})).toBe(EMPTY.begunAt);
    expect([WORKING, READY, RETURNED, LANDED, dropped].map((state) => moment({ tasks: new Map([[T1, state]]) }))).toEqual([1800, 450, 400, 500, 33].map(ago));
    expect([moment({ decisions: decision(null) }), moment({ decisions: decision(20) })]).toEqual([ago(90), ago(20)]);
    expect([moment({}, [agent()]), moment({}, [agent({ state: ENDED })])]).toEqual([ago(1800), ago(300)]);
    expect(moment({ planChanges: [{ at: ago(8), digest: digestOf("p"), reason: "more" }], tasks: new Map([[T1, LANDED]]) })).toBe(ago(8));
  });
  test("is nothing that was told, sent or acknowledged", () => {
    expect(moment({
      pendingActionsTold: [{ at: ago(1), action: "a", about: "b" }], notifications: [{ at: ago(1), about: "b", failure: null }],
      pendingActionsAcknowledged: [{ at: ago(1), action: "a", about: "b", facts: digestOf("x"), reason: "seen" }],
    })).toBe(EMPTY.begunAt);
  });
});

// ---- what rests on a pending action

describe("an acknowledgement", () => {
  const gone = (more: AgentOf = {}) => ({ agents: [agent({ running: "dead", ...more })] });
  const [stands] = newsAndActions(seen(gone())).standing;
  if (stands === undefined) throw new Error("nothing stands");
  const acknowledged = (about = "T1", action = "gone-agent-is-recorded") => ({ pendingActionsAcknowledged: [{ at: ago(1), action, about, facts: factsOf(stands), reason: "I look at it later" }] });
  test("keeps an action down while its facts are the same, and no other", () => {
    expect(told(seen({ ...gone(), run: acknowledged() })).actions).toEqual([]);
    expect([told(seen({ ...gone(), run: acknowledged("T2") })), told(seen({ ...gone(), run: acknowledged("T1", "late-agent-is-looked-at") }))].map(({ actions }) => actions)).toEqual(Array(2).fill(["gone-agent-is-recorded T1"]));
  });
  test("holds no longer once one of them changes", () => {
    expect(told(seen({ ...gone({ process: { words: "bun test", is: "alive" } }), run: acknowledged() })).actions).toEqual(["gone-agent-is-recorded T1"]);
  });
  /** The same moment, with everything acknowledged that stood at it. */
  const allAcknowledged = (read: Seen): Seen => ({
    ...read, run: { ...read.run, pendingActionsAcknowledged: newsAndActions(read).standing.map((one) => ({ at: ago(1), action: one.message.message, about: one.about, facts: factsOf(one), reason: "I know of it" })) },
  });
  test("leaves nothing to do, so a run that only what is acknowledged kept from it is told to go on", () => {
    const late = seen({ late: lateAt(90, 50) });
    expect([told(late), told(allAcknowledged(late))].map(({ actions }) => actions)).toEqual([["late-answer-is-told before-shell-command"], ["resting-run-goes-on 4"]]);
    const merged = seen({ merged: { commit: A, at: ago(70) } });
    expect([told(merged), told(allAcknowledged(merged))].map(({ actions }) => actions)).toEqual([["merged-run-is-closed wave-7"], ["resting-run-goes-on 4"]]);
  });
  test("is not waited for where a setting of the monitor is not taken: the run is told to go on beside it", () => {
    expect(told(seen({ stated: [interval] })).actions).toEqual(["interval-can-be-taken watch-interval", "resting-run-goes-on 4"]);
  });
  test("of a run that was told to go on keeps that down too", () => expect(told(allAcknowledged(seen())).actions).toEqual([]));
  const standsIn = (read: Seen): readonly string[] => newsAndActions(read).standing.map(({ message, about }) => `${message.message} ${about}`);
  /** What stands at a moment where everything that stood at another is acknowledged. */
  const afterwards = (first: Parameters<typeof seen>[0], then: Parameters<typeof seen>[0]): readonly string[] => {
    const { run: { pendingActionsAcknowledged } } = allAcknowledged(seen(first));
    return standsIn(seen({ ...then, run: { ...then?.run, pendingActionsAcknowledged } }));
  };
  const returnedAt = (second: number): Partial<RunState> => ({ tasks: new Map([[T1, returnedOnce(second)]]) });
  const givenTime = (second: number, more: AgentOf = {}) => ({ agents: [agent({ started: 3 * HOUR, moreTime: [[second, 10]], lastSign: ago(900), ...more })] });
  const failedAt = (second: number, run: Partial<RunState> = {}) => {
    const of = { commit: A, at: ago(second), passed: false };
    return { agents: QUIET, run, work: work({ testRuns: { ...NOT_DUE, said: [{ kind: "full-test-run", run: of, failedBefore: false, since: [] }] } }) } as const;
  };
  const readAt = (second: number, run: Partial<RunState> = {}) => {
    const newest: Reading = { at: ago(second), question: "structure", commit: A, reviewer: null, file: "/p/T3.md", digest: digestOf("T3"), result: "flag", findings: [], causes: [], from: { written: "a", commit: A }, scope: "piece", criterionResults: [] };
    const loop = reviewLoop({ question: "structure", links: [{ is: "reading", reading: newest }] }, NO_DIAGNOSIS, 0);
    return { agents: QUIET, run, work: work({ reviews: [{ question: "structure", loop, unrecorded: null, causes: [], heldBy: null, fullTestRuns: true, state: { is: "not-read" }, isComing: false }] }) } as const;
  };
  const droppedAt = (second: number): Partial<RunState> => ({ tasks: new Map([[T2, { is: "dropped", dropped: { at: ago(second), task: T2, reason: "not needed", direction: null } }]]) });
  const delivered = (second: number) =>
    ({ agents: [...QUIET, agent({ state: ENDED, delivery: DELIVERED, lastSign: ago(second) })], run: { tasks: new Map([[T1, WORKING]]) }, work: work({ tasks: [taskSeen()] }) });
  const readyAgain = (second: number) => ({ agents: QUIET, run: { tasks: new Map([[T1, { is: "working", started: started(second) } as const]]) }, work: work({ startNow: [start] }) });
  test.each<readonly [what: string, action: string, first: Parameters<typeof seen>[0], again: Parameters<typeof seen>[0]]>([
    ["an agent that was given the same minutes again, shows no work and is late again", "late-agent-is-looked-at T1", givenTime(2000, { delivery: OWED }), givenTime(700, { delivery: OWED })],
    ["one that works and is late again after the same minutes", "late-agent-is-at-work T1", givenTime(2000), givenTime(700)],
    ["an agent that was seen again since it was gone, and is gone again", "gone-agent-is-recorded T1", { agents: [agent({ running: "dead", lastSign: ago(500) })] }, { agents: [agent({ running: "dead", lastSign: ago(50) })] }],
    ["an agent that was set to work again and has finished again", "finished-agent-is-stopped T1", { agents: [agent({ delivery: DELIVERED, hasLanded: true, lastSign: ago(500) })] }, { agents: [agent({ delivery: DELIVERED, hasLanded: true, lastSign: ago(50) })] }],
    ["the same commit, whose tests were run once more and failed the same", `failed-test-run-is-mended ${A}`, failedAt(600), failedAt(60)],
    ["a failure whose task was dropped since", `failed-test-run-is-mended ${A}`, failedAt(600), failedAt(600, droppedAt(50))],
    ["a goal that was measured once more and missed again", "missed-goal-is-put speed", { agents: QUIET, work: work({ goals: [goal] }) }, { agents: QUIET, work: work({ goals: [{ ...goal, result: { is: "missed", at: ago(70) } }] }) }],
    ["a review that was read once more and waits on the same", "review-waits-on structure", readAt(600), readAt(60)],
    ["a review one of whose fix tasks was dropped since", "review-waits-on structure", readAt(600), readAt(600, droppedAt(50))],
    ["a task that was begun since and may start once more", "ready-task-is-started T1", { agents: QUIET, work: work({ startNow: [start] }) }, readyAgain(40)],
    ["a task that lost one more agent of the same name", "started-task-has-its-agent T1",
      { agents: [...QUIET, agent({ state: STOPPED, lastSign: ago(200) })], run: { tasks: new Map([[T1, WORKING]]) }, work: work({ tasks: [taskSeen({ worktree: null })] }) },
      { agents: [...QUIET, agent({ state: STOPPED, lastSign: ago(20) })], run: { tasks: new Map([[T1, WORKING]]) }, work: work({ tasks: [taskSeen({ worktree: null })] }) }],
    ["the same action, refused once more", `refused-action-is-put ${REFUSED.key}`, { agents: QUIET, refused: [refusedOne] }, { agents: QUIET, refused: [{ ...refusedOne, at: ago(80) }] }],
    ["the same files of the plugin, changed once more", "session-has-the-plugin-as-it-is hooks/hooks.json", { changed: { files: ["hooks/hooks.json"], at: ago(70) } }, { changed: { files: ["hooks/hooks.json"], at: ago(7) } }],
    ["a setting that was written once more with the same span", "interval-can-be-taken watch-interval", { stated: [interval] }, { stated: [{ ...interval, at: ago(6) }] }],
    ["a run that moved since and cannot be read again", "run-can-be-read wave-7", { reading: { run: RUN, record: "read", plan: "not-read" }, work: null }, { reading: { run: RUN, record: "read", plan: "not-read" }, work: null, run: { tasks: new Map([[T1, LANDED]]) } }],
    ["a task that comes back a second time for the same reason", "returned-task-is-mended T1", { agents: QUIET, run: returnedAt(400), work: work({ tasks: [taskSeen()] }) }, { agents: QUIET, run: returnedAt(40), work: work({ tasks: [taskSeen()] }) }],
    ["an agent that was set to work again and ends again with the same work owed", "ended-agent-owes-its-work T1", { agents: [agent({ state: ENDED, delivery: OWED })] }, { agents: [agent({ state: { is: "ended", at: ago(30) }, delivery: OWED })] }],
    ["a run that moved since and rests at the same step", "resting-run-goes-on 4", {}, { run: { planChanges: [{ at: ago(8), digest: digestOf("p"), reason: "more" }] } }],
  ])("holds for the one time it was given for, and not for %s", (_, action, first, again) => {
    expect([standsIn(seen(first)), afterwards(first, first), afterwards(first, again)].map((all) => all.includes(action))).toEqual([true, false, true]);
  });
  test.each<readonly [what: string, action: string, first: Parameters<typeof seen>[0], later: Parameters<typeof seen>[0]]>([
    ["a late agent writes, since it is late by the same time still", "late-agent-is-looked-at T1", givenTime(2000, { delivery: OWED }), givenTime(2000, { delivery: OWED, lastSign: ago(5) })],
    ["an agent writes to its record once more, since its work is the same commit still", "finished-task-is-landed T1", delivered(290), delivered(5)],
    ["the run moves while the same commit waits for its full test run", `full-test-run-is-told ${B}`, { agents: QUIET, work: work({ testRuns: { ...NOT_DUE, due: DUE } }) }, { agents: QUIET, work: work({ testRuns: { ...NOT_DUE, due: DUE } }), run: droppedAt(5) }],
    ["the run moves while the same places are free", "free-places-are-told 3: T1", { agents: QUIET, work: work({ order: [waiting(T1, onTask)] }) }, { agents: QUIET, work: work({ order: [waiting(T1, onTask)] }), run: droppedAt(5) }],
  ])("holds while %s", (_, action, first, later) => {
    expect([standsIn(seen(first)), standsIn(seen(later)), afterwards(first, later)].map((all) => all.includes(action))).toEqual([true, true, false]);
  });
  test("keeps down each thing a pass can find for as long as nothing new is read, however late it is", () => {
    for (const [message, , about, , read] of FINDS) {
      const first = seen(read);
      const stood = `${message} ${about}`;
      expect([stood, standsIn(first).includes(stood), standsIn({ ...allAcknowledged(first), now: at(20) }).includes(stood)]).toEqual([stood, true, false]);
    }
  });
  test("is taken of news that was told already, for that still stands", () => {
    const done = seen({ agents: [agent({ delivery: DELIVERED, hasLanded: true })], told: [{ at: ago(1), what: "finished-agent-is-stopped", about: "T1" }] });
    const { news, standing } = newsAndActions(done);
    expect([news.length, standing.map(({ message, about }) => `${message.message} ${about}`)]).toEqual([0, ["finished-agent-is-stopped T1"]]);
  });
  test("keeps what is news down as well", () => {
    const landed = seen({ agents: QUIET, run: { tasks: new Map([[T1, LANDED]]) } });
    const [news] = newsAndActions(landed).standing;
    if (news === undefined) throw new Error("nothing is news");
    const pendingActionsAcknowledged = [{ at: ago(1), action: "landed-task-is-told", about: "T1", facts: factsOf(news), reason: "seen" }];
    expect(told({ ...landed, run: { ...landed.run, pendingActionsAcknowledged } }).news).toEqual([]);
  });
});
const STANDING = newsAndActions(seen({ agents: [agent({ running: "dead" }), agent({ name: "T2", running: "dead" })] })).actions;
rule(actionStandsToBeAcknowledged, wordings["action-stands-to-be-acknowledged"], [
  ["an action that does not stand", { action: "ready-task-is-started", about: "T1", standing: STANDING }, { action: "ready-task-is-started", about: "T1", others: [] }, ["ready-task-is-started", "session pending"]],
  ["one that stands about something else", { action: "gone-agent-is-recorded", about: "T9", standing: STANDING }, { action: "gone-agent-is-recorded", about: "T9", others: ["T1", "T2"] }, ["T9", "T1, T2"]],
], [["one that stands", { action: "gone-agent-is-recorded", about: "T2", standing: STANDING }]]);

const giving = (more: Partial<Parameters<typeof objectionGoesToATaskThatCanAnswerIt.decide>[0]> = {}) =>
  ({ action: "objection-to-a-landing-is-answered", about: "T1", task: T2, plan: PLAN, to: { is: "pending" }, objections: [objected()], ...more }) as const;
const landedOf = (second: number): TaskState => ({ is: "landed", landed: { at: ago(second), task: T2, commit: B, how: "queue" } });
rule(objectionGoesToATaskThatCanAnswerIt, wordings["objection-goes-to-a-task-that-can-answer-it"], [
  ["another action, which no task answers", giving({ action: "gone-agent-is-recorded" }), { action: "gone-agent-is-recorded", about: "T1", task: "T2", why: "no-objection" }, ["gone-agent-is-recorded", "takes no task"]],
  ["the task that landed itself", giving({ task: T1, to: LANDED }), { action: "objection-to-a-landing-is-answered", about: "T1", task: "T1", why: "itself" }, ["T1", "objects to"]],
  ["a plan nobody can read", giving({ plan: null }), { action: "objection-to-a-landing-is-answered", about: "T1", task: "T2", why: "plan-not-read" }, ["T2", "could not be read"]],
  ["a task the plan has not", giving({ task: task("T9") }), { action: "objection-to-a-landing-is-answered", about: "T1", task: "T9", why: "not-in-the-plan" }, ["T9", "the plan has no such task"]],
  ["one that was dropped", giving({ to: DROPPED }), { action: "objection-to-a-landing-is-answered", about: "T1", task: "T2", why: "dropped" }, ["T2", "dropped"]],
  ["one that landed before the change did, or in the same second", giving({ to: landedOf(450) }), { action: "objection-to-a-landing-is-answered", about: "T1", task: "T2", why: "landed-before" }, ["T2", "landed before"]],
], [["a task nobody began yet", giving()], ["one that landed since", giving({ to: landedOf(449) })]]);

const actionDue = (second: number, name = "ready-task-is-started", isHeld = false): WeighedAction<{ readonly message: string; readonly facts: { readonly task: string } }> =>
  ({ message: { message: name, facts: { task: "T1" } }, about: "T1", since: ago(second + MINUTE), due: ago(second), isHeld });
rule(turnEndsWithNothingDue, wordings["turn-ends-with-nothing-due"], [
  ["a turn that ends while actions are due, all of them at once", { now: NOW, actions: [actionDue(0), actionDue(5, "returned-task-is-mended"), actionDue(-1)], heldBefore: false },
    { actions: ["ready-task-is-started T1", "returned-task-is-mended T1"] }, ["ready-task-is-started T1", "returned-task-is-mended T1", "session acknowledge"]],
], [
  ["a turn that was held once", { now: NOW, actions: [actionDue(5)], heldBefore: true }], ["an action that is not due yet", { now: NOW, actions: [actionDue(-1)], heldBefore: false }],
  ["one that an open question holds", { now: NOW, actions: [actionDue(5, "ready-task-is-started", true)], heldBefore: false }],
  ["an agent that could be stopped", { now: NOW, actions: [actionDue(5, "finished-agent-is-stopped")], heldBefore: false }], ["nothing", { now: NOW, actions: [], heldBefore: false }],
]);

describe("the turn-end rules hold a turn while an action is due", () => {
  const readAt = (second: number, tellings: readonly number[]): Seen => seen({
    now: at(second), agents: QUIET, work: work({ startNow: [start] }), run: { pendingActionsTold: tellings.map((one) => ({ at: at(one), action: "ready-task-is-started", about: "T1" })) },
  });
  test("and no turn is held for ever: each is held once, and what it was told of is due again only after a growing gap", () => {
    const tellings: number[] = [];
    const holds: number[] = [];
    // A session that ends a turn every minute for eight hours and never does what it is told.
    for (let second = 0; second < 8 * HOUR; second += MINUTE) {
      for (const heldBefore of [false, true]) {
        const { actions } = newsAndActions(readAt(second, tellings));
        if (turnEndsWithNothingDue.consult({ now: at(second), actions, heldBefore }) === null) break;
        expect(heldBefore).toBe(false);
        holds.push(second);
        tellings.push(second);
      }
    }
    expect(holds).toEqual([0, 5, 15, 35, 75, 135, 195, 255, 315, 375, 435].map((minutes) => minutes * MINUTE));
  });
  test("and a turn whose hold could not be recorded ends all the same", () => {
    const { actions } = newsAndActions(readAt(0, []));
    expect([false, true].map((heldBefore) => turnEndsWithNothingDue.consult({ now: NOW, actions, heldBefore }) === null)).toEqual([false, true]);
  });
});

// ---- what a prompt is told

describe(actionIsToldAtAPrompt.name, () => {
  tried.add(actionIsToldAtAPrompt.name);
  const toldBefore = (...seconds: readonly number[]) => seconds.map((second): { readonly at: Timestamp; readonly action: string; readonly about: string } => ({ at: ago(second), action: "ready-task-is-started", about: "T1" }));
  const decide = (action: ReturnType<typeof actionDue>, told: ReturnType<typeof toldBefore> = []): boolean => actionIsToldAtAPrompt.decide({ now: NOW, action, told });
  test("an action that no turn was told of is told at once, also before an idle session would be started for it, and also where a question holds it", () => {
    expect([decide(actionDue(5)), decide(actionDue(-50)), decide(actionDue(5, "ready-task-is-started", true))]).toEqual([true, true, true]);
  });
  test("one that a turn was told of is told again from its next moment on, and not before", () => {
    expect([decide(actionDue(0), toldBefore(40)), decide(actionDue(-1), toldBefore(40))]).toEqual([true, false]);
  });
  test("one that a question holds is told once", () => expect(decide(actionDue(5, "ready-task-is-started", true), toldBefore(40))).toBe(false));
  test("what was told of the same subject before it came about, or of another, is no telling of it", () => {
    expect(decide(actionDue(-50), toldBefore(4000))).toBe(true);
    expect(decide(actionDue(-50), [{ at: ago(1), action: "ready-task-is-started", about: "T2" }])).toBe(true);
  });
});
rule(promptIsToldWhatStands, wordings["prompt-is-told-what-stands"], [
  ["what is to be done", { actions: 2, news: 0, left: 0 }, { actions: 2, news: 0, left: 0 }, ["not from the principal", "2 things are to be done", "session acknowledge"]],
  ["one thing that is to be done and news, with what did not fit", { actions: 1, news: 3, left: 4 }, { actions: 1, news: 3, left: 4 }, ["1 thing is to be done", "3 are news", "4 more", "session pending"]],
  ["news alone", { actions: 0, news: 1, left: 0 }, { actions: 0, news: 1, left: 0 }, ["1 is news"]],
], [["nothing", { actions: 0, news: 0, left: 0 }]]);
test("a prompt that is told only news is not told to do anything", () => expect(wordings["prompt-is-told-what-stands"]({ actions: 0, news: 2, left: 0 })).not.toMatch(/acknowledge|to be done|more/));

// ---- the places of the shell

describe("the places of the shell", () => {
  const LEFT: readonly string[] = ["hooks/watch-witness.sh", "hooks/watch.sh", "payload/scripts/lib/notify.sh"];
  const OF_PATROL: readonly number[] = [163, 201, 310, 311, 343, 922, 923, 928];
  const mine = placesOf("monitor").filter(({ file, line }) => !LEFT.includes(file) && (!file.endsWith("/patrol.sh") || OF_PATROL.includes(line)));
  test("that fall in this part are each carried by a rule, a reason or a difference", () => {
    expect(mine).toHaveLength(118);
    expect(faultsIn(mine, allRules)).toEqual([]);
  });
  test("are told of when nothing carries one", () => {
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn(mine.slice(0, 1).map((place) => ({ ...place, carriedBy })), allRules)).toHaveLength(1);
  });
  test("leave none of the module without an answer", () => expect(faultsIn(placesOf("monitor"), allRules)).toEqual([]));
  test("give each rule of this part a place, but for those that answer no place of 2.16.0", () => {
    const carriers = new Set(placesOf("monitor").map(({ carriedBy }) => carriedBy));
    const own = namesOf([...whatStandsRules, ...newsAndActionsRules]);
    expect(own.filter((name) => !carriers.has(name))).toEqual(["objection-to-a-landing-is-answered", "time-between-passes", "late-answer-is-told", "what-is-news", "objection-goes-to-a-task-that-can-answer-it", "action-is-told-at-a-prompt"]);
  });
});

test("every rule of this part has its cases, and is among the module's", () => {
  const own = namesOf([...whatStandsRules, ...newsAndActionsRules]);
  expect([...tried].toSorted()).toEqual(own.toSorted());
  expect(namesOf(rules).filter((name) => own.includes(name)).toSorted()).toEqual(own.toSorted());
});
