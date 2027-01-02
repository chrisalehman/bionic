// The status report and the run's sheet of values: what each value is worked out from, by made runs with no file and no clock.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../../payload/ts/core/ids.ts";
import { startOrderOf } from "../../../payload/ts/domain/admission/start-order.ts";
import { sessionState } from "../../../payload/ts/domain/agents/session-state.ts";
import type { AgentEntry, SessionState } from "../../../payload/ts/domain/agents/types.ts";
import type { RecordedCause, StandingCause } from "../../../payload/ts/domain/evidence/reviews.ts";
import type { CriterionState } from "../../../payload/ts/domain/evidence/types.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { criteriaOf } from "../../../payload/ts/domain/plan/criteria.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import type { Goal, Plan } from "../../../payload/ts/domain/plan/types.ts";
import { endOf, forecastOf } from "../../../payload/ts/domain/report/forecast.ts";
import { type GoalSources, goalReadings, tasksOfOneFile, themeReadings, type ThemesToRead } from "../../../payload/ts/domain/report/goals.ts";
import type { TaskStart } from "../../../payload/ts/domain/admission/types.ts";
import { type AskedFor, heldQuestions } from "../../../payload/ts/domain/report/held.ts";
import { runSheet, type SheetFacts } from "../../../payload/ts/domain/report/sheet.ts";
import { type RunToReport, statusReport } from "../../../payload/ts/domain/report/status.ts";
import type { ExpectedEnd, Held, HeldQuestion, LandingReport, LongestLine, RunSheet, StatusReport, TimeAccount } from "../../../payload/ts/domain/report/types.ts";
import { atWorkAtOnce, hasLanded, shareOf, timeAtWork, timeTakenBy, workAdded, workDone } from "../../../payload/ts/domain/report/work.ts";
import { stateOf } from "../../../payload/ts/domain/run/state.ts";
import type { OpenQuestion, RunState } from "../../../payload/ts/domain/run/types.ts";
import type { QuestionWait, StepCondition } from "../../../payload/ts/domain/steps/types.ts";
import { TASK_COLUMNS } from "../../../payload/ts/formats/documents/tasks-table.ts";
import type { WrittenDocument } from "../../../payload/ts/formats/documents/written-document.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import { documentOf } from "../../formats/documents/reading.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";

// ---- the runs these cases are of

type Said = RunEntry["entry"];
const MINUTE = 60;
const OWN = idOf("session", "session-own");
const COMMIT = idOf("commit", "a".repeat(40));
const entryHead = { core: { pid: 1, startedAt: at(0) }, session: OWN, call: null, override: null };
/** An entry so many minutes after the run began. */
const after = (minutes: number, entry: Said): RunEntry => ({ ...entryHead, at: at(minutes * MINUTE), entry });
const [T1, T2, T3, T4] = [idOf("task", "T1"), idOf("task", "T2"), idOf("task", "T3"), idOf("task", "T4")];
const started = (task: TaskId): Said => ({ kind: "task-started", task, worktree: null });
const landed = (task: TaskId): Said => ({ kind: "landed", task, commit: COMMIT, how: "queue" });
const dropped = (task: TaskId): Said => ({ kind: "task-dropped", task, reason: "not needed", direction: null });

// ---- the time agents were at work

describe("the time a task was worked on", () => {
  test("goes from its first start to its landing, through a start again and a landing that came back", () => {
    const entries = [
      after(0, started(T1)), after(10, { kind: "task-ready", task: T1, commit: COMMIT }), after(12, { kind: "landing-returned", task: T1, reason: "red", direction: null }),
      after(20, started(T1)), after(50, landed(T1)),
    ];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 50 * MINUTE, since: null, landedAt: at(50 * MINUTE) });
  });
  test("stops when the task is dropped, and goes on when it is started again", () => {
    const entries = [after(0, started(T1)), after(10, dropped(T1)), after(40, started(T1)), after(45, landed(T1))];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 15 * MINUTE, since: null, landedAt: at(45 * MINUTE) });
  });
  test("ends with the first landing, whatever was written of the task after it", () => {
    const entries = [after(0, started(T1)), after(5, landed(T1)), after(9, started(T1)), after(30, landed(T1))];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 5 * MINUTE, since: null, landedAt: at(5 * MINUTE) });
  });
  test("is open for a task at work, and is not known of one that landed and was never started", () => {
    const times = timeAtWork([after(3, started(T1)), after(4, landed(T2)), after(5, dropped(T3))]);
    expect([...times]).toEqual([[T1, { began: at(3 * MINUTE), seconds: 0, since: at(3 * MINUTE), landedAt: null }]]);
  });
});

// ---- the plan and the run a value is worked out from

