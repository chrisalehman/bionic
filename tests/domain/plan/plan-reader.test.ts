// The plan as a person wrote it: what each setting of its header and each cell of its tasks says, which words are a fault, and what a
// plan's scale and its silence about the full test runs set.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { filesNamedBy, unmergeableOf } from "../../../payload/ts/domain/plan/files.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import { questionsOf } from "../../../payload/ts/domain/plan/readers.ts";
import { rules } from "../../../payload/ts/domain/plan/rules.ts";
import { isBuilding, STEP_OF_THE_PLAN, STEP_OF_THE_WORK } from "../../../payload/ts/domain/plan/steps.ts";
import type { AllowanceName, FullTestRuns, Plan, PlanFault, PlanHeader, PlanReading, ReviewQuestion, Scale, Step, Task, TaskKind } from "../../../payload/ts/domain/plan/types.ts";
import { ALLOWANCES, GROWTH_LIMITS, headSettings, SCALES, STEPS } from "../../../payload/ts/formats/documents/head.ts";
import { COMPLEXITIES, KINDS, REVIEW_QUESTIONS, TASK_COLUMNS } from "../../../payload/ts/formats/documents/tasks-table.ts";
import { documentOf } from "../../formats/documents/reading.ts";

// ---- a plan made for a test

type Cells = Partial<Record<(typeof TASK_COLUMNS)[number], string>>;
const SOUND: Cells = { id: "T1", step: "4", kind: "build", task: "Dig the pond", size: "30" };
/** A plan with the lines given in its head and a row for each of the tasks given. What a row does not give is as in a sound one. */
function planText(head: readonly string[], rows: readonly Cells[], columns: readonly string[] = TASK_COLUMNS): string {
  const row = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const written = rows.map((cells) => new Map(Object.entries({ ...SOUND, ...cells }))).map((cells) => columns.map((column) => cells.get(column) ?? ""));
  return ["---", ...head, "---", "## Tasks", "", row(columns), row(columns.map(() => "---")), ...written.map(row), ""].join("\n");
}
const reading = (head: readonly string[], rows: readonly Cells[] = [], columns?: readonly string[]): PlanReading => readPlan(documentOf(planText(head, rows, columns)));
const planOf = (one: PlanReading): Plan => (one.valid ? one.plan : one.sound);
const faultsOf = (one: PlanReading): readonly PlanFault[] => (one.valid ? [] : one.faults);
const header = (...head: readonly string[]): PlanHeader => planOf(reading(head)).header;
/** The one task of a plan that is valid. */
function taskOf(cells: Cells, ...others: readonly Cells[]): Task {
  const one = reading([], [cells, ...others]);
  expect(faultsOf(one)).toEqual([]);
  const [task] = planOf(one).tasks.values();
  if (task === undefined) throw new Error("the plan has no task");
  return task;
}
/** The line of the first row: after the two edges of the head stand the heading, an empty line and the table's two lines. */
const FIRST_ROW = 7;

