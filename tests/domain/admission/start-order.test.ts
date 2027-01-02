// Which tasks of a run may start, and in what order: what each task waits for, the order of those that wait for nothing, which of them
// start now, and the rules on one start. For each rule what it speaks on and what it lets pass, and the places of the shell they carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../../payload/ts/core/ids.ts";
import { rules } from "../../../payload/ts/domain/admission/rules.ts";
import { type QuestionNow, type RunAtAStart, startOrderOf } from "../../../payload/ts/domain/admission/start-order.ts";
import {
  noCorrectionBeforeTheMerge, noMoreWritingAgentsThanAllowed, noSecondReaderOfAnUnrecordedReview, noStartBeforeItsWaitsAreMet, noStartUnderAHalt, orderOfTaskStarts,
  roleOfATask, startRules, taskTellsItsRole, tasksThatStartNow, writingAgentsAllowed,
} from "../../../payload/ts/domain/admission/start-rules.ts";
import type { TaskStart, TaskWait } from "../../../payload/ts/domain/admission/types.ts";
import { tasksToStartNow, withoutAgentYet, writersFree } from "../../../payload/ts/domain/admission/who-starts.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import type { Plan, ReviewQuestion, Task } from "../../../payload/ts/domain/plan/types.ts";
import { circlesIn } from "../../../payload/ts/domain/plan/waits.ts";
import type { Halt, RunState, TaskState } from "../../../payload/ts/domain/run/types.ts";
import { REVIEW_QUESTIONS, TASK_COLUMNS } from "../../../payload/ts/formats/documents/tasks-table.ts";
import { wordings } from "../../../payload/ts/messages/rules/admission.ts";
import { documentOf } from "../../formats/documents/reading.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

const task = (id: string): TaskId => idOf("task", id);
const [T1, T2, T3] = [task("T1"), task("T2"), task("T3")];

// ---- the plans and the runs these cases are of

type Row = readonly [id: string, step: number, kind: string, needs: string, files: string, more?: { readonly size?: string; readonly does?: string }];
/** A plan that is read from its own text, so that no case rests on a plan no document could say. */
function planOf(rows: readonly Row[], ...settings: readonly string[]): Plan {
  const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const reading = readPlan(documentOf([
    "---", "canonical_sdlc_version: 15", "rigor: double", "scale: wave", ...settings, "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")),
    ...rows.map(([id, step, kind, needs, files, { size = "30m", does = "dig" } = {}]) => line([id, String(step), kind, does, needs, size, "REQ-1", files, "none"])), "",
  ].join("\n")));
  if (!reading.valid) throw new Error(`no plan: ${Bun.inspect(reading.faults)}`);
  const circles = circlesIn(reading.plan, { begun: [], landed: [], dropped: [] });
  if (circles.length > 0) throw new Error(`no plan: ${circles.join(" and ")} wait for each other`);
  return reading.plan;
}

const COMMIT = idOf("commit", "a".repeat(40));
const STARTED = { at: at(100), task: T1, worktree: null };
const IS: { readonly [Is in TaskState["is"]]: TaskState } = {
  "pending": { is: "pending" }, "working": { is: "working", started: STARTED },
  "ready": { is: "ready", started: STARTED, ready: { at: at(101), task: T1, commit: COMMIT }, place: 1, prepared: null },
  "returned": { is: "returned", started: STARTED, returned: { at: at(102), task: T1, reason: "red", direction: null } },
  "landed": { is: "landed", landed: { at: at(103), task: T1, commit: COMMIT, how: "queue" } },
  "dropped": { is: "dropped", dropped: { at: at(104), task: T1, reason: "not needed", direction: null } },
};
const tasksAre = (states: Readonly<Record<string, TaskState["is"]>>): RunState["tasks"] => new Map(Object.entries(states).map(([id, is]) => [task(id), IS[is]]));
const readAt = (seconds: number, question: string): RunState["reviews"][number] =>
  ({ at: at(seconds), question, commit: COMMIT, reviewer: null, file: "/shop/record/r.md", digest: idOf("digest", "b".repeat(64)), result: "pass" });

type Said = Partial<Omit<RunAtAStart, "plan" | "run">> & { readonly states?: Readonly<Record<string, TaskState["is"]>> } & Partial<Omit<RunAtAStart["run"], "tasks">>;
const runAt = (plan: Plan, { states = {}, step = 4, halt = null, reviews = [], ...said }: Said = {}): RunAtAStart => ({
  plan, run: { step, halt, reviews, tasks: tasksAre(states) }, withAnAgent: new Set(), approved: new Set(["plan"]), questions: new Map(), head: "never-run", ofProse: new Set(), isHeldByATestRun: false, decisions: [], ...said,
});
const order = (rows: readonly Row[], said?: Said): readonly TaskStart[] => startOrderOf(runAt(planOf(rows), said));
const idsOf = (starts: readonly TaskStart[]): readonly string[] => starts.map((one) => one.task);
/** The tasks that wait for nothing, in their order. */
const ready = (rows: readonly Row[], said?: Said): readonly string[] => idsOf(order(rows, said).filter(({ waits }) => waits.length === 0));
const waitsIn = (rows: readonly Row[], id: string, said?: Said): readonly TaskWait[] | undefined => order(rows, said).find((one) => one.task === id)?.waits;