type Row = readonly [id: string, step: number, kind: string, needs: string, files: string, size?: string];
const line = (...cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
/** `head` is what its head says beside what every plan here says. */
const planText = (rows: readonly Row[], head: readonly string[] = [], ...rest: readonly string[]): WrittenDocument => documentOf([
  "---", "canonical_sdlc_version: 15", "rigor: double", "scale: wave", "release: 4.2.0", ...head, "---", "", "## Tasks", "", line(...TASK_COLUMNS), line(...TASK_COLUMNS.map(() => "---")),
  ...rows.map(([id, step, kind, needs, files, size = "30m"]) => line(id, String(step), kind, "dig", needs, size, "REQ-1", files, "none")), "", ...rest,
].join("\n"));
function planOf(rows: readonly Row[], head: readonly string[] = []): Plan {
  const reading = readPlan(planText(rows, head));
  if (!reading.valid) throw new Error(`no plan: ${Bun.inspect(reading.faults)}`);
  return reading.plan;
}
const RUN = idOf("run", "run-1");
const stateFrom = (entries: readonly RunEntry[]): RunState => stateOf({
  run: RUN, entries, replyUses: new Map(),
  begun: { at: at(0), core: entryHead.core, session: OWN, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false },
});
/** What a run with these tasks came to, with the order its tasks start in as it is worked out for a start. Its plan is approved at minute 0. */
function runOf(rows: readonly Row[], entries: readonly RunEntry[] = [], now = 100, { head = [], step = 4 }: { readonly head?: readonly string[]; readonly step?: 4 | 8 } = {}) {
  const [plan, run] = [planOf(rows, head), stateFrom(entries)];
  const next = startOrderOf({
    plan, run: { ...run, step }, withAnAgent: new Set(), ofProse: new Set(), approved: new Set(["plan"]), questions: new Map(), head: "never-run", isHeldByATestRun: false, decisions: [],
  });
  const questions: readonly HeldQuestion[] = [];
  return { plan, run, next, entries, worked: timeAtWork(entries), now: at(now * MINUTE), approvedAt: at(0), reportEvery: new Map<TaskId, number>(), questions };
}
const build = (id: string, size = "30m", needs = "", files = `src/${id}.ts`): Row => [id, 4, "build", needs, files, size];
const open = (words: string): OpenQuestion => ({ at: at(7), question: idOf("open-question", "q1"), words });
const asked = (words: string): QuestionWait => ({ question: open(words), waitsOn: "principal" });

// ---- the tasks by what became of them

describe("the work of a run", () => {
  const rows = [build("T1", "10m"), build("T2", "20m"), build("T3", "40m"), build("T4", "about a day")];
  const approved = planOf(rows.slice(0, 2));

  test("is dealt to what landed, what was dropped and what is left, and the share is of what was not dropped", () => {
    const { plan, run } = runOf(rows, [after(1, started(T1)), after(2, landed(T1)), after(3, dropped(T2))]);
    expect(workDone({ plan, run })).toEqual({ dropped: { tasks: 1, minutes: 20 }, landed: { tasks: 1, minutes: 10 }, landedShare: 20, left: { tasks: 2, minutes: 40 }, lastLandingAt: at(2 * MINUTE) });
  });
  test("has landed for an agent once the agent's own task has, and never for an agent of no task", () => {
    const run = stateFrom([after(1, started(T1)), after(2, landed(T1)), after(3, dropped(T2)), after(4, started(T3))]);
    expect([T1, T2, T3, T4, null].map((task) => hasLanded(run, task))).toEqual([true, false, false, false, false]);
  });
  test("has no share where its plan gives no minutes", () => {
    const { plan, run } = runOf([build("T4", "about a day")]);
    expect(workDone({ plan, run }).landedShare).toBeNull();
    expect([[1, 2], [1, 3], [2, 3], [1, 200], [0, 9], [3, 2]].map(([part = 0, whole = 0]) => shareOf(part, whole))).toEqual([50, 33, 67, 1, 0, 150]);
  });
  test("was planned as the plan was approved first, and what is not in that plan was added", () => {
    const { plan, run } = runOf(rows);
    expect(workAdded({ plan, run, approvedPlans: [approved] })).toEqual({
      planned: { tasks: 2, minutes: 30 }, added: { tasks: 2, minutes: 40 }, addedFor: [{ task: T3, because: "own-call" }, { task: T4, because: "own-call" }],
    });
  });
  test("was added for a finding where one names the task, and for a change that was approved where a later plan has it", () => {
    const fix: Said = { kind: "cause-linked", review: idOf("digest", "1".repeat(64)), cause: 1, task: T3 };
    const { plan, run } = runOf(rows, [after(5, fix)]);
    expect(workAdded({ plan, run, approvedPlans: [approved, planOf(rows)] }).addedFor).toEqual([{ task: T3, because: "finding" }, { task: T4, because: "approved-change" }]);
    expect(workAdded({ plan, run, approvedPlans: [approved, planOf(rows.slice(0, 3))] }).addedFor).toEqual([{ task: T3, because: "finding" }, { task: T4, because: "own-call" }]);
  });
  test("is all planned while no plan was approved, and is not known where no copy of the approved one can be read", () => {
    const { plan, run } = runOf(rows);
    expect(workAdded({ plan, run, approvedPlans: [] })).toEqual({ planned: { tasks: 4, minutes: 70 }, added: { tasks: 0, minutes: 0 }, addedFor: [] });
    expect(workAdded({ plan, run, approvedPlans: "not-read" })).toEqual({ planned: null, added: null, addedFor: null });
  });
});

describe("the tasks at work at once", () => {
  const rows = [build("T1"), build("T2"), build("T3")];
  const of = (...entries: readonly RunEntry[]) => {
    const { plan, run, worked, now } = runOf(rows, entries);
    return atWorkAtOnce({ plan, run }, worked, now);
  };
  test("are counted over the time any was at work: the most, and the number half that time was not above", () => {
    // One for 40 minutes and two for 20; then one for 10 and three for the 10 to now; then three for the longer part.
    expect(of(after(20, started(T1)), after(60, started(T2)), after(80, landed(T1)), after(80, landed(T2)))).toEqual({ median: 1, most: 2 });
    expect(of(after(80, started(T1)), after(90, started(T2)), after(90, started(T3)))).toEqual({ median: 1, most: 3 });
    expect(of(after(80, started(T1)), after(89, started(T2)), after(89, started(T3)))).toEqual({ median: 3, most: 3 });
  });
  test("count one that waits to land as at work still", () => {
    expect(of(after(20, started(T1)), after(30, { kind: "task-ready", task: T1, commit: COMMIT }))).toEqual({ median: 1, most: 1 });
  });
  test("leave out what was dropped, and are not known where no start stands in the record", () => {
    expect(of(after(20, started(T1)), after(30, started(T2)), after(40, dropped(T2)), after(50, landed(T1)))).toEqual({ median: 1, most: 1 });
    expect(of(after(20, landed(T1)))).toBeNull();
    expect(of()).toBeNull();
  });
});

test("the time landed tasks took leaves out those with no start in the record", () => {
  const { plan, worked } = runOf([build("T1", "10m"), build("T2", "20m"), build("T3", "40m")], [after(0, started(T1)), after(12.5, landed(T1)), after(20, started(T2)), after(23, landed(T2)), after(30, landed(T3))]);
  expect(timeTakenBy([...plan.tasks.values()], worked)).toEqual({ tasks: 2, seconds: 15.5 * MINUTE, minutes: 16, planned: 30 });
});

// ---- the end of the run

test("a forecast is read in hours or in minutes, and the minutes of the tasks stand in for one that is none", () => {
  const tasks = [...planOf([build("T1", "10m"), build("T2", "35m")]).tasks.values()];
  const read = ["2h", "90m", "1.5", "0h", "two hours", "3 h", null].map((words) => forecastOf(words, tasks, at(0)));
  expect(read.map(({ by, minutes }) => `${by} ${minutes}`)).toEqual(["plan 120", "plan 90", "plan 90", "tasks 45", "tasks 45", "tasks 45", "tasks 45"]);
  expect(read.map(({ ends }) => ends).slice(0, 2)).toEqual([at(120 * MINUTE), at(90 * MINUTE)]);
});

describe("the end a run is expected at", () => {
  const expected = (minutes: number, more: Partial<Extract<ExpectedEnd, { readonly is: "expected" }>> = {}): ExpectedEnd =>
    ({ is: "expected", at: at(minutes * MINUTE), atPlannedMinutes: at(minutes * MINUTE), measuredBy: null, ifAnswered: [], ...more });
  const chain = (minutes: number, ...tasks: readonly TaskId[]): LongestLine => ({ is: "chain", tasks, minutes });
  const IN_A_ROW = [build("T1", "20m"), build("T2", "40m", "T1"), build("T3", "50m")];

  test("is that of the longest line of tasks that wait for each other", () => {
    expect(endOf(runOf(IN_A_ROW))).toEqual({ longestLine: chain(60, T1, T2), expectedEnd: expected(160) });
    expect(endOf(runOf([...IN_A_ROW.slice(0, 2), build("T3", "70m")]))).toEqual({ longestLine: chain(70, T3), expectedEnd: expected(170) });
  });
  test("is told to the nearest minute", () => {
    expect([100.49, 100.5].map((now) => endOf(runOf(IN_A_ROW, [], now)).expectedEnd)).toEqual([expected(160), expected(161)]);
  });
  test("counts a wait for a file git cannot merge, and a task that ends a wait no more", () => {
    const sharing = [build("T1", "20m", "", "pack.json!"), build("T2", "40m", "", "pack.json!")];
    expect(endOf(runOf(sharing))).toEqual({ longestLine: chain(60, T1, T2), expectedEnd: expected(160) });
    expect(endOf(runOf(sharing, [after(50, started(T1)), after(60, landed(T1))]))).toEqual({ longestLine: chain(40, T2), expectedEnd: expected(140) });
  });
  test("takes a walk to come before the merge, and a review behind no one task", () => {
    expect(endOf(runOf([["T1", 5, "walk", "", "record/w/T1.md", "30m"], ["T2", 8, "integrate", "", "record/w/T2.md", "20m"]])).longestLine).toEqual(chain(50, T1, T2));
    expect(endOf(runOf([build("T1", "30m"), ["T2", 6, "review", "", "record/w/T2.md", "20m"]])).longestLine).toEqual(chain(30, T1));
  });
  const MERGE: Row = ["T2", 8, "integrate", "", "record/w/T2.md", "20m"];
  test.each(["verify", "walk"])("takes a %s to come before the merge, with a full test run or none, at the step of the merge too", (kind) => {
    const rows: readonly Row[] = [["T1", 5, kind, "", "record/w/T1.md", "30m"], MERGE];
    for (const head of [[], ["regression: no"]]) {
      for (const step of [4, 8] as const) expect(endOf(runOf(rows, [], 100, { head, step }))).toEqual({ longestLine: chain(50, T1, T2), expectedEnd: expected(150) });
    }
  });
  test("takes a walk that waits for the merge to come after it, and one that has landed to come nowhere", () => {
    const rows = (needs: string): readonly Row[] => [["T1", 5, "walk", needs, "record/w/T1.md", "30m"], MERGE, ["T3", 5, "walk", "", "record/w/T3.md", "5m"]];
    expect(endOf(runOf(rows("T2"))).longestLine).toEqual(chain(55, T3, T2, T1));
    expect(endOf(runOf(rows(""), [after(50, started(T1)), after(60, landed(T1))])).longestLine).toEqual(chain(25, T3, T2));
  });
  test("puts two merges, each with a walk that waits for it, in one line and in no circle", () => {
    const rows: readonly Row[] = [["T1", 8, "integrate", "", "record/w/T1.md", "10m"], MERGE, ["T3", 5, "walk", "T1", "record/w/T3.md", "30m"], ["T4", 5, "walk", "T2", "record/w/T4.md", "40m"]];
    expect(endOf(runOf(rows)).longestLine).toEqual(chain(100, T1, T3, T2, idOf("task", "T4")));
    // The walks are taken in the order of the table, so the first of them comes before the merge it does not wait for.
    const turned = [rows[3], rows[2], rows[1], rows[0]].flatMap((row) => (row === undefined ? [] : [row]));
    expect(endOf(runOf(turned)).longestLine).toEqual(chain(100, T2, idOf("task", "T4"), T1, T3));
  });
  test("takes from a task at work the time since its start, and leaves it the time to its next report", () => {
    const working = [after(90, started(T1))];
    expect(endOf(runOf(IN_A_ROW, working))).toEqual({ longestLine: chain(60, T1, T2), expectedEnd: expected(155) });
    expect(endOf({ ...runOf(IN_A_ROW, working), reportEvery: new Map([[T1, 5]]) }).expectedEnd).toEqual(expected(150));
    expect(endOf({ ...runOf(IN_A_ROW, working), reportEvery: new Map([[T1, 25]]) }).expectedEnd).toEqual(expected(165));
  });

  test("takes a task that waits to land, and one whose landing came back, for one at work", () => {
    const ready = [after(90, started(T1)), after(95, { kind: "task-ready", task: T1, commit: COMMIT })] as const;
    expect(endOf(runOf(IN_A_ROW, ready)).expectedEnd).toEqual(expected(155));
    expect(endOf(runOf(IN_A_ROW, [...ready, after(96, { kind: "landing-returned", task: T1, reason: "red", direction: null })])).expectedEnd).toEqual(expected(155));
  });

  const LANDED = ["T11", "T12", "T13"].map((id) => idOf("task", id));
  const MEASURED = [...LANDED.map((id) => build(id, "10m")), build("T1", "30m"), ["T2", 4, "prototype", "", "src/p.ts", "50m"] as const];
  const tookTwice = LANDED.flatMap((id) => [after(0, started(id)), after(20, landed(id))]);
  test("measures the open build tasks, and no other, by what those that landed took", () => {
    expect(endOf(runOf(MEASURED, tookTwice))).toEqual({
      longestLine: chain(30, T1), expectedEnd: expected(160, { atPlannedMinutes: at(150 * MINUTE), measuredBy: { tasks: 3, seconds: 60 * MINUTE, minutes: 60, planned: 30 } }),
    });
    expect(endOf(runOf(MEASURED.slice(1), tookTwice.slice(2)))).toEqual({ longestLine: chain(50, T2), expectedEnd: expected(150) });
  });
  test("does not stretch a build task that waits on the principal", () => {
    const question: HeldQuestion = { wait: asked("May it go?"), holds: { is: "work", tasks: [T1], ends: [] }, blocks: true };
    const measured = { measuredBy: { tasks: 3, seconds: 60 * MINUTE, minutes: 60, planned: 30 } };
    expect(endOf({ ...runOf(MEASURED, tookTwice), questions: [question] })).toEqual({ longestLine: chain(50, T2), expectedEnd: expected(150, measured) });
  });

  test("names the questions it takes for answered: those that hold its line, the longest task at work, the release or the merge", () => {
    const holding = (words: string, tasks: readonly TaskId[], ends: readonly ("release" | "merge")[] = []): HeldQuestion => ({ wait: asked(words), holds: { is: "work", tasks, ends }, blocks: true });
    const on = (...questions: readonly HeldQuestion[]): readonly string[] => {
      const { expectedEnd } = endOf({ ...runOf([...IN_A_ROW, build("T4", "40m")], [after(95, started(T4))]), questions });
      return expectedEnd.is === "expected" ? expectedEnd.ifAnswered.map(({ words }) => words) : [];
    };
    expect(on(holding("line", [T2]), holding("beside", [T3]), holding("at work", [T4]), holding("release", [], ["release"]))).toEqual(["line", "at work", "release"]);
    const settling: HeldQuestion = { wait: { question: open("settles itself"), waitsOn: "entry", kind: "landed" }, holds: { is: "work", tasks: [T2], ends: [] }, blocks: false };
    expect(on(settling, holding("line", [T2]))).toEqual(["line"]);
  });

  test("is not known before the plan is approved, and not where tasks wait for each other in a circle", () => {
    expect(endOf({ ...runOf(IN_A_ROW), approvedAt: null })).toEqual({ longestLine: chain(60, T1, T2), expectedEnd: { is: "not-known", why: "plan-not-approved" } });
    expect(endOf(runOf([build("T1", "20m", "T2"), build("T2", "20m", "T1"), build("T3")]))).toEqual({ longestLine: { is: "circle", tasks: [T1, T2] }, expectedEnd: { is: "not-known", why: "circle" } });
  });
  test("is now where no task is open, and was when the run was closed", () => {
    const all = [after(1, started(T1)), after(2, landed(T1))];
    expect(endOf(runOf([build("T1")], all))).toEqual({ longestLine: chain(0), expectedEnd: expected(100) });
    expect(endOf(runOf([build("T1")], [...all, after(9, { kind: "run-closed", how: "finished", reason: null })])).expectedEnd).toEqual({ is: "ended", at: at(9 * MINUTE) });
  });
  test("and the work that is left always come from the same tasks", () => {
    const kinds = ["nothing", "started", "landed", "dropped"] as const;
    const runs = some(51, 200, (pick, below) => {
      const ids = Array.from({ length: 1 + below(5) }, (_, index) => `T${index + 1}`);
      const rows = ids.map((id, index) => build(id, `${5 * below(12)}m`, ids.filter((_, before) => before < index && below(3) === 0).join(", ")));
      const entries = ids.flatMap((id) => {
        const [task, is] = [idOf("task", id), pick(kinds)];
        return is === "nothing" ? [] : [after(1, started(task)), ...(is === "landed" ? [after(2, landed(task))] : is === "dropped" ? [after(2, dropped(task))] : [])];
      });
      return runOf(rows, entries);
    });
    const read = runs.map((run) => ({ left: workDone(run).left.tasks, line: endOf(run).longestLine.tasks.length }));
    expect(read.every(({ left, line: inLine }) => (left === 0) === (inLine === 0))).toBe(true);
    expect([read.some(({ left }) => left === 0), read.some(({ line: inLine }) => inLine > 2)]).toEqual([true, true]);
  });
});

// ---- what an open question holds

describe("a question holds", () => {
  const rows: readonly Row[] = [build("T1", "10m", "approval:paint"), build("T2"), ["T3", 8, "integrate", "", "record/w/T3.md"], build("T4", "10m", "approval:D7")];
  const holdsOf = (asksFor: AskedFor, entries: readonly RunEntry[] = []): Held | undefined => heldQuestions([{ wait: asked("May it?"), asksFor }], runOf(rows, entries))[0]?.holds;
  const work = (tasks: readonly TaskId[], ...ends: readonly ("release" | "merge")[]): Held => ({ is: "work", tasks, ends });
  const landedMerge = [after(1, started(T3)), after(2, landed(T3))];
  const D7 = idOf("decision", "D7");
  for (const [asks, asksFor, holds, entries] of [
    ["an approval of a step", { is: "approval", of: "step1", changes: null }, { is: "step", step: 2 }],
    ["the approval of the plan", { is: "approval", of: "plan", changes: null }, { is: "step", step: 4 }],
    ["a change to an approved plan", { is: "approval", of: "plan", changes: "plan" }, { is: "change", to: "plan" }],
    ["an approval of its own", { is: "approval", of: "paint", changes: null }, work([T1])],
    ["an approval no task waits for", { is: "approval", of: "roof", changes: null }, { is: "nothing" }],
    ["a ruling", { is: "ruling", of: D7, ends: [] }, work([T4])],
    ["a ruling the release asks too", { is: "ruling", of: idOf("decision", "D9"), ends: ["release"] }, work([], "release")],
    ["a ruling nothing waits for", { is: "ruling", of: idOf("decision", "D9"), ends: [] }, { is: "nothing" }],
    ["a waiver", { is: "way-to-the-merge" }, work([T3])],
    ["a waiver after the merge", { is: "way-to-the-merge" }, { is: "nothing" }, landedMerge],
    ["a limit of a task", { is: "word-on-a-task", task: T2 }, work([T2])],
    ["anything else", { is: "anything-else" }, { is: "nothing" }],
  ] as const satisfies readonly (readonly [string, AskedFor, Held, (readonly RunEntry[])?])[]) {
    test(`${asks}: ${JSON.stringify(holds)}`, () => {
      expect(holdsOf(asksFor, entries)).toEqual(holds);
    });
  }
  test("a ruling holds the tasks that its decision was put to hold, and no other decision's", () => {
    const waitsFor = (task: TaskId, decision: string): TaskStart => ({ task, place: 1, waits: [{ for: "decision", decision: idOf("decision", decision) }] });
    const at = { ...runOf(rows), next: [waitsFor(T1, "D7"), waitsFor(T2, "D8")] };
    expect(heldQuestions([{ wait: asked("May it?"), asksFor: { is: "ruling", of: D7, ends: [] } }], at)[0]?.holds).toEqual(work([T1]));
  });
  test("the run where it holds something and waits on the principal", () => {
    const ofTask: AskedFor = { is: "word-on-a-task", task: T2 };
    const settles: QuestionWait = { question: open("It settles itself"), waitsOn: "entry", kind: "landed" };
    const read = heldQuestions([{ wait: asked("May it?"), asksFor: ofTask }, { wait: settles, asksFor: ofTask }, { wait: asked("And?"), asksFor: { is: "anything-else" } }], runOf(rows));
    expect(read.map(({ blocks }) => blocks)).toEqual([true, false, false]);
  });
});

// ---- the goals

const LANDINGS: LandingReport = {
  madeReady: 5, landed: 5, returned: 1, byHand: 2, medianMinutes: 9, threeQuartersMinutes: 12, slowest: null, medianParts: null,
  checks: { passed: 0, failed: 0, nothing: 0, passedAfterFailing: 0 }, tasks: [], returns: [],
};
const TIME: TimeAccount = {
  began: at(0), approved: at(0), until: at(100 * MINUTE), ended: null, agents: [], questions: { put: 1, answered: 1, waitedSeconds: 20 * MINUTE, openSeconds: 20 * MINUTE }, waitingForRoom: 0, halted: 0, halts: 0,
  madeReady: 5, returns: [], review: null, fullTestRuns: { passed: 0, failed: 0, seconds: 0 }, tasks: { tasks: 0, seconds: 0, minutes: 0, planned: 0 },
  decisions: { asRecommended: 0, otherwise: 0, byTheOrchestrator: 0 }, actionsTold: [], turnEnds: { all: 0, late: 0 },
};
const SOURCES: GoalSources = {
  byHand: 2, landings: LANDINGS, landingsOfOneFile: { ...LANDINGS, landed: 3, byHand: 0, medianMinutes: 4 }, fullTestRun: { commit: COMMIT, seconds: 44.5 * MINUTE },
  records: new Map([["record/w/speed.md", "reached"], ["record/w/size.md", "missed"], ["record/w/late.md", null]]),
  testFiles: new Map([["tests/tax.test.ts", { commit: COMMIT, passed: true }], ["tests/bill.test.sh", { commit: COMMIT, passed: false }]]),
};
describe("a goal", () => {
  const read = (measure: string | null, readFrom: string | null, from: Partial<GoalSources> = {}, theme = "Fast") => {
    const [{ theme: _, measure: __, readFrom: ___, ...reading } = { is: "none" }] = goalReadings([{ theme, measure, readFrom }], { ...SOURCES, ...from });
    return reading;
  };
  const byHand = (is: "met" | "not-met", count: number) => ({ is, measured: { in: "manual-actions", count } });
  const nothing = (why: string) => ({ is: "not-measured", why });
  test("keeps its own words beside what was read", () => {
    const goal: Goal = { theme: "Calm", measure: "none", readFrom: "hand-holds" };
    expect(goalReadings([goal], SOURCES)).toEqual([{ ...goal, is: "not-met", measured: { in: "manual-actions", count: 2 } }]);
  });
  test("of what is done by hand is met up to its figure, in digits or in words", () => {
    expect([read("at most 2", "hand-holds"), read("two", "hand-holds"), read("No more", "hand-holds", { byHand: 0 })]).toEqual([byHand("met", 2), byHand("met", 2), byHand("met", 0)]);
    expect([read("one a week", "hand-holds"), read("none", "hand-holds")]).toEqual([byHand("not-met", 2), byHand("not-met", 2)]);
    expect([read("few", "hand-holds"), read("nobody waits", "hand-holds"), read(null, "hand-holds")]).toEqual([nothing("no-target"), nothing("no-target"), nothing("no-target")]);
    expect([read("3 hand-holds", "the landing-report"), read("3", "the landing-report", {}, "Hand-holds")]).toEqual([byHand("met", 2), byHand("met", 2)]);
  });
  test("of the landings is met under its minutes, and never at them", () => {
    const landings = (is: string, minutes: number, count: number, ofOneFile = false) => ({ is, measured: { in: "landings", minutes, landings: count, ofOneFile } });
    expect([read("median under 10 min", "landing-report"), read("median under 9 min", "landing-report")]).toEqual([landings("met", 9, 3), landings("not-met", 9, 3)]);
    expect(read("a one-file landing under 5 minutes", "landing-report")).toEqual(landings("met", 4, 3, true));
    expect([read("quick", "landing-report"), read("at most 10 min", "landing-report"), read("under 10 files", "landing-report")]).toEqual([nothing("no-target"), nothing("no-target"), nothing("no-target")]);
    expect(read("median under 10 min", "landing-report", { landings: { ...LANDINGS, medianMinutes: null } })).toEqual(nothing("nothing-yet"));
  });
  test("of the whole tests is met under its minutes, by the newest run of them", () => {
    const run = (is: string) => ({ is, measured: { in: "full-test-run", minutes: 45, commit: COMMIT } });
    expect([read("under 46 min", "the run log"), read("under 45 min", "the run log")]).toEqual([run("met"), run("not-met")]);
    expect([read("under 46 min", "the run log", { fullTestRun: null }), read("under 46 min", "the run log", { fullTestRun: { commit: COMMIT, seconds: null } }), read("fast", "the run log")])
      .toEqual([nothing("nothing-yet"), nothing("no-time"), nothing("no-target")]);
  });
  test("of a record is as that record says, and of a test file as its newest run says", () => {
    const record = (is: string, file: string) => ({ is, measured: { in: "record", file } });
    expect([read("fast", "record/w/speed.md"), read("small", "see record/w/size.md, its end")]).toEqual([record("met", "record/w/speed.md"), record("not-met", "record/w/size.md")]);
    expect([read("late", "record/w/late.md"), read("gone", "record/w/gone.md")]).toEqual([nothing("nothing-yet"), nothing("nothing-yet")]);
    const suite = (is: string, file: string) => ({ is, measured: { in: "test-file", file, commit: COMMIT } });
    expect([read("right", "tests/tax.test.ts § rounds"), read("right", "bill § adds up")]).toEqual([suite("met", "tests/tax.test.ts"), suite("not-met", "tests/bill.test.sh")]);
    expect(read("right", "tests/roof.test.ts § holds")).toEqual(nothing("nothing-yet"));
  });
  test("that names nothing it could be read from is told as that", () => {
    expect([read("fast", "a good feeling"), read("fast", null), read(null, null)]).toEqual([{ is: "unreadable" }, { is: "unreadable" }, { is: "unreadable" }]);
  });
  test("of one file is measured by the tasks that write one file of the program", () => {
    expect(tasksOfOneFile(planOf([build("T1"), build("T2", "10m", "", "src/a.ts, src/b.ts"), build("T3", "10m", "", "src/c.ts, record/w/T3.md"), build("T4", "10m", "", "record/w/T4.md")]))).toEqual([T1, T3]);
  });
});

// ---- the sections of the requirements

describe("a section of the requirements", () => {
  const PAGE = documentOf(["# Shop", "", "## Fast", "", "It is quick.", "", "### REQ-1 speed", "", "### REQ-2 size", "", "## Safe", "", "### REQ-3 keeps", "", "## Later", "", "### REQ-4 more", ""].join("\n"));
  const planWith = (...rows: readonly (readonly [criterion: string, requirement: string, type: string])[]): WrittenDocument => planText([build("T1")], [], "## Test design", "",
    line("requirement", "approach", "criterion", "test type", "test", "fails when", "task"), line(...Array.from({ length: 7 }, () => "---")), ...rows.map(([id, of, type]) => line(of, "by a test", id, type, "a test", "it breaks", "T1")), "");
  const WHOLE = planWith(["AC-1", "REQ-1", "unit"], ["AC-2.1", "", "human"], ["AC-3", "REQ-3, REQ-1", "unit"], ["X", "", "unit"]);
  type Is = CriterionState["is"];
  const stateIn = (is: Is): CriterionState => {
    switch (is) {
      case "not-shown": return { is };
      case "shown": case "failed": return { is, by: { at: at(5), criteria: [], environments: [], commit: COMMIT, passed: is === "shown", file: "/shop/record/walk.md" } };
      case "waived": return { is, by: { at: at(5), of: "AC-1", commit: COMMIT, reason: "not this year", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } } };
      case "refuted": return { is, by: READING };
    }
  };
  const states = (is: Readonly<Record<string, Is>>): ReadonlyMap<string, CriterionState> => new Map(Object.entries(is).map(([id, one]) => [id, stateIn(one)]));
  const readingsOf = (is: Readonly<Record<string, Is>>, more: Partial<ThemesToRead> = {}) => {
    const plan = more.plan ?? WHOLE;
    return themeReadings({ scale: "wave", step: 4, requirements: PAGE, plan, criteria: criteriaOf({ plan, design: null }), states: states(is), ...more });
  };
  const none = { of: 0, shown: 0, waived: 0 };

  test("has the criteria of its requirements, by the first a criterion names and else by the number in its name", () => {
    expect(readingsOf({ "AC-1": "shown", "AC-3": "waived" })).toEqual({
      themes: [
        { theme: "Fast", is: "on-course", shown: { of: 1, shown: 1, waived: 0 }, byPrincipal: { of: 1, shown: 0, waived: 0 }, open: ["REQ-2"] },
        { theme: "Safe", is: "met", shown: { of: 1, shown: 0, waived: 1 }, byPrincipal: none, open: [] },
        { theme: "Later", is: "not-measured", shown: none, byPrincipal: none, open: [] },
      ],
      byTheirNumber: ["AC-2.1"], toTheFirst: ["AC-3"], toNone: ["X"],
    });
  });
  test("is not met where a criterion is open from the reviews on, and not measured while none was shown before them", () => {
    const fast = (is: Readonly<Record<string, Is>>, step: ThemesToRead["step"]) => readingsOf(is, { step }).themes[0]?.is;
    expect([fast({}, 5), fast({ "AC-1": "shown" }, 5), fast({ "AC-1": "shown" }, 6), fast({}, 6)]).toEqual(["not-measured", "on-course", "not-met", "not-met"]);
    expect([fast({ "AC-1": "shown", "AC-2.1": "waived" }, 6), fast({ "AC-1": "shown", "AC-2.1": "failed" }, 4), fast({ "AC-1": "refuted", "AC-2.1": "shown" }, 7)]).toEqual(["met", "on-course", "not-met"]);
  });
  test("is the whole run for a plan of one task, with the requirements some criterion is for", () => {
    const whole = (more: Partial<ThemesToRead> = {}) => readingsOf({ "AC-1": "shown", "AC-2.1": "shown", "AC-3": "shown" }, { scale: "task", ...more }).themes;
    const met = { theme: null, is: "met", shown: { of: 2, shown: 2, waived: 0 }, byPrincipal: { of: 1, shown: 1, waived: 0 }, open: [] } as const;
    expect(whole()).toEqual([met]);
    expect(whole({ requirements: null })).toEqual([met]);
    expect(whole({ plan: planWith(["X", "", "unit"]) })).toEqual([]);
  });
  test("is none where the plan has no scale or the run no page of them", () => {
    expect(readingsOf({}).themes).toHaveLength(3);
    expect([readingsOf({}, { scale: null }).themes, readingsOf({}, { requirements: null }).themes]).toEqual([[], []]);
  });
});