describe("the header of a plan", () => {
  test("each setting is read into the member that means it", () => {
    const said = [
      "intent: tune", "rigor: single", "scale: wave", "epic: 07-orchard", "wave: 02-pond", "base-sha: 0a1b2c3", "working-branch: wave/02-pond", "integration-branch: main",
      "requirements: requirements/07-orchard/wave-02.md", "spec: specs/07-orchard/wave-02.spec.md", "release: 1.4.0", "walk: exempt", "architecture: required", "regression: 12", "deploy_target: none",
      "passes: 2", "overrun-code: 1,200", "overrun-comment: 0", "overrun-tests: 300", "overrun-tools: 40", "live-spend: 25", "goals: Dry · under 5 min (run log)",
    ];
    const one = reading(said);
    expect(faultsOf(one)).toEqual([]);
    expect(planOf(one).header).toEqual({
      intent: "tune", rigor: "single", scale: "wave", epic: "07-orchard", wave: "02-pond", base: "0a1b2c3", workingBranch: "wave/02-pond", integrationBranch: "main",
      requirements: "requirements/07-orchard/wave-02.md", design: "specs/07-orchard/wave-02.spec.md", release: "1.4.0", walk: "exempt", architecture: "required",
      fullTestRuns: { when: "after-landings", count: 12 }, deployTarget: "none",
      allowances: { code: 1200, comment: 0, tests: 300, tools: 40, "review-passes": 2, "live-spend": 25 },
      goals: [{ theme: "Dry", measure: "under 5 min", readFrom: "run log" }],
    });
  });

  test("a setting the header does not say is null, and that is no fault of the reading", () => {
    const one = reading([]);
    expect(one.valid).toBe(true);
    const { allowances, goals, ...others } = planOf(one).header;
    expect(Object.values(others).length).toBe(15);
    expect(new Set(Object.values(others))).toEqual(new Set([null]));
    expect(Object.keys(allowances).sort()).toEqual(ALLOWANCES.filter((name) => name !== "landing-size").sort());
    expect(new Set(Object.values(allowances))).toEqual(new Set([null]));
    expect(goals).toEqual([]);
  });

  test("of two lines of one setting the first stands, and the second is no fault of the reading", () => {
    const one = reading(["scale: epic", "scale: task", "overrun-code: 1", "overrun-code: 2", "working-branch: a", "working-branch: b"]);
    expect(one.valid).toBe(true);
    expect(planOf(one).header).toMatchObject({ scale: "epic", workingBranch: "a", allowances: { code: 1 } });
    const wrong = reading(["scale: waves", "scale: task", "overrun-code: many", "overrun-code: 2"]);
    expect(faultsOf(wrong)).toEqual(([["scale", "waves", 2], ["overrun-code", "many", 4]] as const).map(([setting, found, line]) => ({ line, in: { part: "header", setting }, why: "not-understood", found })));
    expect(planOf(wrong).header).toMatchObject({ scale: null, allowances: { code: null } });
  });

  test.each([
    ["wave/02-pond", "wave/02-pond"], ["wave/02-pond since Monday", "wave/02-pond"], ["\"'main'\"", "main"], ["\"main\" too", "main"], ["'main", "main"], ["\"\"", null],
  ])("a branch %p is its first word without a quotation mark on either side: %p", (words, branch) => {
    expect(header(`working-branch: ${words}`, `integration-branch: ${words}`)).toMatchObject({ workingBranch: branch, integrationBranch: branch });
  });

  test.each<readonly [string, FullTestRuns | null]>([
    ["no", { when: "never" }], ["end", { when: "end" }], ["yes", { when: "after-landings", count: 10 }], ["1", { when: "after-landings", count: 1 }], ["9999", { when: "after-landings", count: 9999 }], ["", null],
  ])("`regression: %s` is read as %p", (words, runs) => {
    expect(header(`regression: ${words}`).fullTestRuns).toEqual(runs);
  });

  test("each goal has a theme, and a measure and a place to read it where the plan says so", () => {
    expect(header("goals: Dry · under 5 min (run log) ; Wet;; Deep · (a) two (b)(record/deep.md)", "goals: Late · none ()").goals).toEqual([
      { theme: "Dry", measure: "under 5 min", readFrom: "run log" },
      { theme: "Wet", measure: null, readFrom: null },
      { theme: "Deep", measure: "(a) two (b)", readFrom: "record/deep.md" },
      { theme: "Late", measure: "none", readFrom: "" },
    ]);
  });

  test.each([
    ["intent", "built"], ["rigor", "Double"], ["scale", "waves"], ["walk", "no"], ["architecture", "maybe"], ["regression", "010"],
    ["passes", "two"], ["overrun-code", "1.5"], ["overrun-comment", "-1"], ["overrun-tests", "100 lines"], ["overrun-tools", ",,"], ["live-spend", "$5"],
  ])("`%s: %s` is no value: the setting is null and the reading has a fault at its line", (setting, words) => {
    const one = reading(["epic: none", `${setting}: ${words}`]);
    expect(faultsOf(one)).toEqual([{ line: 3, in: { part: "header", setting }, why: "not-understood", found: words }]);
    const { intent, rigor, scale, walk, architecture, fullTestRuns, allowances } = planOf(one).header;
    expect(new Set([intent, rigor, scale, walk, architecture, fullTestRuns, ...Object.values(allowances)])).toEqual(new Set([null]));
  });

  test("an allowance whose setting says nothing is missing, where any other setting that says nothing is as one that is not there", () => {
    expect(faultsOf(reading(["passes:", "overrun-code: \"\""]))).toEqual(["passes", "overrun-code"].map((setting, at) => ({ line: at + 2, in: { part: "header", setting }, why: "missing", found: null })));
    expect(faultsOf(reading(["intent:", "scale:", "regression:", "working-branch:"]))).toEqual([]);
  });
});