type Questions = RunAtAStart["questions"];
type Question = readonly [ReviewQuestion, QuestionNow];
/** Every question covered, but for those that are said. */
const covered = (...but: readonly Question[]): Questions => new Map([...REVIEW_QUESTIONS.map((one): Question => [one, { is: "covered" }]), ...but]);
const ALL_READ = covered();
const HALT: Halt = { at: at(7), words: "stop for now", direction: { how: "permission-prompt", call: idOf("tool-call", "c") } };

// ---- what a task waits for

describe("a task that waits for another", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 4, "build", "T1", "src/b.ts"]];
  for (const [state, starts] of [["pending", false], ["working", false], ["ready", false], ["returned", false], ["landed", true], ["dropped", true]] as const) {
    test(`${starts ? "may start" : "waits"} where the other is ${state}`, () => {
      expect(waitsIn(rows, "T2", { states: { T1: state } })).toEqual(starts ? [] : [{ for: "dependency", dependency: { on: "task", task: T1 }, tasks: [T1] }]);
    });
  }
  test("the order holds only tasks that did not start, each with its place", () => {
    expect(order([...rows, ["T3", 4, "build", "", "src/c.ts"]], { states: { T1: "working" } }).map(({ task: id, place }) => `${id} ${place}`)).toEqual(["T3 1", "T2 2"]);
    expect(idsOf(order(rows, { states: { T1: "landed", T2: "dropped" } }))).toEqual([]);
  });
  test("a task whose agent's entry is open has started, whatever the record says of it", () => {
    expect(idsOf(order(rows, { withAnAgent: new Set([T1]) }))).toEqual(["T2"]);
  });
});

describe("the approvals", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "approval:paint", "src/a.ts"], ["T2", 9, "correction", "", "src/b.ts"]];
  const named = (waits: readonly TaskWait[] | undefined): readonly unknown[] | undefined => waits?.map((one) => (one.for === "dependency" && one.dependency.on === "approval" ? one.dependency.name : one.for));
  test("one that is named holds its task until it is given", () => {
    expect(named(waitsIn(rows, "T1"))).toEqual(["paint"]);
    expect(named(waitsIn(rows, "T1", { approved: new Set(["plan", "paint"]) }))).toEqual([]);
  });
  test("with no approved plan, and before the step of the work, no task starts, of whatever kind", () => {
    expect(named(waitsIn(rows, "T2"))).toEqual([]);
    for (const said of [{ approved: new Set<string>() }, { step: 3 }] as const) {
      expect(named(waitsIn(rows, "T1", said))).toEqual(["paint", "plan"]);
      expect(named(waitsIn(rows, "T2", said))).toEqual(["plan"]);
    }
  });
  const release: readonly Row[] = [["T1", 7, "doc", "", "CHANGELOG.md"], ["T2", 8, "integrate", "", "record/w/m.md"]];
  const ended = { step: 8, head: "passed", questions: ALL_READ } as const;
  test("the release is approved before it is merged, and no longer where its document was dropped", () => {
    expect(named(waitsIn(release, "T2", { ...ended, states: { T1: "landed" } }))).toEqual(["release"]);
    expect(ready(release, { ...ended, states: { T1: "landed" }, approved: new Set(["plan", "release"]) })).toEqual(["T2"]);
    expect(ready(release, { ...ended, states: { T1: "dropped" } })).toEqual(["T2"]);
  });
  test("an approval of the release the plan names itself is waited for whatever became of the document", () => {
    const stated: readonly Row[] = [["T1", 7, "doc", "", "CHANGELOG.md"], ["T2", 8, "integrate", "approval:release", "record/w/m.md"]];
    expect(named(waitsIn(stated, "T2", { ...ended, states: { T1: "dropped" } }))).toEqual(["release"]);
  });
});

test("what is outside the run is never there, for nothing here can see it", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "ext:dns", "src/a.ts"], ["T2", 4, "build", "", "src/b.ts"]];
  expect(ready(rows, { approved: new Set(["plan", "dns"]) })).toEqual(["T2"]);
  expect(waitsIn(rows, "T1")).toEqual([{ for: "dependency", dependency: { on: "outside", name: "dns" }, tasks: [] }]);
});

