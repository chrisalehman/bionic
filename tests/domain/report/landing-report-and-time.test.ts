// What the landings of a run came to, what was done by hand, where its time went and its scorecard: for each rule what it speaks on and
// what it lets pass, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { PLAN, RELEASE } from "../../../payload/ts/domain/plan/steps.ts";
import { actionsByHand, actionsByHandAreTold, landingByHandIsTold, landingChecksAreTold, landingIsTold, landingReport, landingReportOf, landingsAreTold, landingTimesAreTold, spanOfTheActionsByHand } from "../../../payload/ts/domain/report/landings.ts";
import { figuresAreNotRecorded } from "../../../payload/ts/domain/report/not-recorded.ts";
import { approvedAt, type ReadRun, type RecordedRun, reportIsOfOneRun, runOfAReport, upToItsEnd } from "../../../payload/ts/domain/report/run-of-a-report.ts";
import { rules } from "../../../payload/ts/domain/report/rules.ts";
import { scorecardFigureIsTold, scorecardOfARun } from "../../../payload/ts/domain/report/scorecard.ts";
import {
  type AccountedRun, accountOfTheTime, actionsAskedForAreTold, decisionsAreTold, fullTestRunsAreTold, haltsAreTold, lateAnswersAreTold, lengthOfTheRunIsTold, questionsAnsweredAreTold, returnsAreTold,
  reviewToLastFixIsTold, timeOfTheAgentsIsTold, waitsForRoomAreTold, workAgainstThePlanIsTold,
} from "../../../payload/ts/domain/report/time.ts";
import type { LandingReport, TimeAccount } from "../../../payload/ts/domain/report/types.ts";
import type { AgentJoin } from "../../../payload/ts/formats/claims/agent-join.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import type { TestRunEntry } from "../../../payload/ts/formats/records/test-runs.ts";
import { wordings } from "../../../payload/ts/messages/rules/report.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

// ---- what the cases are made of

type Entry = RunEntry["entry"];
/** An entry of the run's record, so many minutes after it began, and the tool call that added it. */
type Line = readonly [minute: number, entry: Entry, call?: string];
const minute = (minutes: number) => at(minutes * 60);
const run = idOf("run", "payments");
const session = idOf("session", "s-1");
const HEAD = { core: { pid: 7, startedAt: at(0) }, session, call: null, override: null } as const;
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const commitOf = (letter: string) => idOf("commit", letter.repeat(40));
const [A, B, C, D, E] = [commitOf("a"), commitOf("b"), commitOf("c"), commitOf("d"), commitOf("e")];
type Commit = typeof A;
const APPROVED = idOf("digest", "1".repeat(64));
const taskOf = (name: string) => idOf("task", name);
const [T1, T2, T3, T4, T5] = [taskOf("T1"), taskOf("T2"), taskOf("T3"), taskOf("T4"), taskOf("T5")];
type Task = typeof T1;

/** What one session's record says of an agent, and the claim the agent made on its entry. */
interface StartedAgent {
  readonly call: ReturnType<typeof callOf>;
  readonly says: readonly SessionEntry[];
  readonly join: AgentJoin | null;
}
/** What was recorded beside the run's own record. */
interface Beside {
  readonly agents?: readonly StartedAgent[];
  readonly testRuns?: readonly (readonly TestRunEntry[])[];
  readonly sessions?: readonly SessionEntry[];
  /** When the session's shell first reported a failure. */
  readonly failureShown?: number;
  readonly now?: number;
}
const callOf = (name: string) => idOf("tool-call", name);
const inOrder = <One extends { readonly at: string }>(entries: readonly One[]): readonly One[] => entries.toSorted((a, b) => (a.at < b.at ? -1 : a.at > b.at ? 1 : 0));
const inSession = (minutes: number, entry: SessionEntry["entry"]): SessionEntry => ({ ...HEAD, at: minute(minutes), entry });
/** What is read of a run: its record, that of the one session that directs it, and that of the one worktree its tests were run in. */
function read(lines: readonly Line[], { agents = [], testRuns = [], sessions = [], failureShown = 0, now = 121 }: Beside): ReadRun {
  const entries: readonly RunEntry[] = lines.map(([minutes, entry, call]) => ({ ...HEAD, at: minute(minutes), call: call === undefined ? null : callOf(call), entry }));
  const begun = { at: at(0), core: HEAD.core, session, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false };
  const record = [inSession(failureShown, { kind: "failure-shown", shellCall: callOf("f"), exitLine: "Exit code 1" }), ...sessions, ...agents.flatMap(({ says }) => says)];
  return {
    run, begun, entries, replyUses: new Map(), sessions: [session], testRuns: new Map([[idOf("worktree", "tree-run"), inOrder(testRuns.flat())]]), now: minute(now),
    kept: { records: new Map([[session, inOrder(record)]]), joins: new Map(agents.flatMap(({ call, join }) => (join === null ? [] : [[call, join]]))), used: new Map() },
  };
}
const recordedBeside = (lines: readonly Line[], beside: Beside): RecordedRun => upToItsEnd(read(lines, beside));
const recorded = (...lines: readonly Line[]): RecordedRun => recordedBeside(lines, {});
const started = (task: Task, worktree: string | null = `tree-${task}`): Entry => ({ kind: "task-started", task, worktree: worktree === null ? null : idOf("worktree", worktree) });
const ready = (task: Task): Entry => ({ kind: "task-ready", task, commit: A });
const prepared = (task: Task, commit: Commit): Entry => ({ kind: "landing-prepared", task, commit, base: A, how: "queue" });
const landed = (task: Task, commit: Commit, how: "queue" | "by-hand" = "queue"): Entry => ({ kind: "landed", task, commit, how });
const returned = (task: Task, reason: string): Entry => ({ kind: "landing-returned", task, reason });
const dropped = (task: Task): Entry => ({ kind: "task-dropped", task, reason: "not wanted", direction: null });
const approved = (of: string, early = false): Entry => ({ kind: "approval-given", of, documents: [], commit: null, early, direction: PROMPT });
const withdrawn = (of: string, early = false): Entry => ({ kind: "approval-withdrawn", of, early, direction: PROMPT });
const asked = (name: string): Entry => ({ kind: "open-question-asked", question: idOf("open-question", name), words: "which one?" });
const closed = (name: string, how: "answered" | "cause-gone" = "answered"): Entry => ({ kind: "open-question-closed", question: idOf("open-question", name), how });
const over = (how: "finished" | "abandoned" = "finished"): Entry => ({ kind: "run-closed", how, reason: null });
const halt: Entry = { kind: "halt-given", words: "stop", direction: PROMPT };
const haltEnded: Entry = { kind: "halt-ended", direction: PROMPT };
const byHand = (action: string): Entry => ({ kind: "manual-action", action, reason: "no tool does it" });