describe("the tasks of a plan", () => {
  test("a task has what its nine cells say", () => {
    expect<unknown>(taskOf({ id: "T12", step: "4", kind: "doc", task: "Write the page · complexity: complex", deps: "T2, approval:plan, ext:dns", size: "45 min", serves: "`AC-1.1`, REQ-7 AC-2.1", files: "`docs/a.md`, ./docs/list.tsv!", artifact: "`.bionic/docs/record/w/T12.md`" }, { id: "T2" })).toEqual({
      id: "T12", step: 4, kind: "document", does: "Write the page · complexity: complex", needs: [{ on: "task", task: "T2" }, { on: "approval", name: "plan" }, { on: "outside", name: "dns" }],
      minutes: 45, serves: ["AC-1.1", "REQ-7", "AC-2.1"], files: [{ path: "docs/a.md", mergeable: true }, { path: "docs/list.tsv", mergeable: false }], artifact: "record/w/T12.md", complexity: "complex",
    });
  });

  test("tasks stand in the order of their rows, by their ids", () => {
    const { tasks: all } = planOf(reading([], [{ id: "T3" }, { id: "T1" }, { id: "T20" }]));
    expect<unknown>([...all].map(([id, { id: own }]) => [id, own])).toEqual([["T3", "T3"], ["T1", "T1"], ["T20", "T20"]]);
  });

  test("a column is found by its name wherever it stands, one that says nothing of a task is not read, and of two of one name the first counts, but of two sizes the last", () => {
    const columns = ["status", ...TASK_COLUMNS.toReversed(), "Size", "Task", "notes"];
    const one = reading([], [{ size: "7", ...{ status: "done", Size: "9", Task: "Fill it", notes: "x" } }], columns);
    expect(one.valid).toBe(true);
    expect([...planOf(one).tasks.values()]).toMatchObject([{ id: "T1", step: 4, minutes: 9, does: "Dig the pond" }]);
  });

  test("a plan with no table of tasks has none, which is no fault of the reading: at one scale it owes none", () => {
    for (const text of ["---\nscale: task\n---\n", "---\nscale: task\n---\n## Tasks\n\nDig.\n"]) {
      const one = readPlan(documentOf(text));
      expect([one.valid, planOf(one).tasks.size, planOf(one).header.scale]).toEqual([true, 0, "task"]);
    }
  });

  test.each(Object.entries(KINDS))("the kind `%s` is read as %p", (word, kind) => {
    expect(taskOf({ kind: word, step: "8" }).kind).toBe(kind);
  });

  test.each([["3", 3], ["9", 9], ["05", 5]])("the step %p is %p", (words, step) => {
    expect<number>(taskOf({ step: words }).step).toBe(step);
  });

  test.each([["30", 30], ["30m", 30], ["5-10", 5], ["~30", null], ["", null], ["-", null], ["small 30", null]])("the size %p is %p minutes", (size, minutes) => {
    expect(taskOf({ size }).minutes).toBe(minutes);
  });

  test.each<readonly [string, string, Task["complexity"]]>([
    ["the last mark of several", "a complexity: complex, no: complexity:standard", "standard"], ["a word that is neither", "complexity: hard", null], ["a longer word", "complexity: complexes", null],
    ["a mark inside another word", "no-complexity: complex", null], ["no mark", "complex", null], ["a mark that begins the cell", "complexity:  standard work", "standard"],
  ])("how complex a task is: %s", (_, task, complexity) => {
    expect(taskOf({ task }).complexity).toBe(complexity);
  });

  test.each<readonly [string, string, readonly ReviewQuestion[] | null]>([
    ["one", "Read it · questions: evidence", ["evidence"]], ["several, ended by the next mark", "Read it · questions: structure,adversarial · whole", ["structure", "adversarial"]],
    ["none", "Read it", null], ["a mark with no blank before its words, which deals nothing", "Read it · questions:evidence", null],
  ])("the questions a review is dealt: %s", (_, task, questions) => {
    expect(taskOf({ kind: "review", step: "6", task })).toMatchObject({ kind: "review", questions });
  });

  test.each<readonly [string, string, Task["files"]]>([
    ["a word with no mark of a path is none", "none, README", []], ["words with a blank between are none", "the a/b.md page", []], ["a pattern is one", "src/*.ts, ?", [{ path: "src/*.ts", mergeable: true }, { path: "?", mergeable: true }]],
    ["one mark of a file git cannot merge is taken off", "a.lock!!", [{ path: "a.lock!", mergeable: false }]], ["empty ones are left out", ",, a.md ,", [{ path: "a.md", mergeable: true }]],
  ])("the files of a task: %s", (_, files, paths) => {
    expect(taskOf({ files }).files).toEqual(paths);
  });

  test.each([["none", null], ["-", null], ["", null], ["./tests/a.test.ts", "tests/a.test.ts"], ["./.bionic/docs/record/a.md", "record/a.md"]])("the artifact %p is %p", (artifact, path) => {
    expect(taskOf({ artifact }).artifact).toBe(path);
  });

  test.each([["none of a letter or a digit", "-"], ["nothing", ""], ["empty ones", ", ,-,"]])("a task waits for nothing where its cell holds %s", (_, deps) => {
    expect(taskOf({ deps }).needs).toEqual([]);
  });
});