describe("a task that waits for the code", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 4, "build", "", ".bionic/docs/record/w/a.md"], ["T3", 5, "walk", "", "record/w/w.md"]];
  test("waits for each open task that writes some, and for no other", () => {
    expect(waitsIn(rows, "T3")).toEqual([{ for: "dependency", dependency: { on: "code" }, tasks: [T1] }]);
    expect(ready(rows, { states: { T1: "landed" } })).toEqual(["T2", "T3"]);
  });
});

describe("a review", () => {
  const rows: readonly Row[] = [
    ["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "review", "", "record/w/r.md", { does: "read · questions: adversarial" }], ["T3", 6, "review", "", "record/w/s.md", { does: "read · questions: structure,adversarial" }],
  ];
  const on = (...tasks: readonly TaskId[]): readonly TaskWait[] => [{ for: "dependency", dependency: { on: "code" }, tasks }];
  const landed = { step: 6, states: { T1: "landed" } } as const;
  const adversarialIs = (state: Question[1]): Said => ({ ...landed, questions: covered(["adversarial", state]) });
  test("waits for the open tasks that write code, and then for the review before it that shares a question", () => {
    expect(waitsIn(rows, "T2")).toEqual(on(T1));
    expect(ready(rows, landed)).toEqual(["T2"]);
    expect(waitsIn(rows, "T3", landed)).toEqual(on(T2));
  });
  test("has nothing to read where no code has landed, as where it was all dropped", () => {
    expect(waitsIn(rows, "T2", { step: 6, states: { T1: "dropped" } })).toEqual(on());
    const ofRecords: readonly Row[] = [["T1", 4, "build", "", "record/w/a.md"], ["T2", 6, "review", "", "record/w/r.md", { does: "read · questions: adversarial" }]];
    expect(waitsIn(ofRecords, "T2", landed)).toEqual(on());
  });
  test("that shares no question with another at work starts beside it", () => {
    const apart: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "review", "", "record/w/r.md", { does: "read · questions: adversarial" }], ["T3", 6, "review", "", "record/w/s.md", { does: "read · questions: structure" }]];
    expect(ready(apart, { ...landed, states: { T1: "landed", T2: "working" } })).toEqual(["T3"]);
  });
  test("starts again only where a reading is owed", () => {
    for (const [state, owed] of [
      [{ is: "covered" }, false], [{ is: "not-covered", owes: "release-check" }, false], [{ is: "not-covered", owes: "reading" }, true],
      [{ is: "failing", waits: "fix" }, false], [{ is: "failing", waits: "decision" }, false], [{ is: "failing", waits: "ruling" }, false], [{ is: "failing", waits: "confirming-reading" }, true],
      [{ is: "not-known" }, false],
    ] as const) expect([state, ready(rows, adversarialIs(state)).includes("T2")]).toEqual([state, owed]);
  });
  test("of every question starts again while one of them was never read, and is waited for until each was", () => {
    const whole: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "review", "", "record/w/r.md"], ["T3", 7, "doc", "T2", "docs/b.md"]];
    expect(ready(whole, { ...landed, questions: covered(["evidence", { is: "not-read" }]) })).toEqual(["T2"]);
    expect(ready(whole, { ...landed, questions: ALL_READ })).toEqual(["T3"]);
  });
  test("lets a later one go first once it has nothing to read itself", () => {
    expect(ready(rows, { ...landed, questions: covered(["structure", { is: "not-covered", owes: "reading" }]) })).toEqual(["T3"]);
  });
  test("keeps a later one behind it while nobody knows what its own question came to", () => {
    const owed: Question = ["structure", { is: "not-covered", owes: "reading" }];
    expect(ready(rows, { ...landed, questions: covered(owed, ["adversarial", { is: "failing", waits: "decision" }]) })).toEqual(["T3"]);
    expect(waitsIn(rows, "T3", { ...landed, questions: covered(owed, ["adversarial", { is: "not-known" }]) })).toEqual(on(T2));
  });
  test("is at work from its start until each of its questions was recorded", () => {
    const both: readonly Row[] = rows.filter(([id]) => id !== "T2");
    const started = { step: 6, states: { T1: "landed", T3: "working" } } as const;
    expect(idsOf(order(both, { ...started, reviews: [readAt(99, "structure"), readAt(99, "adversarial")] }))).toEqual([]);
    expect(idsOf(order(both, { ...started, reviews: [readAt(99, "structure"), readAt(110, "adversarial")] }))).toEqual([]);
    expect(idsOf(order(both, { ...started, reviews: [readAt(110, "structure"), readAt(110, "adversarial")] }))).toEqual(["T3"]);
    expect(idsOf(order(both, { ...started, reviews: [readAt(110, "structure"), readAt(110, "adversarial")], withAnAgent: new Set([T3]) }))).toEqual([]);
  });
  test("does not wait for a test before it that waits for the reviews, for then neither would start", () => {
    const before: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "test", "", "tests/last.ts"], ["T3", 8, "review", "", "record/w/r.md", { does: "read · questions: structure" }]];
    expect(ready(before, landed)).toEqual(["T3"]);
    const last: readonly Row[] = [...rows.slice(0, 2), ["T3", 6, "test", "", "tests/last.ts"]];
    expect(ready(last, landed)).toEqual(["T2"]);
    expect(waitsIn(last, "T3", landed)).toEqual([{ for: "dependency", dependency: { on: "reviews" }, tasks: [T2] }]);
  });
});