let calls = 0;
const END = { kind: "agent-entry-closed", how: "ended" } as const;
const AGAIN = { kind: "agent-entry-opened-again" } as const;
const MORE_TIME = { kind: "agent-time-extended", minutes: 30, reason: "slow" } as const;
const TAKEN_OVER = { kind: "agent-adopted", from: session, reason: null } as const;
/** What was recorded of an agent after its start, and at which minute. */
type Later = readonly [minute: number, entry: typeof END | typeof AGAIN | typeof MORE_TIME | typeof TAKEN_OVER];
/** An agent started at one minute. It joined at once, at another minute, or never. */
function agentOf(from: number, { task = T1, joined = from, of = run, then = [] }: { readonly task?: Task; readonly joined?: number | null; readonly of?: typeof run; readonly then?: readonly Later[] } = {}): StartedAgent {
  const name = `a${calls++}`;
  const call = callOf(`call-${name}`);
  return {
    call, join: joined === null ? null : { at: minute(joined), core: HEAD.core, session, agent: idOf("agent", name) },
    says: [
      inSession(from, { kind: "agent-started", agentCall: call, name, role: "bionic:implementor", run: of, task, worktree: null, brief: null }),
      ...then.map(([minutes, entry]) => inSession(minutes, { ...entry, agentCall: call })),
    ],
  };
}