test("the work of a run has begun once its plan is approved and its step is reached", () => {
  expect(isBuilding({ step: STEP_OF_THE_WORK, planIsApproved: true })).toBe(true);
  expect([isBuilding({ step: STEP_OF_THE_PLAN, planIsApproved: true }), isBuilding({ step: STEP_OF_THE_WORK, planIsApproved: false })]).toEqual([false, false]);
});

test("a review answers the questions it names, and all of them where it names none", () => {
  expect(questionsOf({ questions: ["structure"] })).toEqual(["structure"]);
  expect(questionsOf({ questions: null })).toEqual(REVIEW_QUESTIONS);
});

test("of the files two tasks share the first that git cannot merge is given, whichever of them marks it", () => {
  const [merges, one, other] = [{ path: "src/a.ts", mergeable: true }, { path: "b.lock", mergeable: false }, { path: "b.lock", mergeable: true }];
  expect(unmergeableOf({ files: [merges, one] }, { files: [merges, other] })).toEqual([one, other]);
  expect(unmergeableOf({ files: [other] }, { files: [one] })).toEqual([other, one]);
  expect(unmergeableOf({ files: [merges, other] }, { files: [merges, other] })).toBeNull();
});

test("a task names the file that shows it was done and each it writes, as its row has them", () => {
  const files = [{ path: "src/a.ts", mergeable: true }, { path: "record/w/a.log", mergeable: false }];
  expect(filesNamedBy({ artifact: "record/w/t1.md", files })).toEqual(["record/w/t1.md", "src/a.ts", "record/w/a.log"]);
  expect(filesNamedBy({ artifact: null, files })).toEqual(["src/a.ts", "record/w/a.log"]);
});