describe("a task that waits for a review", () => {
  const rows: readonly Row[] = [
    ["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "review", "", "record/w/r.md", { does: "read · questions: structure" }],
    ["T3", 7, "doc", "T2", "docs/b.md"], ["T4", 7, "doc", "T2", "CHANGELOG.md"],
  ];
  const starting = (questions: Questions): readonly string[] => ready(rows, { ofProse: new Set([task("T4")]), step: 7, states: { T1: "landed" }, questions }).filter((id) => id !== "T2");
  test("starts once the review was read and no reading is owed", () => {
    expect(starting(new Map())).toEqual([]);
    expect(starting(new Map([["structure", { is: "covered" }]]))).toEqual(["T3", "T4"]);
    expect(starting(new Map([["structure", { is: "failing", waits: "fix" }]]))).toEqual(["T3", "T4"]);
  });
  test("where it writes prose alone starts once the review was read, whatever landed since", () => {
    expect(starting(new Map([["structure", { is: "not-covered", owes: "reading" }]]))).toEqual(["T4"]);
    expect(starting(new Map([["structure", { is: "not-known" }]]))).toEqual(["T4"]);
    const ofEvery = rows.map((one): Row => (one[0] === "T2" ? ["T2", 6, "review", "", "record/w/r.md"] : one));
    expect(ready(ofEvery, { ofProse: new Set([task("T4")]), step: 7, states: { T1: "landed" }, questions: new Map([["structure", { is: "covered" }]]) })).toEqual(["T2", "T4"]);
  });
});

describe("the last tasks of a run", () => {
  const rows: readonly Row[] = [["T1", 5, "test", "", "record/w/t.md"], ["T2", 6, "review", "", "record/w/r.md"], ["T3", 8, "integrate", "", "record/w/m.md"], ["T4", 9, "close", "", "record/w/c.md"]];
  const on = (id: string, said: Said): readonly unknown[] | undefined => waitsIn(rows, id, said)?.map((one) => (one.for === "dependency" ? [one.dependency.on, ...one.tasks] : one.for));
  const done = { T1: "landed", T2: "landed" } as const;
  test("the merge waits for the full test run, the reviews and its own step", () => {
    expect(on("T3", { states: { T1: "landed" } })).toEqual([["full-test-run"], ["reviews", "T2"], ["earlier-steps"]]);
    expect(on("T3", { states: done, step: 8, head: "passed", questions: ALL_READ })).toEqual([]);
    expect(on("T3", { states: done, step: 8, head: "released-over", questions: ALL_READ })).toEqual([]);
    for (const head of ["failed", "changed-since", "not-known", "run-elsewhere", "never-run"] as const) expect(on("T3", { states: done, step: 8, head, questions: ALL_READ })).toEqual([["full-test-run"]]);
    expect(on("T3", { states: { T2: "landed" }, step: 8, head: "passed", questions: ALL_READ })).toEqual([["full-test-run", "T1"]]);
    expect(on("T3", { states: done, step: 8, head: "passed", questions: covered(["structure", { is: "not-known" }]) })).toEqual([["reviews"]]);
  });
  test("the merge alone waits for the release check too", () => {
    const owed: Said = { states: done, step: 8, head: "passed", questions: covered(["structure", { is: "not-covered", owes: "release-check" }]) };
    expect(on("T3", owed)).toEqual([["reviews"]]);
    const last: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 6, "test", "", "record/w/t.md"]];
    expect(ready(last, { ...owed, states: { T1: "landed" } })).toEqual(["T2"]);
  });
  test("the close-out waits for the merge and for its step", () => {
    expect(on("T4", { states: done, step: 8 })).toEqual([["merge", "T3"], ["earlier-steps"]]);
    expect(on("T4", { states: { ...done, T3: "landed" }, step: 9 })).toEqual([]);
  });
});