// ---- the status report

const CAUSE: RecordedCause = {
  review: idOf("digest", "1".repeat(64)), cause: 1, severity: "S2", reach: "on", resolution: null, title: "the total is not rounded", sentence: "A bill may be a cent too high", byMistake: false,
  files: ["src/bill.ts"], refutes: [], restates: null, decidedOn: null, asked: null, fixes: [], waived: false,
};
const READING: StandingCause["reading"] = {
  at: at(10), question: "evidence", commit: COMMIT, reviewer: null, file: "/shop/record/T9.md", digest: idOf("digest", "1".repeat(64)), result: "flag", findings: [], causes: [],
  from: { written: COMMIT.slice(0, 12), commit: COMMIT }, scope: "piece", criterionResults: [],
};
const standing = (state: StandingCause["state"], waived = false): StandingCause => ({ reading: READING, cause: CAUSE, state, waived });

describe("the status report", () => {
  const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
  type OfSession = SessionEntry["entry"];
  const call = (name: string): AgentEntry["agentCall"] => idOf("tool-call", `call-${name}`);
  const began = (name: string, run: string | null = "run-1"): OfSession =>
    ({ kind: "agent-started", agentCall: call(name), name, role: "bionic:implementor", run: run === null ? null : idOf("run", run), task: null, worktree: null, brief: null });
  const sessionOf = (joined: readonly string[], ...said: readonly OfSession[]): SessionState => sessionState(OWN, {
    records: new Map([[OWN, said.map((entry, index): SessionEntry => ({ ...entryHead, at: at(index), entry }))]]),
    joins: new Map(joined.map((name) => [call(name), { at: at(50), core: entryHead.core, session: OWN, agent: idOf("agent", `agent-${name}`) }])), used: new Map(),
  });
  const reportOf = (more: Partial<RunToReport> = {}, entries: readonly RunEntry[] = []): StatusReport => {
    const { plan, run, next, now } = runOf([build("T1"), build("T2")], entries);
    return statusReport({
      run, entries, plan, conditions: [], next, sessions: [], criteria: new Map(), causes: [], fullTestRuns: [],
      fullTestRunDue: { due: false, why: "never" }, now, ...more,
    });
  };

  test("holds what the step needs: each condition that is not known to be met", () => {
    const condition = (name: string, state: StepCondition["state"]): StepCondition => ({ name, step: 4, before: "next-step", state });
    const conditions = [condition("tasks", "met"), condition("proof", "not-met"), condition("plan", "not-known")];
    expect(reportOf({ conditions }).needs.map(({ name }) => name)).toEqual(["proof", "plan"]);
  });
  test("holds every task of the plan, those nobody began among them, and after them those the record alone names", () => {
    const { tasks, queue } = reportOf({}, [after(1, started(T3)), after(2, { kind: "task-started", task: T2, worktree: idOf("worktree", "w2") }), after(3, { kind: "task-ready", task: T2, commit: COMMIT })]);
    expect([...tasks].map(([id, { is }]) => `${id} ${is}`)).toEqual(["T1 pending", "T2 ready", "T3 working"]);
    expect(queue.map(({ task }) => task)).toEqual([T2]);
  });
  test("lists the agents at work, and apart from them those joined to no entry, by how each is stopped", () => {
    const sessions = [sessionOf(
      ["one", "other", "gone"], began("one"), began("two"), began("other", "run-2"), began("none", null), began("gone"), began("ended"),
      { kind: "agent-entry-closed", agentCall: call("gone"), how: "closed" }, { kind: "agent-entry-closed", agentCall: call("ended"), how: "ended" },
      { kind: "agents-not-told-apart", agent: idOf("agent", "agent-x"), agentCalls: [call("two"), call("one")] },
      { kind: "agents-not-told-apart", agent: idOf("agent", "agent-y"), agentCalls: [call("other")] },
      { kind: "agents-not-told-apart", agent: idOf("agent", "agent-one"), agentCalls: [call("two")] },
    )];
    const { agents, unjoined } = reportOf({ sessions });
    expect(agents.map(({ name }) => name)).toEqual(["one"]);
    expect(unjoined.map((one) => (one.stop === "listed" ? `${one.stop} ${one.entry.name}` : `${one.stop} ${one.agent}`))).toEqual(["listed two", "unlisted agent-x"]);
  });
  test("holds the causes that still count, and the newest full test run", () => {
    const causes = [standing("undecided"), standing("asked"), standing("to-fix"), standing("deferred"), standing("refuted"), standing("fixed"), standing("to-fix", true)];
    const runs = [{ commit: COMMIT, at: at(1), passed: false }, { commit: COMMIT, at: at(2), passed: true }];
    const { causes: left, lastFullTestRun } = reportOf({ causes, fullTestRuns: runs });
    expect(left.map(({ state }) => state)).toEqual(["undecided", "asked", "to-fix", "deferred"]);
    expect(left[0]).toEqual({ cause: CAUSE, name: "/shop/record/T9.md#1", told: "A bill may be a cent too high", state: "undecided" });
    expect([lastFullTestRun, reportOf().lastFullTestRun]).toEqual([runs[1] ?? null, null]);
  });
  test("lists every entry under the principal's name, and why one of them counts for nothing", () => {
    const halt: Said = { kind: "halt-given", words: "stop for now", direction: PROMPT };
    const again: Said = { kind: "decision-ruled", decision: idOf("decision", "D1"), ruling: "yes", settled: null, direction: PROMPT };
    const own: Said = { kind: "instruction-given", instruction: idOf("instruction", "i1"), words: "be quick", task: null, agent: null, own: null, direction: null };
    const entries = [after(1, started(T1)), after(2, halt), after(3, own), after(4, again)];
    const { saidByPrincipal, halt: stands } = reportOf({}, entries);
    expect(saidByPrincipal).toEqual([{ entry: after(2, halt), notCounted: null }, { entry: after(4, again), notCounted: "names-nothing" }]);
    expect(stands?.words).toBe("stop for now");
  });
});