describe("the faults of the tasks", () => {
  const inTask = (task: string, column: string | null, why: PlanFault["why"], found: string | null, line = FIRST_ROW): PlanFault => ({ line, in: { part: "task", task, column }, why, found });
  const sound = (one: PlanReading): readonly string[] => [...planOf(one).tasks.keys()];

  test.each<readonly [string, Cells, readonly PlanFault[]]>([
    ["an id of another form", { id: "one" }, [inTask("one", "id", "not-understood", "one")]],
    ["a step below the third", { step: "2" }, [inTask("T1", "step", "not-understood", "2")]],
    ["a step above the ninth", { step: "10" }, [inTask("T1", "step", "not-understood", "10")]],
    ["a step in words", { step: "4a" }, [inTask("T1", "step", "not-understood", "4a")]],
    ["no step", { step: "" }, [inTask("T1", "step", "missing", null)]],
    ["a kind there is none of", { kind: "Build" }, [inTask("T1", "kind", "not-understood", "Build")]],
    ["a kind as it is called elsewhere", { kind: "close-out" }, [inTask("T1", "kind", "not-understood", "close-out")]],
    ["a kind that is a name of the language", { kind: "toString" }, [inTask("T1", "kind", "not-understood", "toString")]],
    ["no kind", { kind: "" }, [inTask("T1", "kind", "missing", null)]],
    ["a wait for no task of the table", { deps: "T9, ext:, approval:, `T1`" }, ["T9", "ext:", "approval:", "`T1`"].map((found) => inTask("T1", "deps", "names-nothing", found))],
    ["a question there is none of", { kind: "review", task: "a · questions: evidence,style" }, [inTask("T1", "task", "not-understood", "evidence,style")]],
    ["a question twice", { kind: "review", task: "a · questions: evidence,evidence" }, [inTask("T1", "task", "not-understood", "evidence,evidence")]],
    ["questions with a blank between", { kind: "review", task: "a · questions: evidence, structure · b" }, [inTask("T1", "task", "not-understood", "evidence, structure")]],
    ["a mark with no question", { kind: "review", task: "a · questions:" }, [inTask("T1", "task", "not-understood", "")]],
    ["questions of a task that is no review", { task: "a · questions: evidence" }, [inTask("T1", "task", "out-of-place", "evidence")]],
    ["several at once, in the order of the columns", { step: "", kind: "x", deps: "T9" }, [inTask("T1", "step", "missing", null), inTask("T1", "kind", "not-understood", "x"), inTask("T1", "deps", "names-nothing", "T9")]],
  ])("%s: the fault is named, and the task is not among the sound ones", (_, cells, faults) => {
    const one = reading([], [cells, { id: "T2" }]);
    expect(faultsOf(one)).toEqual(faults);
    expect(sound(one)).toEqual(["T2"]);
  });

  test("an id given twice is a fault of the second row once, and neither row is sound", () => {
    const one = reading([], [{ id: "T1" }, { id: "T2", deps: "T1" }, { id: "T1" }, { id: "T1" }]);
    expect(faultsOf(one)).toEqual([inTask("T1", "id", "given-twice", "T1", FIRST_ROW + 2)]);
    expect(sound(one)).toEqual(["T2"]);
  });

  test("a row with more cells than columns is a fault, its cells are not read, and another task may still wait for it", () => {
    const one = reading([], [{ id: "T1", step: "4 | 5" }, { id: "T2", deps: "T1" }]);
    expect(faultsOf(one)).toEqual([inTask("T1", null, "not-understood", null)]);
    expect(sound(one)).toEqual(["T2"]);
  });

  test("a wait for a row whose id is no id names a row, and the task is not among the sound ones, since what it waits for is no task", () => {
    const one = reading([], [{ id: "pond.1" }, { id: "T2", deps: "pond.1" }]);
    expect(faultsOf(one)).toEqual([inTask("pond.1", "id", "not-understood", "pond.1")]);
    expect(sound(one)).toEqual([]);
  });

  test("a column that is missing is a fault of the table's line, and every task lacks what it would say", () => {
    const without = (...gone: readonly string[]): PlanReading => reading([], [{}], TASK_COLUMNS.filter((column) => !gone.includes(column)));
    expect(faultsOf(without("step", "files"))).toEqual([...["step", "files"].map((column) => ({ line: FIRST_ROW - 2, in: { part: "tasks", column }, why: "missing", found: null }) as const), inTask("T1", "step", "missing", null)]);
    // What a task leaves is said by its files too, so a table may have no column for it.
    expect(faultsOf(without("artifact"))).toEqual([]);
  });

  test("with a fault in the header and one in the tasks, what is sound of each is there", () => {
    const one = reading(["intent: built", "rigor: double"], [{ kind: "x" }, { id: "T2" }]);
    expect(faultsOf(one).map((fault) => fault.in.part)).toEqual(["header", "task"]);
    expect([planOf(one).header.rigor, sound(one)]).toEqual(["double", ["T2"]]);
  });
});