const COMMAND = maskCommand({ raw: "tests/run.sh" });
const LANDING_CHECK = maskCommand({ raw: "tests/landing.sh" });
/** One run of a test command, from one minute to another, as the two events beside the shell call kept it. */
function testRun(from: number, to: number, on: Commit, as: "passed" | "failed" | null, command = COMMAND): readonly TestRunEntry[] {
  const entry = { core: HEAD.core, session, override: null, call: callOf(`run-${calls++}`) };
  const state = { commit: on, clean: true };
  return [
    { ...entry, at: minute(from), entry: { kind: "test-run-intended", command, configuration: APPROVED, state } },
    ...(as === null ? [] : [{ ...entry, at: minute(to), entry: { kind: "test-run-reported" as const, ran: command, state, report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" } } }]),
  ];
}

// ---- the run a report is of

describe("run-of-a-report", () => {
  tried.add("run-of-a-report");
  const [OLD, LAST, OPEN] = [idOf("run", "old"), idOf("run", "last"), idOf("run", "open")];
  const end = (minutes: number) => ({ at: minute(minutes), how: "finished", reason: null }) as const;
  const runs = [{ run: LAST, closed: end(90) }, { run: OLD, closed: end(10) }, { run: OPEN, closed: null }];
  test("is the one a reading found", () => expect(runOfAReport.decide({ of: { found: "one", run: OPEN }, runs })).toEqual({ found: "one", run: OPEN }));
  test("is the run closed last where a reading found none", () => expect(runOfAReport.decide({ of: { found: "none" }, runs })).toEqual({ found: "one", run: LAST }));
  test("is none of several, though one was closed", () => expect(runOfAReport.decide({ of: { found: "several", runs: [OPEN, LAST] }, runs })).toEqual({ found: "several", runs: [OPEN, LAST] }));
  test("is none where no run was closed", () => expect(runOfAReport.decide({ of: { found: "none" }, runs: [{ run: OPEN, closed: null }] })).toEqual({ found: "none" }));
});
rule(reportIsOfOneRun, wordings["report-is-of-one-run"],
  [
    ["a project with no run to report on", { found: "none" }, { why: "none", runs: [] }, ["no run", "Name"]],
    ["a project with several open runs", { found: "several", runs: [run, idOf("run", "bills")] }, { why: "several", runs: ["bills", "payments"] }, ["bills, payments", "Name"]],
  ],
  [["a run that was found", { found: "one", run }]]);

test("an entry that changed nothing counts in no report, and the others do in their order", () => {
  const all = recorded([1, landed(T1, B)], [2, closed("never-asked")], [3, landed(T2, C)]);
  expect(all.entries.map(({ at: when }) => when)).toEqual([minute(1), minute(3)]);
});
describe("a run is reported up to its end", () => {
  const entriesOf = (...lines: readonly Line[]) => recorded(...lines).entries.map(({ entry }) => entry.kind);
  const OPENED_AGAIN: Entry = { kind: "run-opened-again" };
  test("with the entry that closed it as the last, also where others were added in the same second", () => {
    expect(entriesOf([1, landed(T1, B)], [5, over()], [5, landed(T2, C)], [6, halt])).toEqual(["landed", "run-closed"]);
    expect(recorded([5, over()], [6, halt]).state).toMatchObject({ halt: null, closed: { at: minute(5) } });
  });
  test("from its first end on where it was closed twice, and with no end where it was opened again", () => {
    expect(recorded([5, over("abandoned")], [9, over()])).toMatchObject({ until: minute(5), state: { closed: { how: "abandoned" } } });
    expect(recorded([5, over()], [6, OPENED_AGAIN], [7, halt])).toMatchObject({ until: minute(121), state: { closed: null, halt: { words: "stop" } } });
    expect(recorded([5, over()], [6, OPENED_AGAIN], [7, over()], [8, halt]).until).toBe(minute(7));
  });
  test("with the agents that worked for it and no other run's", () => {
    const agents = [agentOf(2), agentOf(3, { of: idOf("run", "bills") })];
    expect(recordedBeside([], { agents }).agents.map(({ agentCall }) => agentCall)).toEqual(agents.slice(0, 1).map(({ call }) => call));
  });
  test("with the test runs of every worktree in the order of their results", () => {
    const [first, last] = [testRun(1, 9, B, "passed"), testRun(2, 5, C, "passed")];
    const testRuns = new Map([[idOf("worktree", "one"), first], [idOf("worktree", "two"), last]]);
    expect(upToItsEnd({ ...read([], {}), testRuns }).testRuns.map((one) => one.run.worktree)).toEqual([idOf("worktree", "two"), idOf("worktree", "one")]);
  });
});
test("an approval counts from when it was first given, and from the next one where it was taken back", () => {
  const of = (...lines: readonly Line[]) => approvedAt(recorded(...lines), PLAN);
  expect(of([1, approved(PLAN)], [5, approved(PLAN)])).toBe(minute(1));
  expect(of([1, approved(PLAN)], [3, withdrawn(PLAN)], [5, approved(PLAN)])).toBe(minute(5));
  expect(of([1, approved(PLAN)], [2, approved(PLAN, true)], [3, withdrawn(PLAN, true)])).toBe(minute(1));
  expect(of([1, approved(PLAN, true)], [2, approved(RELEASE)])).toBeNull();
  expect(of([1, approved(PLAN)], [3, withdrawn(PLAN)])).toBeNull();
});

// ---- the landings

/** T1 lands after 6 minutes and T2 after 22, with one return; T3 lands by hand, T4 changes no file, and T5 came back and did not land. */
const STORY: readonly Line[] = [
  [1, approved(PLAN)], [2, started(T1)], [2, started(T2)], [3, started(T3)], [3, started(T4, null)], [4, started(T5)],
  [10, ready(T1)], [11, ready(T2)], [12, prepared(T1, B)], [16, landed(T1, B)],
  [17, prepared(T2, C)], [20, returned(T2, "a test failed")], [30, ready(T2)], [31, prepared(T2, D)], [33, landed(T2, D)],
  [40, landed(T3, E, "by-hand")], [41, landed(T4, E)], [42, ready(T5)], [43, returned(T5, "a conflict")],
];
const NO_CHECKS = { passed: 0, failed: 0, nothing: 0, passedAfterFailing: 0 };
const ofStory = (beside: Beside = {}, among: readonly Task[] | null = null) => landingReportOf({ run: recordedBeside(STORY, beside), among });
const minutesOf = (queued: number, checked: number, reworked: number) => ({ queued, checked, reworked });
const ONE: LandingReport = ofStory();

describe("landing-report", () => {
  tried.add("landing-report");
  test("gives the time from ready to landed of each that went through the queue, and counts the others", () => {
    expect(landingReport.decide({ run: recorded(...STORY), among: null })).toEqual({
      madeReady: 3, landed: 3, returned: 2, byHand: 1, medianMinutes: 14, threeQuartersMinutes: 18, slowest: { task: T2, minutes: 22 }, medianParts: minutesOf(4.5, 4.5, 5), checks: NO_CHECKS,
      tasks: [
        { task: T1, at: minute(16), how: "queue", minutes: 6, parts: minutesOf(2, 4, 0), returned: 0 },
        { task: T2, at: minute(33), how: "queue", minutes: 22, parts: minutesOf(7, 5, 10), returned: 1 },
        { task: T3, at: minute(40), how: "by-hand", minutes: null, parts: null, returned: 0 },
        { task: T4, at: minute(41), how: "no-files", minutes: null, parts: null, returned: 0 },
      ],
      returns: [{ task: T2, reason: "a test failed", reworkedSeconds: 600 }, { task: T5, reason: "a conflict", reworkedSeconds: null }],
    });
  });
  test("is of what landed before the run's end, and of the tasks it is asked about", () => {
    const upToT1 = STORY.filter(([minutes]) => minutes <= 16);
    expect(landingReportOf({ run: recorded(...upToT1, [16, over()], ...STORY.slice(upToT1.length)), among: null })).toMatchObject({ landed: 1, returned: 0, medianMinutes: 6, slowest: { task: T1 } });
    expect(ofStory({}, [T1, T3])).toMatchObject({ landed: 2, returned: 0, madeReady: 1, medianMinutes: 6 });
  });
  test("has no figure for a run in which nothing landed", () => {
    expect(landingReportOf({ run: recorded([1, started(T1)], [2, ready(T1)]), among: null })).toMatchObject({ madeReady: 1, landed: 0, medianMinutes: null, threeQuartersMinutes: null, slowest: null, medianParts: null });
  });
  const only = (...lines: readonly Line[]) => landingReportOf({ run: recorded(...lines), among: null }).tasks;
  test("counts the time again where a task was dropped and begun anew", () => {
    expect(only([1, started(T1)], [2, ready(T1)], [3, dropped(T1)], [50, started(T1)], [60, ready(T1)], [61, prepared(T1, B)], [65, landed(T1, B)])).toMatchObject([{ minutes: 5, parts: minutesOf(1, 4, 0) }]);
  });
  test("keeps a task that is said ready again where it stands, and counts one that is worked on again as rework", () => {
    expect(only([1, started(T1)], [2, ready(T1)], [3, prepared(T1, B)], [5, ready(T1)], [7, landed(T1, B)])).toMatchObject([{ how: "queue", parts: minutesOf(1, 4, 0) }]);
    expect(only([1, started(T1)], [2, ready(T1)], [4, started(T1)], [9, ready(T1)], [10, prepared(T1, B)], [11, landed(T1, B)])).toMatchObject([{ parts: minutesOf(3, 1, 5), returned: 0 }]);
  });
  test("takes the way of a landing from its entry alone, whatever was prepared for it and whatever was declared", () => {
    const before: readonly Line[] = [[1, started(T1)], [2, ready(T1)], [3, prepared(T1, B)]];
    expect(only(...before, [4, landed(T1, B, "by-hand")])).toMatchObject([{ how: "by-hand", minutes: null, parts: null }]);
    expect(only(...before, [4, landed(T1, B)], [4, byHand("land T1"), "declared"])).toMatchObject([{ how: "queue", minutes: 2, parts: minutesOf(1, 1, 0) }]);
  });
  test("gives no time to a landing of a task that was never said ready", () => {
    expect(only([1, started(T1)], [4, landed(T1, B)])).toMatchObject([{ how: "queue", minutes: null, parts: null }]);
  });
  test("takes a task that landed with nothing started for it for one that changes no file, since no other lands so", () => {
    expect(only([4, landed(T1, C)])).toMatchObject([{ how: "no-files", minutes: null }]);
  });
  test("counts what each run of tests showed on a commit while it waited to land, and no other run", () => {
    const testRuns = [
      testRun(12, 13, B, "failed", LANDING_CHECK), testRun(13, 15, B, "passed", LANDING_CHECK), testRun(18, 19, C, null, LANDING_CHECK), testRun(31, 32, D, "passed", LANDING_CHECK),
      testRun(17, 19, B, "passed"), testRun(12, 13, E, "failed"), testRun(5, 6, B, "failed"),
    ];
    expect(ofStory({ testRuns }).checks).toEqual({ passed: 2, failed: 1, nothing: 1, passedAfterFailing: 1 });
    expect(ofStory({ testRuns: [testRun(12, 13, B, "passed"), testRun(13, 15, B, "failed")] }).checks).toEqual({ passed: 1, failed: 1, nothing: 0, passedAfterFailing: 0 });
  });
  test("counts no run of tests begun after the run's end on a commit that still waited, and takes one whose result came after it for one that showed nothing", () => {
    const testRuns = [testRun(4, 5, B, "failed"), testRun(9, 11, B, "passed"), testRun(20, 21, B, "passed")];
    const checks = (...more: readonly Line[]) => landingReportOf({ run: recordedBeside([[1, started(T1)], [2, ready(T1)], [3, prepared(T1, B)], ...more], { testRuns }), among: null }).checks;
    expect(checks()).toEqual({ passed: 2, failed: 1, nothing: 0, passedAfterFailing: 1 });
    expect(checks([10, over("abandoned")])).toEqual({ passed: 0, failed: 1, nothing: 1, passedAfterFailing: 0 });
  });
});

rule(landingsAreTold, wordings["landings-are-told"],
  [
    ["how many landed, how many of them by hand, and how many came back", ONE, { landed: 3, byHand: 1, returned: 2 }, ["3 tasks landed", "1 of them by hand", "2 landings were sent back"]],
    ["returns where nothing landed", { ...ONE, landed: 0, byHand: 0, returned: 1 }, { landed: 0, byHand: 0, returned: 1 }, ["0 tasks landed", "1 landing was sent back"]],
  ],
  [["a run in which nothing landed or came back", { ...ONE, landed: 0, byHand: 0, returned: 0 }]]);
const TIMES = { median: 14, threeQuarters: 18, slowest: 22, slowestTask: "T2", queued: 4.5, checked: 4.5, reworked: 5 };
rule(landingTimesAreTold, wordings["landing-times-are-told"],
  [["how long the landings through the queue took, and in what", ONE, TIMES, ["14.0 min", "18.0 min", "22.0 min (T2)", "4.5 min", "5.0 min"]]],
  [["landings by hand alone", landingReportOf({ run: recorded([2, started(T3)], [9, landed(T3, E, "by-hand")]), among: null })]]);
rule(landingChecksAreTold, wordings["landing-checks-are-told"],
  [["what the tests of the landings showed", { ...ONE, checks: { passed: 5, failed: 2, nothing: 1, passedAfterFailing: 1 } }, { passed: 5, failed: 2, nothing: 1, passedAfterFailing: 1 }, ["5 passed", "2 failed", "1 showed nothing", "1 commit passed after"]]],
  [["landings for which no test was run", ONE]]);
const row = (number: number) => {
  const one = ONE.tasks[number];
  if (one === undefined) throw new Error("the story has no such landing");
  return one;
};
rule(landingIsTold, wordings["landing-is-told"],
  [["a landing through the queue", row(1), { task: "T2", at: minute(33), minutes: 22, queued: 7, checked: 5, reworked: 10, returned: 1 }, ["T2", "22.0 min", "7.0 min", "5.0 min", "10.0 min", "sent back 1 time"]]],
  [["a landing by hand", row(2)], ["a task that changed no file", row(3)]]);
rule(landingByHandIsTold, wordings["landing-by-hand-is-told"],
  [["a landing that did not go through the queue", row(2), { task: "T3", at: minute(40) }, ["T3", "by hand"]]],
  [["a landing through the queue", row(1)], ["a task that changed no file", row(3)]]);

// ---- what was done by hand

const ACTIONS: readonly Line[] = [
  [1, approved(PLAN)], [2, byHand("a tag was pushed")], [3, { kind: "waiver-given", of: "AC-1.1", commit: A, reason: "not now", direction: PROMPT }], [4, halt], [5, haltEnded],
  [6, { kind: "override-given", key: { rules: ["no-push"], action: { kind: "shell-command", digest: APPROVED }, facts: APPROVED }, commit: A, direction: PROMPT }], [7, started(T3)], [8, landed(T3, E, "by-hand")], [9, byHand("the port was freed")],
  [10, started(T1)], [11, ready(T1)], [12, prepared(T1, B)], [13, landed(T1, B)], [14, landed(T4, C)],
  [15, started(T2)], [16, ready(T2)], [17, prepared(T2, D)], [18, landed(T2, D, "by-hand"), "by-hand-T2"], [18, byHand("its agent is gone"), "by-hand-T2"],
];
const HELPED = agentOf(2, { then: [[6, MORE_TIME], [7, TAKEN_OVER]] });
const handed = (since: number | null, until: number | null) => actionsByHand.decide({ run: recordedBeside(ACTIONS, { agents: [HELPED] }), since: since === null ? null : minute(since), until: until === null ? null : minute(until) });
const ALL_ACTIONS = { landings: 2, overrides: 1, waivers: 1, halts: 1, moreTime: 1, takenOver: 1, others: ["a tag was pushed: no tool does it", "the port was freed: no tool does it"] };
test("span-of-the-actions-by-hand: counts from the approval of the plan only where neither end was named, and leaves the other end open where one was", () => {
  tried.add("span-of-the-actions-by-hand");
  const spanOf = (lines: readonly Line[], since: number | null, until: number | null) =>
    spanOfTheActionsByHand.decide({ run: recorded(...lines), since: since === null ? null : minute(since), until: until === null ? null : minute(until) });
  const LATER: Line = [10, approved(PLAN)];
  expect(spanOf([LATER], null, null)).toEqual({ since: minute(10), until: null, from: "approval", to: "now" });
  expect(spanOf([LATER, [40, over()]], null, null)).toEqual({ since: minute(10), until: null, from: "approval", to: "end" });
  expect(spanOf([], null, null)).toEqual({ since: null, until: null, from: "beginning", to: "now" });
  expect(spanOf([[10, approved(RELEASE)]], null, null)).toEqual({ since: null, until: null, from: "beginning", to: "now" });
  expect(spanOf([LATER], null, 30)).toEqual({ since: null, until: minute(30), from: "beginning", to: "named" });
  expect(spanOf([LATER], 20, null)).toEqual({ since: minute(20), until: null, from: "named", to: "now" });
  expect(spanOf([LATER], 5, 30)).toEqual({ since: minute(5), until: minute(30), from: "named", to: "named" });
});
describe("actions-by-hand", () => {
  tried.add("actions-by-hand");
  test("counts each kind over the whole run", () => expect(handed(null, null)).toEqual(ALL_ACTIONS));
  test("counts what came after a moment, and what came up to another", () => {
    expect(handed(6, null)).toEqual({ ...ALL_ACTIONS, overrides: 0, waivers: 0, halts: 0, moreTime: 0, others: ["the port was freed: no tool does it"] });
    expect(handed(2, 6)).toEqual({ ...ALL_ACTIONS, landings: 0, takenOver: 0, others: [] });
  });
  test("counts nothing that was done after the run's end, for an agent of it either", () => {
    const agents = [agentOf(2, { then: [[6, MORE_TIME], [7, TAKEN_OVER], [30, MORE_TIME], [31, TAKEN_OVER]] })];
    expect(actionsByHand.decide({ run: recordedBeside([...ACTIONS, [20, over()], [30, byHand("late")], [31, halt]], { agents }), since: null, until: null })).toEqual(ALL_ACTIONS);
  });
  const actionsOf = (...lines: readonly Line[]) => {
    const { landings, others } = actionsByHand.decide({ run: recorded([1, started(T1)], [2, ready(T1)], [3, prepared(T1, B)], ...lines), since: null, until: null });
    return { landings, others: others.length };
  };
  test("counts a landing by hand and the reason the same call left as one action", () => {
    expect(actionsOf([4, landed(T1, B, "by-hand"), "one"], [4, byHand("its agent is gone"), "one"])).toEqual({ landings: 1, others: 0 });
  });
  test("counts as an action of its own what another call declared, by whatever words, and leaves the landing its way", () => {
    expect(actionsOf([4, landed(T1, B), "one"], [5, byHand("land T1"), "two"])).toEqual({ landings: 0, others: 1 });
    expect(actionsOf([4, landed(T1, B, "by-hand"), "one"], [5, byHand("land T1"), "two"])).toEqual({ landings: 1, others: 1 });
    expect(actionsOf([4, landed(T1, B, "by-hand")], [5, byHand("land T1")])).toEqual({ landings: 1, others: 1 });
  });
  test("counts what was declared beside a landing that is none by hand, as where the task changes no file", () => {
    expect(actionsOf([4, landed(T1, B), "one"], [4, byHand("a port was freed"), "one"])).toEqual({ landings: 0, others: 1 });
    expect(actionsOf([4, landed(T4, B, "by-hand"), "one"], [4, byHand("its record was there"), "one"])).toEqual({ landings: 0, others: 1 });
  });
});
rule(actionsByHandAreTold, wordings["actions-by-hand-are-told"],
  [["what was done by hand", ALL_ACTIONS, { ...ALL_ACTIONS, total: 9 }, ["9 actions", "2 landings", "1 waiver", "a tag was pushed: no tool does it"]], ["the kinds there were and no other", { ...ALL_ACTIONS, landings: 2, overrides: 0, waivers: 0, halts: 0, moreTime: 0, takenOver: 0, others: [] }, { landings: 2, overrides: 0, waivers: 0, halts: 0, moreTime: 0, takenOver: 0, others: [], total: 2 }, ["2 actions", "2 landings"]]],
  [["a time in which nothing was", handed(20, null)]]);
test("actions-by-hand-are-told names no kind there was none of", () => {
  const said = wordings["actions-by-hand-are-told"]({ landings: 2, overrides: 0, waivers: 0, halts: 0, moreTime: 0, takenOver: 0, others: [], total: 2 });
  expect(said).toContain("landings");
  expect(said).not.toMatch(/waiver|halt|override/);
});

// ---- the time

const PLANNED = [{ id: T1, minutes: 20 }, { id: T2, minutes: 10 }, { id: T3, minutes: null }, { id: T5, minutes: 60 }] as const;
const NAMED = { command: COMMAND, configuration: APPROVED };
const accounted = (lines: readonly Line[], { planned = PLANNED, fullTestRun = NAMED, waitsForRoom = null, ...beside }: Beside & Partial<Pick<AccountedRun, "planned" | "fullTestRun" | "waitsForRoom">> = {}): TimeAccount =>
  accountOfTheTime.decide({ run: recordedBeside(lines, beside), planned, fullTestRun, waitsForRoom });
const PLAIN = accounted([]);
const APPROVAL: Line = [1, approved(PLAN)];

test("account-of-the-time: a run of which nothing was recorded has no figure", () => {
  tried.add("account-of-the-time");
  expect(PLAIN).toEqual({
    began: at(0), approved: null, until: minute(121), ended: null, agents: [], questions: null, waitingForRoom: null, halted: 0, halts: 0, madeReady: 0, returns: [], review: null, fullTestRuns: { passed: 0, failed: 0, seconds: 0 },
    landed: 0, tasks: { tasks: 0, seconds: 0, minutes: 0, planned: 0 }, decisions: { asRecommended: 0, otherwise: 0, byTheOrchestrator: 0 }, actionsTold: [], turnEnds: { all: 0, late: 0 },
  });
});
rule(lengthOfTheRunIsTold, wordings["length-of-the-run-is-told"],
  [
    ["how long an open run has taken since its plan was approved", accounted([APPROVAL]), { seconds: 7200, ended: "not-yet" }, ["2.0 h", "so far"]],
    ["the length of a finished one, whatever time it is now", accounted([APPROVAL, [61, over()]]), { seconds: 3600, ended: "finished" }, ["1.0 h", "was finished"]],
    ["the length of one that was given up", accounted([APPROVAL, [31, over("abandoned")]]), { seconds: 1800, ended: "abandoned" }, ["0.5 h", "given up"]],
    ["one that was opened again", accounted([APPROVAL, [61, over()], [70, { kind: "run-opened-again" }]]), { seconds: 7200, ended: "not-yet" }, ["so far"]],
  ],
  [["a run whose plan is not approved", accounted([[1, approved(PLAN, true)]])]]);
rule(returnsAreTold, wordings["returns-are-told"],
  [
    ["what came back, the commonest reason first, with the time until it was ready again",
      accounted([APPROVAL, ...[T1, T2, T3].flatMap((task, i): readonly Line[] => [[2, started(task)], [10, ready(task)], [20, returned(task, i === 0 ? "a conflict" : "a test failed")], [20 + 6 * (i + 1), ready(task)]])]),
      { returned: 3, reasons: ["a test failed", "a conflict"], times: ["2", "1"], seconds: ["1800", "360"], reworkedSeconds: 2160 }, ["3 landings were sent back", "a test failed (2, 0.5 h)", "a conflict (1, 0.1 h)", "0.6 h"]],
    ["that nothing came back, where something was ready", accounted([[2, started(T1)], [3, ready(T1)]]), { returned: 0, reasons: [], times: [], seconds: [], reworkedSeconds: 0 }, ["No landing was sent back"]],
  ],
  [["a run in which no task was ever ready", accounted([APPROVAL, [2, started(T1)]])]]);
const REVIEWED: Entry = { kind: "review-recorded", question: "evidence", commit: A, reviewer: null, file: "/shop/r.md", digest: APPROVED, result: "fail" };
const fix = (cause: number, task: Task): Entry => ({ kind: "cause-resolved", review: APPROVED, cause, resolution: "fix", reason: "it is wrong", task, direction: null });
/** A cause that is left as it is has no task. */
const deferred = (cause: number): Entry => ({ kind: "cause-resolved", review: APPROVED, cause, resolution: "defer", reason: "not now", task: null, direction: null });
const linked = (cause: number, task: Task): Entry => ({ kind: "cause-linked", review: APPROVED, cause, task });
rule(reviewToLastFixIsTold, wordings["review-to-last-fix-is-told"],
  [
    ["the time from the first review to the last landing of a task that mends a cause",
      accounted([[5, landed(T5, B)], [10, { ...REVIEWED }], [11, fix(1, T1)], [12, linked(2, T2)], [13, deferred(3)], [20, landed(T1, B)], [70, landed(T2, C)], [90, landed(T3, D)], [95, { ...REVIEWED }]]),
      { seconds: 3600, fixes: 2 }, ["1.0 h", "2 tasks"]],
    ["a review after which no such task has landed", accounted([[10, REVIEWED], [11, fix(1, T1)]]), { seconds: 0, fixes: 0 }, ["No task that mends"]],
    ["one whose fix is a task that landed before it", accounted([[5, landed(T1, B)], [10, REVIEWED], [11, fix(1, T1)]]), { seconds: 0, fixes: 0 }, ["No task that mends"]],
  ],
  [["a run without a review", accounted([[11, landed(T1, B)]])]]);
const wholeRuns = (...testRuns: readonly (readonly TestRunEntry[])[]) => accounted([], { testRuns });
rule(fullTestRunsAreTold, wordings["full-test-runs-are-told"],
  [["the runs of the whole test command and how long they took", wholeRuns(testRun(1, 11, A, "failed"), testRun(20, 35, B, "passed"), testRun(40, 50, B, "passed"), testRun(60, 99, B, null), testRun(60, 99, B, "passed", LANDING_CHECK)), { passed: 2, failed: 1, seconds: 2100 }, ["2 passed", "1 failed", "35 min"]]],
  [["a run without one that showed anything", wholeRuns(testRun(60, 99, B, null))], ["a project that has no command for all its tests", accounted([], { testRuns: [testRun(20, 35, B, "passed")], fullTestRun: null })]]);
rule(timeOfTheAgentsIsTold, wordings["time-of-the-agents-is-told"],
  [["the time of each agent, added up, where one that works counts to now", accounted([], { agents: [agentOf(2, { then: [[32, END]] }), agentOf(61)] }), { agents: 2, seconds: 5400 }, ["2 agents", "1.5 h"]],
    ["one that works on past the end of its run", accounted([[62, over()]], { agents: [agentOf(2, { then: [[90, END]] })] }), { agents: 1, seconds: 3600 }, ["1 agent ", "1.0 h"]]],
  [["a run without an agent", PLAIN], ["a start that no agent came of", accounted([], { agents: [agentOf(2, { joined: null })] })]]);
test("the account names each agent with its task and its time", () => {
  const one = agentOf(2, { task: T2, then: [[32, END]] });
  expect(accounted([], { agents: [one] }).agents).toEqual([{ agent: one.join?.agent ?? idOf("agent", "none"), task: T2, seconds: 1800 }]);
});
rule(waitsForRoomAreTold, wordings["waits-for-room-are-told"],
  [["the waits for room, added up", accounted([], { waitsForRoom: [{ task: T1, seconds: 1200 }, { task: T2, seconds: 600 }] }), { seconds: 1800 }, ["0.5 h"]], ["that no task waited", accounted([], { waitsForRoom: [] }), { seconds: 0 }, ["0.0 h"]]],
  [["a run whose waits are not known", PLAIN]]);
rule(haltsAreTold, wordings["halts-are-told"],
  [
    ["the time the work stood still", accounted([[10, halt], [12, halt], [20, haltEnded], [40, halt], [45, haltEnded]]), { halts: 2, seconds: 900 }, ["2 halts", "15 min"]],
    ["a halt that stands", accounted([[61, halt]]), { halts: 1, seconds: 3600 }, ["1 halt ", "60 min"]],
  ],
  [["a run that was not halted", PLAIN]]);
rule(workAgainstThePlanIsTold, wordings["work-against-the-plan-is-told"],
  [["the time at work of each landed task that the plan gives minutes", accounted(STORY), { landed: 4, tasks: 2, seconds: (14 + 31) * 60, minutes: 45, planned: 30 }, ["2 landed tasks", "45 min", "30 min", "1.50"]],
    ["one that the plan gives no time", accounted([[2, started(T1)], [12, landed(T1, B)]], { planned: [{ id: T1, minutes: 0 }] }), { landed: 1, tasks: 1, seconds: 600, minutes: 10, planned: 0 }, ["10 min", "0 min"]],
    ["the share from the exact time, where the whole minutes give another", accounted([[2, started(T1)], [12.3, landed(T1, B)]]), { landed: 1, tasks: 1, seconds: 618, minutes: 10, planned: 20 }, ["10 min", "20 min", "0.52"]],
    ["a landed task that has no minutes in the plan", accounted([[2, started(T3)], [9, landed(T3, B)]]), { landed: 1, tasks: 0, seconds: 0, minutes: 0, planned: 0 }, ["1 task landed", "for none of them is both known"]],
    ["one that has them and whose start nobody saw", accounted([[9, landed(T1, B)]]), { landed: 1, tasks: 0, seconds: 0, minutes: 0, planned: 0 }, ["1 task landed"]]],
  [["a run in which no task has landed", accounted([[2, started(T1)], [3, started(T3)]])]]);
const ASKED: readonly Line[] = [[0, asked("before")], APPROVAL, [2, closed("before")], [10, asked("one")], [20, asked("two")], [30, closed("one")], [40, closed("two")], [50, asked("gone")], [60, closed("gone", "cause-gone")], [70, asked("open")]];
rule(questionsAnsweredAreTold, wordings["questions-answered-are-told"],
  [["what the principal answered since the plan was approved, each with its own time", accounted(ASKED), { answered: 2, seconds: 2400 }, ["2 questions", "40 min"]]],
  [["a run with none", accounted([APPROVAL])], ["one whose plan is not approved", accounted(ASKED.filter((line) => line !== APPROVAL))]]);
const put = (name: string, recommended: string | null): Entry => ({ kind: "decision-put", decision: idOf("decision", name), question: "which?", options: ["a", "b"], recommended });
const ruled = (name: string, ruling: string, own = false): Entry => ({ kind: "decision-ruled", decision: idOf("decision", name), ruling, direction: own ? null : PROMPT });
rule(decisionsAreTold, wordings["decisions-are-told"],
  [["the decisions ruled since the plan was approved, by the answer",
    accounted([[0, put("D0", "a")], [0, ruled("D0", "a")], APPROVAL, [2, put("D1", "a")], [3, ruled("D1", "a")], [4, put("D2", "a")], [5, ruled("D2", "b")], [6, put("D3", null)], [7, ruled("D3", "a")], [8, put("D4", "a")], [9, ruled("D4", "a", true)], [10, put("D5", "a")]]),
    { ruled: 4, asRecommended: 1, otherwise: 2, byTheOrchestrator: 1 }, ["4 decisions", "1 as recommended", "2 another way", "1 by the orchestrator"]]],
  [["a run without one", accounted([APPROVAL, [2, put("D1", "a")]])], ["one whose plan is not approved", accounted([[2, put("D1", "a")], [3, ruled("D1", "a")]])]]);
const told = (action: string): Entry => ({ kind: "pending-action-told", action, about: "T1" });
rule(actionsAskedForAreTold, wordings["actions-asked-for-are-told"],
  [["what the orchestrator was asked for, the commonest first", accounted([[2, told("start-task")], [3, told("land-task")], [4, told("land-task")]]), { told: 3, actions: ["land-task", "start-task"], times: ["2", "1"] }, ["3 times", "land-task (2)", "start-task (1)"]]],
  [["a run without one", PLAIN]]);
const ends = (...entries: readonly SessionEntry[]) => accounted([[100, over()]], { sessions: entries });
rule(lateAnswersAreTold, wordings["late-answers-are-told"],
  [["the ends of turns whose checks ran out of time", ends(inSession(2, { kind: "turn-ended", turn: 1 }), inSession(3, { kind: "turn-ended", turn: 2 }), inSession(3, { kind: "answer-was-late", event: "turn-end" }), inSession(4, { kind: "answer-was-late", event: "prompt-submitted" })), { late: 1, ended: 2 }, ["1 of them", "2 turns"]],
    ["the ends since the run was begun and no others", ends(inSession(-5, { kind: "turn-ended", turn: 0 }), inSession(2, { kind: "turn-ended", turn: 1 })), { late: 0, ended: 1 }, ["1 turn "]],
    ["that none did", ends(inSession(2, { kind: "turn-ended", turn: 1 })), { late: 0, ended: 1 }, ["1 turn ", "0 of them"]]],
  [["a run in which no turn ended", ends()], ["turns after the run's end", ends(inSession(101, { kind: "turn-ended", turn: 9 }))]]);

test("the account of a closed run is the same at every later reading, whatever went on after its end", () => {
  const before: readonly Line[] = [...ASKED, [71, started(T1)], [72, started(T2)], [73, halt], [74, REVIEWED], [75, put("D1", "a")], [76, landed(T2, C)]];
  const WORKER = agentOf(5);
  const PASSED = testRun(20, 30, A, "passed");
  const closedRun = (now: number, after: readonly Line[] = [], agents: readonly StartedAgent[] = [], testRuns: readonly (readonly TestRunEntry[])[] = []) =>
    accounted([...before, [80, over()], ...after], { now, agents: [WORKER, ...agents], testRuns: [PASSED, ...testRuns] });
  const first = closedRun(81);
  expect(first).toMatchObject({ until: minute(80), halted: 420, questions: { put: 4, answered: 2, waitedSeconds: 2400, openSeconds: 3000 }, fullTestRuns: { passed: 1, failed: 0, seconds: 600 } });
  expect(closedRun(5000)).toEqual(first);
  const AFTER: readonly Line[] = [
    [90, closed("open")], [91, asked("late")], [92, landed(T1, B)], [93, ruled("D1", "a")], [94, told("start-task")], [95, REVIEWED], [96, haltEnded], [97, halt], [98, started(T3)], [99, ready(T3)], [100, returned(T3, "red")], [101, fix(1, T2)], [102, linked(2, T2)],
  ];
  for (const line of AFTER) expect(closedRun(5000, [line])).toEqual(first);
  // What came after the end is not taken for the first of its kind either.
  const bare = (...after: readonly Line[]) => accounted([APPROVAL, [2, started(T1)], [3, started(T2)], [80, over()], ...after], { now: 5000 });
  for (const line of AFTER) expect(bare(line)).toEqual(bare());
  expect(closedRun(5000, AFTER)).toEqual(first);
  expect(closedRun(5000, [], [agentOf(95)])).toEqual(first);
  expect(closedRun(5000, [], [agentOf(79, { joined: 81 })])).toEqual(first);
  expect(closedRun(5000, [], [], [testRun(70, 90, B, "passed"), testRun(85, 95, B, "failed")])).toEqual(first);
});
test("an agent that was opened again after the run's end counts as it stood at the end", () => {
  const timeOf = (...then: readonly Later[]) => accounted([[80, over()]], { agents: [agentOf(10, { then })] }).agents.map(({ seconds }) => seconds);
  expect(timeOf([20, END])).toEqual([600]);
  expect(timeOf([20, END], [90, AGAIN])).toEqual([600]);
  expect(timeOf([20, END], [90, AGAIN], [95, END])).toEqual([600]);
});
test("a run of all the tests that passed counts by a failure the session's shell had shown at the end, and by none it showed after", () => {
  const passedWith = (failureShown: number) => accounted([[80, over()]], { failureShown, testRuns: [testRun(20, 30, A, "passed")] }).fullTestRuns.passed;
  expect([40, 90].map(passedWith)).toEqual([1, 0]);
});
test("a decision the orchestrator ruled before the end is counted as it stood then, though the principal ruled it again after", () => {
  const lines: readonly Line[] = [APPROVAL, [2, put("D1", "a")], [3, ruled("D1", "b", true)], [80, over()]];
  const first = accounted(lines);
  expect(first.decisions).toEqual({ asRecommended: 0, otherwise: 0, byTheOrchestrator: 1 });
  expect(accounted([...lines, [90, ruled("D1", "a")]])).toEqual(first);
});
test("a run of all the tests that was begun before the run was is none of it", () => {
  const testRuns = [testRun(-30, -20, A, "passed"), testRun(-10, 5, A, "passed"), testRun(1, 2, A, "passed")];
  expect(accounted([], { testRuns }).fullTestRuns).toEqual({ passed: 1, failed: 0, seconds: 60 });
});

// ---- the scorecard

describe("scorecard-of-a-run", () => {
  tried.add("scorecard-of-a-run");
  const score = (lines: readonly Line[], agents: readonly StartedAgent[] = [], landings = ONE) =>
    Object.fromEntries(scorecardOfARun.decide({ run: recordedBeside(lines, { agents }), landings, account: accounted(lines) }).map(({ figure, measured }) => [figure, measured]));
  test("counts what the principal was asked, with the time two questions were open at once counted once", () => {
    expect(score(ASKED)).toEqual({ "answers-of-the-principal": 2, "agents-after-the-release": null, "slowest-landing": 22, "wait-for-the-principal": 40, "questions-put": 4, "questions-open": 30 + 10 + 51 });
  });
  test("has no figure of the principal's where the plan is not approved", () => {
    expect(score(ASKED.filter((line) => line !== APPROVAL), [], { ...ONE, slowest: null })).toEqual({ "answers-of-the-principal": null, "agents-after-the-release": null, "slowest-landing": null, "wait-for-the-principal": null, "questions-put": null, "questions-open": null });
  });
  test("holds the questions of a closed run to its end, so that one still open then reads the same at each later reading", () => {
    const lines: readonly Line[] = [...ASKED, [80, over()]];
    const readAt = (now: number) => scorecardOfARun.decide({ run: recordedBeside(lines, { now }), landings: ONE, account: accounted(lines, { now }) });
    expect(readAt(90)).toContainEqual({ figure: "questions-open", measured: 30 + 10 + 10, task: null, target: null });
    expect(readAt(5000)).toEqual(readAt(90));
  });
  const released = (...agents: readonly StartedAgent[]) => score([APPROVAL, [50, approved(RELEASE)]], agents)["agents-after-the-release"];
  test("counts the minutes from the yes to the release to the last start of an agent, a begun one as a whole", () => {
    expect(released(agentOf(20), agentOf(55), agentOf(52))).toBe(5);
    expect(released(agentOf(52.5))).toBe(3);
    expect(released(agentOf(20))).toBe(0);
    expect(released()).toBeNull();
  });
  test("counts no agent that was started after the run was closed", () => {
    expect(score([APPROVAL, [50, approved(RELEASE)], [60, over()]], [agentOf(55), agentOf(70)])["agents-after-the-release"]).toBe(5);
    expect(score([APPROVAL, [50, approved(RELEASE)], [60, over()]], [agentOf(70)])["agents-after-the-release"]).toBeNull();
  });
  test("takes no yes to the release that was given after the run was closed", () => {
    expect(score([APPROVAL, [60, over()], [70, approved(RELEASE)]], [agentOf(55)])["agents-after-the-release"]).toBeNull();
  });
  test("holds each figure to its target", () => {
    const targets = scorecardOfARun.decide({ run: recorded(APPROVAL), landings: ONE, account: accounted([APPROVAL]) }).map(({ figure, target }) => [figure, target]);
    expect(targets).toEqual([
      ["answers-of-the-principal", { bound: "at most", figure: 1, unit: "" }], ["agents-after-the-release", { bound: "at most", figure: 0, unit: "min" }], ["slowest-landing", { bound: "under", figure: 15, unit: "min" }],
      ["wait-for-the-principal", null], ["questions-put", null], ["questions-open", null],
    ]);
  });
});
const SLOWEST = { figure: "slowest-landing", measured: 22, task: T2, target: { bound: "under", figure: 15, unit: "min" } } as const;
rule(scorecardFigureIsTold, wordings["scorecard-figure-is-told"],
  [
    ["a figure that misses its target", SLOWEST, { figure: "slowest-landing", measured: 22, task: "T2", bound: "under", target: 15, met: "no" }, ["22 min", "T2", "under 15 min", "missed"]],
    ["one that is just not under it", { ...SLOWEST, measured: 15 }, { figure: "slowest-landing", measured: 15, task: "T2", bound: "under", target: 15, met: "no" }, ["missed"]],
    ["one that meets it", { figure: "answers-of-the-principal", measured: 1, task: null, target: { bound: "at most", figure: 1, unit: "" } }, { figure: "answers-of-the-principal", measured: 1, task: "", bound: "at most", target: 1, met: "yes" }, ["at most 1", "met"]],
    ["one with no target", { figure: "wait-for-the-principal", measured: 40, task: null, target: null }, { figure: "wait-for-the-principal", measured: 40, task: "", bound: "", target: 0, met: "no-target" }, ["40 min", "no target"]],
  ],
  [["a figure the record does not hold", { ...SLOWEST, measured: null }]]);

// The shell prints each of these by `printf`, which ends a value that is exactly halfway on an even figure.
test("hours, the share of the plan and the slowest landing are written as the shell writes them where they stand exactly halfway", () => {
  expect(wordings["length-of-the-run-is-told"]({ seconds: 2.25 * 3600, ended: "not-yet" })).toContain("2.2 h");
  expect(wordings["work-against-the-plan-is-told"]({ landed: 1, tasks: 1, seconds: 75, minutes: 1, planned: 10 })).toContain("which is 0.12 of it");
  expect(wordings["scorecard-figure-is-told"]({ figure: "slowest-landing", measured: 22.25, task: "T2", bound: "under", target: 15, met: "no" })).toContain("22.2 min");
});
rule(figuresAreNotRecorded, wordings["figures-are-not-recorded"],
  [["each figure that nothing was told of", { asked: ["returns-are-told", "halts-are-told", "slowest-landing"], told: ["returns-are-told"] }, { figures: ["halts-are-told", "slowest-landing"] }, ["the halts", "slowest landing"]]],
  [["a report that has all of them", { asked: ["returns-are-told"], told: ["returns-are-told"] }]]);

// ---- all of them

/** The rules of the other part of the module have their own test. */
const OWN = [runOfAReport, reportIsOfOneRun, figuresAreNotRecorded].length + 9 + 13 + 2;
test("every rule of this part has its cases", () => {
  expect(tried.size).toBe(OWN);
  const names = new Set(rules.map(({ name }) => String(name)));
  expect([...tried].filter((name) => !names.has(name))).toEqual([]);
});

describe("the places of the shell", () => {
  const LINES: readonly (readonly [file: string, lines: readonly number[]])[] = [
    ["hooks/poker/charter.sh", [118, 119, 125, 126, 129, 131, 133]], ["hooks/poker/line.sh", [249, 260, 329, 338, 396]], ["hooks/poker/plan.sh", [187]], ["hooks/poker/sitrep.sh", [2077, 2083, 2089, 2097]],
    ["hooks/session-poker.sh", [733, 734, 735, 739, 741, 742, 744, 745, 748, 749, 765, 767]],
  ];
  const own = placesOf("report").filter(({ file, line }) => LINES.some(([of, lines]) => of === file && lines.includes(line)));
  test("each of this part has what carries it", () => {
    expect(own).toHaveLength(LINES.flatMap(([, lines]) => lines).length);
    expect(faultsIn(own, allRules)).toEqual([]);
  });
  test("one that is carried by nothing, or by what is no rule, would be told", () => {
    const [place] = own;
    if (place === undefined) throw new Error("the list has no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