// ---- the sheet of values

describe("the run's sheet of values", () => {
  const ROWS: readonly Row[] = [build("T1", "10m"), build("T2", "20m", "T1"), build("T3", "30m"), ["T4", 6, "review", "", "record/w/T4.md", "10m"]];
  const entries = [
    after(0, started(T1)), after(10, { kind: "manual-action", action: "pushed a tag", reason: "no tool does", direction: null }), after(20, landed(T1)), after(30, started(T2)),
    after(60, { kind: "manual-action", action: "restarted", reason: "it hung", direction: null }), after(70, started(T4)),
  ];
  const sheetOf = (more: Partial<SheetFacts> = {}, said: readonly RunEntry[] = entries, rows = ROWS): RunSheet => {
    const { plan, run, next, now } = runOf(rows, said);
    return runSheet({
      plan, run, next, entries: said, now, approvedAt: at(40 * MINUTE), forecast: "2h", approvedPlans: [planOf(ROWS.slice(0, 2))], reportEvery: new Map(), questions: [],
      readings: new Map([["adversarial", "covered"], ["evidence", "failing"], ["structure", "not-covered"]]), causes: [standing("to-fix"), standing("fixed")],
      themes: { requirements: null, plan: planText(rows), criteria: [], states: new Map() }, goals: SOURCES, time: TIME, ...more,
    });
  };
  test("holds every value at once, each from the one reading", () => {
    const step = (of: RunSheet["steps"][number]["step"], is: "running" | "pending", tasks = 0): RunSheet["steps"][number] => ({ step: of, is, tasks });
    expect(sheetOf()).toEqual({
      release: "4.2.0",
      steps: [
        step(0, "running"), step(1, "pending"), step(2, "pending"), step(3, "pending"), step(4, "running", 3), step(5, "pending"), step(6, "running", 1), step(7, "pending"), step(8, "pending"), step(9, "pending"),
      ],
      approvedAt: at(40 * MINUTE), forecast: { by: "plan", minutes: 120, ends: at(160 * MINUTE) }, elapsed: 60, forecastPassed: 50, forecastUsed: 33,
      planned: { tasks: 2, minutes: 30 }, added: { tasks: 2, minutes: 40 }, addedFor: [{ task: T3, because: "own-call" }, { task: T4, because: "own-call" }],
      dropped: { tasks: 0, minutes: 0 }, landed: { tasks: 1, minutes: 10 }, landedShare: 14, left: { tasks: 3, minutes: 60 }, lastLandingAt: at(20 * MINUTE),
      atOnce: { median: 1, most: 2 }, timeTaken: { tasks: 1, seconds: 20 * MINUTE, minutes: 20, planned: 10 }, notTimed: 0,
      longestLine: { is: "chain", tasks: [T3], minutes: 30 }, expectedEnd: { is: "expected", at: at(130 * MINUTE), atPlannedMinutes: at(130 * MINUTE), measuredBy: null, ifAnswered: [] },
      reviews: { passed: 1, failed: 1, notCovered: 1, notRead: 0, atWork: 1 }, openCauses: 1, manualActions: 2, questions: [], goals: [], themes: { themes: [], byTheirNumber: [], toTheFirst: [], toNone: [] },
      landings: LANDINGS, time: TIME,
    });
  });
  test("has no forecast and no time used before the plan is approved", () => {
    const { approvedAt, forecast, elapsed, forecastPassed, forecastUsed, expectedEnd } = sheetOf({ approvedAt: null });
    expect({ approvedAt, forecast, elapsed, forecastPassed, forecastUsed }).toEqual({ approvedAt: null, forecast: null, elapsed: null, forecastPassed: null, forecastUsed: null });
    expect(expectedEnd).toEqual({ is: "not-known", why: "plan-not-approved" });
  });
  test("counts as done by hand for a goal what was done since the approval, and for itself all of it", () => {
    const plan = planOf(ROWS);
    const goal: Goal = { theme: "Calm", measure: "at most 1", readFrom: "hand-holds" };
    const { goals, manualActions } = sheetOf({ plan: { ...plan, header: { ...plan.header, goals: [goal] } } });
    expect({ goals, manualActions }).toEqual({ goals: [{ ...goal, is: "met", measured: { in: "manual-actions", count: 1 } }], manualActions: 2 });
  });
  test("has every step of a finished run done, and none of an abandoned one past where it stood", () => {
    const steps = (how: "finished" | "abandoned"): readonly string[] => [...new Set(sheetOf({}, [...entries, after(90, { kind: "step-taken", step: 7 }), after(95, { kind: "run-closed", how, reason: null })]).steps.map(({ step, is }) => `${step < 7 ? "before" : step === 7 ? "there" : "after"} ${is}`))];
    expect([steps("finished"), steps("abandoned")]).toEqual([["before done", "there done", "after done"], ["before done", "there running", "after pending"]]);
  });
  test("tells a question of the reviews that could not be read from one that is not covered", () => {
    expect(sheetOf({ readings: new Map([["adversarial", "not-read"], ["evidence", "covered"]]) }).reviews).toEqual({ passed: 1, failed: 0, notCovered: 0, notRead: 1, atWork: 1 });
  });
  test("says when a task landed last, whatever its place in the plan, and nothing before any did", () => {
    const landings = [after(5, landed(T3)), after(9, landed(T2)), after(7, landed(T1))];
    expect([sheetOf({}, landings).lastLandingAt, sheetOf({}, []).lastLandingAt]).toEqual([at(9 * MINUTE), null]);
  });
  test("a landed task with no start in the record is counted as not timed", () => {
    const { timeTaken, notTimed } = sheetOf({}, [after(1, landed(T1)), after(2, started(T2)), after(12, landed(T2))]);
    expect({ timeTaken, notTimed }).toEqual({ timeTaken: { tasks: 1, seconds: 10 * MINUTE, minutes: 10, planned: 20 }, notTimed: 1 });
  });
  test("a made run changes nothing it is given", () => {
    const given = runOf(ROWS, entries);
    const before = Bun.inspect(given, { depth: 9 });
    sheetOf();
    endOf(given);
    expect(Bun.inspect(given, { depth: 9 })).toBe(before);
  });
});

// ---- what the shell refused or told

describe("the places of the shell", () => {
  /** The report of the landings, the account of time and the scorecard are places of their own. */
  const isOfLandings = ({ file, line: at }: Place): boolean => /^(?:hooks\/poker\/(?:charter|line|plan)|payload\/scripts\/lib\/line)\.sh$/.test(file)
    || (file === "hooks/poker/sitrep.sh" && at > 2070 && at < 2100) || (file === "hooks/session-poker.sh" && ![757, 758, 762].includes(at));
  const ofStatus = placesOf("report").filter((place) => !isOfLandings(place));
  test("each place of the status report and the sheet is carried", () => {
    expect(ofStatus).toHaveLength(71);
    expect(faultsIn(ofStatus, allRules)).toEqual([]);
  });
  test("a carrier that says nothing is told of", () => {
    const [place] = ofStatus;
    if (place === undefined) throw new Error("no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