describe("two tasks with one file git cannot merge", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "", "src/a.ts, lock.json!"], ["T2", 4, "build", "", "lock.json"], ["T3", 4, "build", "", "src/a.ts"]];
  const held = [{ for: "file", path: "lock.json", task: T1 }] as const;
  test("the later waits while the earlier is at work or has yet to start, and a file git can merge holds nobody", () => {
    expect(waitsIn(rows, "T2")).toEqual(held);
    expect(ready(rows)).toEqual(["T1", "T3"]);
    expect(waitsIn(rows, "T2", { states: { T1: "working" } })).toEqual(held);
    expect(ready(rows, { states: { T1: "landed" } })).toEqual(["T2", "T3"]);
  });
  test("the earlier waits for the later once that one is at work", () => {
    expect(waitsIn(rows, "T1", { states: { T2: "working" } })).toEqual([{ for: "file", path: "lock.json", task: T2 }]);
  });
});

test("an open decision holds the tasks it names, and a halt and a test run that holds the starts hold every one", () => {
  const rows: readonly Row[] = [["T1", 4, "build", "", "src/a.ts"], ["T2", 4, "build", "", "src/b.ts"]];
  expect(ready(rows, { decisions: [{ decision: idOf("decision", "D4"), holds: [T1] }] })).toEqual(["T2"]);
  expect(waitsIn(rows, "T1", { decisions: [{ decision: idOf("decision", "D4"), holds: [T1] }] })).toEqual([{ for: "decision", decision: idOf("decision", "D4") }]);
  expect(order(rows, { halt: HALT }).map(({ waits }) => waits)).toEqual([[{ for: "halt" }], [{ for: "halt" }]]);
  expect(order(rows, { isHeldByATestRun: true }).map(({ waits }) => waits)).toEqual([[{ for: "full-test-run" }], [{ for: "full-test-run" }]]);
});
test("the merge starts no agent, so a test run that holds the starts does not hold it", () => {
  expect(ready([["T1", 8, "integrate", "", "record/w/m.md"]], { step: 8, head: "passed", questions: ALL_READ, isHeldByATestRun: true })).toEqual(["T1"]);
});

// ---- the order

describe("the order", () => {
  const free = (id: string, size: string, needs = ""): Row => [id, 4, "build", needs, `src/${id}.ts`, { size }];
  test("puts first what begins the longest work that waits on it", () => {
    expect(ready([free("T1", "40m"), free("T2", "10m"), free("T3", "35m", "T2")])).toEqual(["T2", "T1"]);
    expect(ready([free("T1", "40m"), free("T2", "10m"), free("T3", "25m", "T2")])).toEqual(["T1", "T2"]);
  });
  test("counts the heaviest of several that wait, and not all of them", () => {
    expect(ready([free("T1", "40m"), free("T2", "10m"), free("T3", "25m", "T2"), free("T4", "25m", "T2")])).toEqual(["T1", "T2"]);
  });
  test("counts nothing that has landed, and nothing for a task that has no minutes", () => {
    expect(ready([free("T1", "40m"), free("T2", "10m"), free("T3", "35m", "T2")], { states: { T3: "landed" } })).toEqual(["T1", "T2"]);
    expect(ready([free("T1", "much"), free("T2", "1m")])).toEqual(["T2", "T1"]);
  });
  test("puts tasks with as much before them by their number, and not by the letters of it or by the table", () => {
    expect(ready([free("T10", "5m"), free("T9", "5m"), free("T2", "5m")])).toEqual(["T2", "T9", "T10"]);
  });
  test("puts what waits behind all that may start", () => {
    expect(idsOf(order([free("T1", "1m"), ["T2", 4, "build", "ext:dns", "src/b.ts", { size: "90m" }]]))).toEqual(["T1", "T2"]);
  });
  test("counts a wait for a file as work that waits", () => {
    expect(ready([["T1", 4, "build", "", "src/a.ts", { size: "20m" }], ["T2", 4, "build", "", "lock.json!", { size: "10m" }], ["T3", 4, "build", "", "lock.json", { size: "30m" }]])).toEqual(["T2", "T1"]);
  });
  test("counts no wait for a file for a task at work, which waits for nothing more", () => {
    const rows: readonly Row[] = [free("T1", "60m"), free("T2", "30m"), ["T3", 4, "build", "T2", "lock.json!", { size: "20m" }], ["T4", 4, "build", "", "lock.json", { size: "90m" }]];
    expect(ready(rows, { states: { T4: "working" } })).toEqual(["T1", "T2"]);
    expect(ready(rows)).toEqual(["T2", "T1"]);
  });
  test("is the choice of its rule", () => {
    const run = runAt(planOf([free("T2", "5m"), free("T1", "5m")]));
    expect(orderOfTaskStarts.decide(run)).toEqual(startOrderOf(run));
    expect(idsOf(orderOfTaskStarts.decide(run))).toEqual(["T1", "T2"]);
  });
});
tried.add("order-of-task-starts");

// ---- who starts now