describe("the closed lists of a plan", () => {
  test("the type of each is taken from its list, and the growth limits are those the head has a setting for", () => {
    expectTypeOf<Step>().toEqualTypeOf<0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9>();
    expectTypeOf<AllowanceName>().toEqualTypeOf<"code" | "comment" | "tests" | "tools" | "landing-size" | "review-passes" | "live-spend">();
    expectTypeOf<ReviewQuestion>().toEqualTypeOf<"evidence" | "adversarial" | "structure">();
    expectTypeOf<TaskKind>().toEqualTypeOf<"build" | "test" | "verify" | "walk" | "review" | "document" | "integrate" | "close-out" | "correction" | "prototype">();
    expect(STEPS).toEqual([0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect([...ALLOWANCES]).toEqual(["code", "comment", "tests", "tools", "landing-size", "review-passes", "live-spend"]);
    expect<readonly string[]>(GROWTH_LIMITS.map((limit) => `overrun-${limit}`)).toEqual(Object.keys(headSettings).filter((key) => key.startsWith("overrun-")));
    expect(REVIEW_QUESTIONS).toEqual(["evidence", "adversarial", "structure"]);
    expectTypeOf<Task["complexity"]>().toEqualTypeOf<"standard" | "complex" | null>();
    expect(COMPLEXITIES).toEqual(["standard", "complex"]);
  });
});

// ---- the rules

/** The rule of a name, as its list has it. */
function rule<const Name extends (typeof rules)[number]["name"]>(name: Name): Extract<(typeof rules)[number], { readonly name: Name }> {
  const found = rules.find((one): one is Extract<(typeof rules)[number], { readonly name: Name }> => one.name === name);
  if (found === undefined) throw new Error(`there is no rule ${name}`);
  return found;
}

describe("scale-sets-the-work", () => {
  const { decide } = rule("scale-sets-the-work");
  test.each<readonly [Scale, ReturnType<typeof decide>]>([
    ["task", { monitored: false, rigor: "single", writersAtMost: 3, fullTestRuns: { when: "never" }, workingBranch: null, wholeReviewed: false }],
    ["wave", { monitored: true, rigor: "double", writersAtMost: null, fullTestRuns: { when: "after-landings", count: 10 }, workingBranch: "wave/<NN>-<slug>", wholeReviewed: true }],
    ["epic", { monitored: true, rigor: "double", writersAtMost: null, fullTestRuns: { when: "never" }, workingBranch: "epic/<NN>-<slug>", wholeReviewed: false }],
  ])("scale-sets-the-work chooses for the scale %s", (scale, sets) => {
    expect(decide(scale)).toEqual(sets);
  });
  test("scale-sets-the-work has an answer for every scale a header may say", () => {
    expect(SCALES.map((scale) => decide(scale).rigor).length).toBe(3);
  });
});

describe("full-test-runs-by-default", () => {
  const { decide } = rule("full-test-runs-by-default");
  test("full-test-runs-by-default chooses a run after ten landings where the header says nothing", () => {
    expect(decide(null)).toEqual({ when: "after-landings", count: 10 });
  });
  test.each<FullTestRuns>([{ when: "never" }, { when: "end" }, { when: "after-landings", count: 3 }])("full-test-runs-by-default leaves what the header says: %p", (stated) => {
    expect(decide(stated)).toEqual(stated);
  });
});

// ---- the places of the shell this part carries

/** What the shell says where a plan is read, and where its scale and its full test runs are looked up. What it refuses a plan for is another part's. */
const CARRIED = Object.entries({
  alias: [13, 47, 64, 88], "plan-read": [14], run: [36, 499, 500], scale: [17, 32, 36, 59], units: [58, 1768, 1769],
}).flatMap(([file, lines]) => lines.map((line) => `${file} ${line}`));
test("each place of the shell this part carries names a rule there is, a difference, or why it needs no rule", () => {
  const places = new Map<string, string>(readFileSync(join(import.meta.dir, "../../../rules/shell-places/plan.tsv"), "utf8").split("\n").filter((line) => /^[^#\t]+\t/.test(line))
    .map((line) => line.split("\t")).map(([file = "", line = "", , , , carrier = ""]) => [`${file.replace(/^.*\/|\.sh$/g, "")} ${line}`, carrier] as const));
  const names = rules.map(({ name }): string => name);
  const fulfils = (carrier: string): boolean => names.includes(carrier) || /^difference [1-9]\d*$/.test(carrier) || /^no-rule \S+ .+/.test(carrier);
  expect(CARRIED.filter((place) => !fulfils(places.get(place) ?? ""))).toEqual([]);
  expect(places.get("scale 17")).toBe("scale-sets-the-work");
});