describe("the tasks that start now", () => {
  const plan = planOf([
    ["T1", 4, "build", "", "src/a.ts"], ["T2", 4, "build", "", "src/b.ts"], ["T3", 5, "verify", "", "record/w/v.md"], ["T4", 5, "verify", "", "tests/v.ts"], ["T5", 8, "integrate", "", "record/w/m.md"], ["T6", 4, "build", "ext:dns", "src/c.ts"],
  ]);
  const starts: readonly TaskStart[] = ["T1", "T3", "T5", "T2", "T4", "T6"].map((id, place) => ({ task: task(id), place: place + 1, waits: id === "T6" ? [{ for: "halt" }] : [] }));
  const now = (places: number | null): readonly string[] => tasksToStartNow({ plan, order: starts, places }).map(({ task: id, by }) => `${id} ${by}`);
  test("are all that wait for nothing where nobody limits the writing agents, each with who does it", () => {
    expect(now(null)).toEqual(["T1 writing-agent", "T3 read-only-agent", "T5 orchestrator", "T2 writing-agent", "T4 writing-agent"]);
  });
  test("are as many of those that write as have a place, in the order, and every one that does not", () => {
    expect(now(1)).toEqual(["T1 writing-agent", "T3 read-only-agent", "T5 orchestrator"]);
    expect(now(0)).toEqual(["T3 read-only-agent", "T5 orchestrator"]);
  });
  test("are the choice of their rule", () => expect(tasksThatStartNow.decide({ plan, order: starts, places: 1 })).toEqual(tasksToStartNow({ plan, order: starts, places: 1 })));
  tried.add("tasks-that-start-now");

  test("the places are what the smaller of two limits leaves, and none is less than nothing", () => {
    expect(writersFree({ allowed: null, atWork: 9, beforeTheTestRun: null })).toBeNull();
    expect(writersFree({ allowed: { atMost: 3, by: "scale" }, atWork: 1, beforeTheTestRun: null })).toBe(2);
    expect(writersFree({ allowed: { atMost: 3, by: "scale" }, atWork: 5, beforeTheTestRun: 2 })).toBe(0);
    expect(writersFree({ allowed: null, atWork: 2, beforeTheTestRun: 2 })).toBe(2);
    expect(writersFree({ allowed: { atMost: 3, by: "scale" }, atWork: 2, beforeTheTestRun: 2 })).toBe(1);
    expect(writersFree({ allowed: { atMost: 9, by: "scale" }, atWork: 2, beforeTheTestRun: 0 })).toBe(0);
  });
  test("a number the principal set stands over the scale's, and a scale may set none", () => {
    expect(writingAgentsAllowed.decide({ set: null, scale: "task" })).toEqual({ atMost: 3, by: "scale" });
    expect(writingAgentsAllowed.decide({ set: 5, scale: "task" })).toEqual({ atMost: 5, by: "principal" });
    expect(writingAgentsAllowed.decide({ set: null, scale: "wave" })).toBeNull();
    expect(writingAgentsAllowed.decide({ set: null, scale: null })).toBeNull();
  });
  tried.add("writing-agents-allowed");
});

// ---- the role of a task

describe("role-of-a-task", () => {
  const roleOf = (kind: string, does = "dig", ...settings: readonly string[]): string | null => {
    const one = planOf([["T1", 6, kind, "", "src/a.ts", { does }]], ...settings).tasks.get(T1);
    if (one === undefined) throw new Error("no task");
    return roleOfATask.decide({ task: one, rigor: settings.length > 0 ? "single" : "double" });
  };
  test("goes by how complex the task is said to be where its kind may be either", () => {
    for (const kind of ["build", "test", "prototype", "correction"]) {
      expect([roleOf(kind), roleOf(kind, "dig · complexity: standard"), roleOf(kind, "dig · complexity: complex")]).toEqual([null, "implementor", "senior-implementor"]);
    }
  });
  test("goes by the kind of any other", () => {
    for (const [kind, role] of [["verify", "implementor"], ["walk", "implementor"], ["integrate", "implementor"], ["close", "implementor"], ["doc", "senior-implementor"]] as const) expect(roleOf(kind)).toBe(role);
  });
  test("of a review is the one that reads each of its questions, and none where they are two roles'", () => {
    expect(roleOf("review", "read · questions: evidence")).toBe("auditor");
    expect(roleOf("review", "read · questions: structure,adversarial")).toBe("critic");
    expect(roleOf("review", "read · questions: evidence,structure")).toBeNull();
    expect(roleOf("review")).toBeNull();
    expect(roleOf("review", "read", "release: 1.0.0")).toBe("critic");
  });
});
tried.add("role-of-a-task");

// ---- one start

const start = (...waits: readonly TaskWait[]): TaskStart & Pick<Task, "kind"> => ({ task: T2, place: 1, waits, kind: "build" });
const FOR_THE_MERGE: TaskWait = { for: "dependency", dependency: { on: "merge" }, tasks: [T3] };
const NONE = { task: "T2", tasks: [], outside: [], decisions: [], files: [], also: [] };
rule(noStartBeforeItsWaitsAreMet, wordings["no-start-before-its-waits-are-met"], [
  ["a task that waits for another", start({ for: "dependency", dependency: { on: "task", task: T1 }, tasks: [T1] }), { ...NONE, tasks: ["T1"] }, ["T2", "T1 has landed"]],
  ["a task that waits for the code of two", start({ for: "dependency", dependency: { on: "code" }, tasks: [T1, T3] }, { for: "dependency", dependency: { on: "task", task: T1 }, tasks: [T1] }), { ...NONE, tasks: ["T1", "T3"] }, ["T1, T3 have landed"]],
  ["a review with nothing to read", start({ for: "dependency", dependency: { on: "code" }, tasks: [] }), { ...NONE, also: ["code"] }, ["no code that was not read"]],
  ["a task before the plan was approved", start({ for: "dependency", dependency: { on: "approval", name: "plan" }, tasks: [] }), { ...NONE, also: ["approved-plan"] }, ["the plan is approved"]],
  ["a task that waits for something outside", start({ for: "dependency", dependency: { on: "outside", name: "dns" }, tasks: [] }), { ...NONE, outside: ["dns"] }, ["dns", "outside the run"]],
  ["a task a decision holds", start({ for: "decision", decision: idOf("decision", "D4") }), { ...NONE, decisions: ["D4"] }, ["D4"]],
  ["a close-out before the merge", { ...start(FOR_THE_MERGE), kind: "close-out" }, { ...NONE, tasks: ["T3"] }, ["T3 has landed"]],
  ["a correction that waits for another task too", { ...start(FOR_THE_MERGE, { for: "dependency", dependency: { on: "task", task: T1 }, tasks: [T1] }), kind: "correction" }, { ...NONE, tasks: ["T1"] }, ["T1 has landed"]],
  ["a task whose file another writes", start({ for: "file", path: "lock.json", task: T3 }), { ...NONE, files: ["lock.json (T3)"] }, ["lock.json (T3)", "git cannot merge"]],
  ["the last task of a run", start(
    { for: "dependency", dependency: { on: "full-test-run" }, tasks: [] }, { for: "dependency", dependency: { on: "reviews" }, tasks: [] }, { for: "dependency", dependency: { on: "merge" }, tasks: [] }, { for: "dependency", dependency: { on: "earlier-steps" }, tasks: [] },
  ), { ...NONE, also: ["full-test-run", "reviews", "merge", "earlier-steps"] }, ["full test run", "reviews", "merge", "step"]],
], [
  ["a task that waits for nothing", start()],
  ["a correction whose merge is not recorded, on which another rule speaks", { ...start(FOR_THE_MERGE), kind: "correction" }],
  ["what another rule speaks on", start({ for: "halt" }, { for: "full-test-run" }, { for: "dependency", dependency: { on: "approval", name: "paint" }, tasks: [] })],
]);

rule(noStartUnderAHalt, wordings["no-start-under-a-halt"], [["a start while the principal's halt stands", { halt: HALT }, { words: "stop for now", at: HALT.at }, ["stop for now", HALT.at]]], [["a start with no halt", { halt: null }]]);

rule(noMoreWritingAgentsThanAllowed, wordings["no-more-writing-agents-than-allowed"], [
  ["one more than the scale allows", { writes: true, allowed: { atMost: 2, by: "scale" }, atWork: ["ada", "bob"] }, { atMost: 2, by: "scale", atWork: ["ada", "bob"] }, ["2 writing agents", "the plan's scale", "ada, bob"]],
  ["one more than the principal allows", { writes: true, allowed: { atMost: 1, by: "principal" }, atWork: ["ada"] }, { atMost: 1, by: "principal", atWork: ["ada"] }, ["1 writing agent ", "the principal"]],
], [
  ["one that is not too many", { writes: true, allowed: { atMost: 2, by: "scale" }, atWork: ["ada"] }],
  ["one that only reads", { writes: false, allowed: { atMost: 1, by: "scale" }, atWork: ["ada"] }],
  ["any where nobody set a number", { writes: true, allowed: null, atWork: ["ada", "bob", "cyd"] }],
]);

const reviewed = (kind: string, does: string) => {
  const one = planOf([["T2", 6, kind, "", "record/w/r.md", { does }]]).tasks.get(T2);
  if (one === undefined) throw new Error("no task");
  return one;
};
const UNRECORDED = [{ question: "structure", file: "record/w/s.md" }, { question: "evidence", file: "record/w/e.md" }] as const;
rule(noSecondReaderOfAnUnrecordedReview, wordings["no-second-reader-of-an-unrecorded-review"], [
  ["a review whose question was read and not recorded", { task: reviewed("review", "read · questions: structure"), unrecorded: UNRECORDED }, { task: "T2", questions: ["structure"], files: ["record/w/s.md"] }, ["T2", "structure", "record/w/s.md", "Record"]],
  ["a review of every question", { task: reviewed("review", "read"), unrecorded: UNRECORDED }, { task: "T2", questions: ["structure", "evidence"], files: ["record/w/s.md", "record/w/e.md"] }, ["record/w/s.md, record/w/e.md"]],
], [
  ["a review of another question", { task: reviewed("review", "read · questions: adversarial"), unrecorded: UNRECORDED }],
  ["a task that is no review", { task: reviewed("build", "dig"), unrecorded: UNRECORDED }],
]);

rule(taskTellsItsRole, wordings["task-tells-its-role"], [
  ["a task of which nobody said how complex it is", { task: reviewed("build", "dig"), rigor: "double", named: null }, { task: "T2", kind: "build", roles: ["implementor", "senior-implementor"] }, ["T2", "complexity:", "implementor, senior-implementor"]],
  ["a review two roles would read", { task: reviewed("review", "read · questions: evidence,structure"), rigor: "double", named: null }, { task: "T2", kind: "review", roles: ["auditor", "critic"] }, ["T2", "auditor, critic", "one role"]],
  ["a review of a plan with no rigor", { task: reviewed("review", "read"), rigor: null, named: null }, { task: "T2", kind: "review", roles: [] }, ["T2", "rigor"]],
], [
  ["a task that says how complex it is", { task: reviewed("build", "dig · complexity: standard"), rigor: "double", named: null }],
  ["a start that names a role", { task: reviewed("build", "dig"), rigor: "double", named: "implementor" }],
]);

rule(noCorrectionBeforeTheMerge, wordings["no-correction-before-the-merge"], [
  ["a correction whose merge was not seen", { task: reviewed("correction", "dig"), merge: "not-seen" }, { task: "T2", merge: "not-seen" }, ["T2", "has not got the merge"]],
  ["a correction whose merge could not be read", { task: reviewed("correction", "dig"), merge: "not-known" }, { task: "T2", merge: "not-known" }, ["could not be read"]],
  ["a correction of a plan that names no branch for the release", { task: reviewed("correction", "dig"), merge: "no-branch" }, { task: "T2", merge: "no-branch" }, ["integration-branch"]],
], [
  ["a correction after the merge", { task: reviewed("correction", "dig"), merge: "seen" }],
  ["any other task before it", { task: reviewed("build", "dig"), merge: "not-seen" }],
]);

describe("the rules of this part", () => {
  test("each has its cases here, and the module gives it out", () => {
    expect([...tried].toSorted()).toEqual(startRules.map(({ name }) => name).toSorted());
    expect(startRules.filter((one) => !rules.includes(one))).toEqual([]);
  });
  test("the principal may go over each refusal but a halt of their own, and those whose way out is one act of the orchestrator's", () => {
    expect(startRules.flatMap((one): readonly string[] => ("override" in one && one.override === "never" ? [one.name] : []))).toEqual([
      "no-start-under-a-halt", "no-second-reader-of-an-unrecorded-review", "task-tells-its-role", "no-correction-before-the-merge",
    ]);
  });
});

// ---- the places of the shell

describe("the places of the shell", () => {
  const places = placesOf("admission");
  /** What is decided of slots, of the machine's room and of heavy commands has rules of its own. */
  const OF_ROOM = /^(?:hooks\/poker\/roster|payload\/scripts\/booked|payload\/scripts\/lib\/(?:gate|resources|suite|walls))\.sh$/;
  const isOfRoom = ({ file, line }: Place): boolean => OF_ROOM.test(file) || (file === "hooks/session-poker.sh" && (line < 880 || line > 1700)) || (file === "payload/scripts/lib/fill.sh" && line === 318);
  const ofStarts = places.filter((place) => !isOfRoom(place));
  test("each place on the order of starts is carried", () => {
    expect(ofStarts).toHaveLength(94);
    expect(faultsIn(ofStarts, allRules)).toEqual([]);
  });
  test("a carrier that says nothing is told of", () => {
    const [place] = ofStarts;
    if (place === undefined) throw new Error("no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});

test("a task that was begun waits for its agent until one was started for it, and another task's agent does not count", () => {
  const [one, two, three] = [idOf("task", "T1"), idOf("task", "T2"), idOf("task", "T3")];
  expect(withoutAgentYet([one, two], [{ task: two }, { task: three }, { task: null }])).toEqual([one]);
  expect(withoutAgentYet([], [{ task: one }])).toEqual([]);
});
