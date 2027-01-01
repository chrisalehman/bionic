// Whether a plan, its requirements and its design may stand is decided as the shell decides it. Each side gives the rules that speak and
// what they speak of, a line each, so that a rule that is silent and one that speaks of another task are both a difference.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { FactsShape } from "../../payload/ts/core/rule.ts";
import {
  allowanceIsANumber, architectureIsCalled, architectureStatesItsParts, criterionNamesItsTest, decisionNamesWhatItServes, decisionRecordsAreThere, designHasItsTableOfTests, designIsStated, documentHasAGoal,
  documentOpensOnItsGoal, headHasItsSettings, headIsUnderstood, planHoldsNoState, recordNamesItsDecision, requirementNamesItsIssues, requirementSaysWhereItComesFrom, requirementsStandUnderThemes,
  rowNamesItsCriterion, settingChoiceIsRecorded,
} from "../../payload/ts/domain/plan/document-rules.ts";
import { readPlan } from "../../payload/ts/domain/plan/reader.ts";
import {
  correctionFollowsTheMerge, criterionNamesATaskOfThePlan, criterionSaysHowItIsTested, filePatternHasNoBracket, filesArePaths, fixesAreForecast, growthLimitIsStated, noCircleOfWaits, planHasCriteria,
  planHasItsTasks, questionsAreAReviews, questionsEndTheTask, reviewIsOneRoles, reviewLeavesItsFirstRecord, taskHasAKind, taskHasAnIdOfItsOwn, taskHasAStep, taskNamesItsRecords, taskRowFitsItsColumns,
  taskSaysWhatItReuses, tasksKeepTheirOrder, tasksTableHasItsColumns, taskWaitsForWhatIsThere, testsGrowWithAReason, waitOnASharedFileSaysWhy, walkIsPlanned,
} from "../../payload/ts/domain/plan/task-rules.ts";
import { TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { documentOf } from "../formats/documents/reading.ts";
import { type Draws, some } from "../support/seeded.ts";
import { plans, row } from "./plans.ts";
import { type Answer, comparison, type Comparison, differences, shellAnswers } from "./tool.ts";

const LIBRARIES = ["run.sh", "plan-read.sh", "plan.sh", "units.sh", "proof.sh", "scale.sh", "write-gate.sh", "brief.sh"].map((name) => `payload/scripts/lib/${name}`);

/** What a rule speaks of, a line for each thing, from the lists of its facts that run side by side. */
function told(name: string, facts: FactsShape | null, ...of: readonly string[]): readonly string[] {
  if (facts === null) return [];
  const lists = of.map((fact) => facts[fact]);
  const length = Math.max(1, ...lists.map((list) => (Array.isArray(list) ? list.length : 1)));
  return Array.from({ length }, (_, at) => [name, ...lists.map((list) => (Array.isArray(list) ? list[at] : list))].join(" "));
}
/** The shell's sentences, each as the rule it is of and what it speaks of. One that is not foreseen stays as it is, so that it is a difference. */
type Sentences = readonly (readonly [RegExp, string | ((...parts: readonly string[]) => string) | null])[];
function toldBy(sentences: Sentences, out: string): readonly string[] {
  return out.split("\n").filter((line) => line !== "").flatMap((line) => {
    const [pattern, form] = sentences.find(([one]) => one.test(line)) ?? [];
    if (pattern === undefined || form === undefined) return [line];
    return form === null ? [] : [typeof form === "string" ? line.replace(pattern, form) : form(...(pattern.exec(line) ?? []).slice(1))];
  });
}

/** Seconds for one shell on a machine that does much else. */
const LIMIT = 900;
/** A comparison whose shell takes a second or more for each input: several shells answer at once, each its part of the inputs. */
function comparisonInParts<Input, Value>(one: Comparison<Input, Value>, parts: number): void {
  let asked: Promise<readonly Answer<Input, Value>[]> | undefined;
  const shell = (): Promise<readonly Answer<Input, Value>[]> => (asked ??= Promise.all(Array.from({ length: parts }, (_, part) =>
    shellAnswers({ ...one, limit: LIMIT, inputs: one.inputs.filter((_input, at) => at % parts === part) }))).then((answers) => answers.flat()));
  test("the new code gives the shell's answer to every input", async () => {
    const answers = await shell();
    expect(answers.length).toBe(one.inputs.length);
    expect(differences(answers, one.ours).join("\n")).toBe("");
  }, (LIMIT + 60) * 1000);
  test("the fault kept beside it is told of", async () => {
    expect(differences(await shell(), one.fault)).not.toEqual([]);
  }, (LIMIT + 60) * 1000);
}

// ---- plans

interface Made {
  readonly plan: string;
  readonly design: string;
}
/** Where the plans say their design is. */
const DESIGN = "specs/07-orchard.spec.md";
const NOT_BEGUN = { begun: [], landed: [], dropped: [] } as const;

const STEPS_OF: Readonly<Record<string, readonly string[]>> = {
  build: ["4"], prototype: ["4", "3"], test: ["5", "5", "5", "6", "7"], verify: ["5"], walk: ["5", "5", "7"], review: ["6", "6", "6", "5", "8"], doc: ["6", "7", "7", "8"], integrate: ["8"], correction: ["8", "8", "8", "4"], close: ["9"],
};
// A document between backticks is left out: the shell takes it for code when it looks for what waits for the code, and for a document elsewhere.
const FILES = [
  "src/a.ts", "src/a.ts", "src/b.ts", "src/*.ts", "src/", "src", "a.ts", "x/src/a.ts", "b.lock!", "b.lock", "*.lock", "docs/a.md", "tests/CENSUS.md, tests/a.test.ts", "tests/CENSUS.md", "tests/timing.tsv, src/c.ts", "src/?.ts", "./src/a.ts",
  "src/[ab].ts", "the page", "README", "src/<name>.ts", "none", "", "-", "—", "src/a.ts, src/a.ts", "`src/b.ts`, `src/c.ts`",
  "record/w/a.md", "record/w/a.md, record/w/b.md", "record/w/a.md, record/w/b.md, .bionic/docs/record/w/c.md", "record/w/a.progress.md, record/w/assumptions.md", "src/a.ts, record/w/a.md", "record/w/a.md, record/w/a.md",
] as const;
const MARKS = [" · adds: 10", " · adds: 1,200 · removes: 40", " · tests-adds: 60", " · tests-adds: 5 · tests-removes: 9", " · tools-adds: 3", " · waits-row: its depth", " · waits-row: ", " · complexity: complex", " · removes: 12", " · readds: 5"] as const;
const QUESTIONS = ["evidence", "structure", "adversarial,structure", "evidence,structure", "evidence,adversarial,structure", "structure · whole"] as const;
const REUSE = [
  "reuse: searched 'dig' in src · reused src/a.ts", "- reuse: searched 'dig' in src tests · none fits: each digs by hand", "reuse: searched 'dig' in src · none fits: none", "reuse: searched '<pattern>' in <paths> · reused <site>", "reuse: nothing", "It digs.",
  "Reuse: searched 'a b' in src · reused x · y", "reuse: searched '--' in src · reused a", "1. Reuse: searched 'dig' in src · reused a", "2) reuse : searched 'é' in src · none fits: 深",
  "reuse: searched '½' in src · reused a", "reuse: searched 'a' in b · reused x · reused -",
] as const;
const TEST_COLUMNS = ["Requirement", "Approach", "Criterion", "Test type", "Test", "Fails when", "Task"] as const;
const TYPES = ["unit", "Static", "hermetic", "live", "human", "measure", "t0", "T4", "t5", "manual", "", "unit"] as const;

function tableOfTests(one: Draws["pick"], below: Draws["below"], tasks: number): readonly string[] {
  const rows = Array.from({ length: below(5) }, () => row([
    "REQ-1", "dig", one(["AC-1.1", "AC-1.2", "AC-2.1, AC-2.2", "AC-1.1,AC-3.1", "it is deep", ""]), below(3) > 0 ? "unit" : one(TYPES), "a.test.ts new § DEPTH", one(["flat", "flat", "flat", "—", "-", ""]),
    one(["", "9", "-", ...Array.from({ length: tasks }, (_, at) => `T${at + 1}`), "T1, T2", "T99", "T1, 9", "one"]),
  ]));
  return [one(["## Test design", "## Test design", "## Eval design", "## test design of it"]), "", row(TEST_COLUMNS), row(TEST_COLUMNS.map(() => "---")), ...rows, ""];
}
/** A plan whose table of tasks can mostly be read, so that what is judged is what its tasks owe each other. */
function richPlan(one: Draws["pick"], below: Draws["below"]): Made {
  const maybe = (chance: number, ...lines: readonly string[]): readonly string[] => (below(chance) === 0 ? [] : lines);
  const count = 1 + below(8);
  const rows = Array.from({ length: count }, (_, at) => {
    const kind = one(["build", "build", "build", "test", "test", "review", "review", "doc", "integrate", "correction", "walk", "close", "verify", "prototype"]);
    const other = (): string => `T${1 + below(count)}`;
    const earlier = (): string => (at === 0 ? "" : `T${1 + below(at)}`);
    const files = [one(FILES), ...(kind === "review" && below(3) > 0 ? ["record/w/a.md, record/w/b.md, record/w/c.md"] : [])].filter((cell) => cell !== "").join(", ");
    const does = `Dig${below(3) === 0 ? one(MARKS) : ""}${kind === "review" && below(4) > 0 ? ` · questions: ${one(QUESTIONS)}` : ""}${below(8) === 0 ? one(MARKS) : ""}`;
    return row([
      `T${at + 1}`, one(STEPS_OF[kind] ?? []), kind, does, one(["", "", earlier(), earlier(), earlier(), other(), `${earlier()}, approval:plan`, "ext:dns", "approval:release"]).replace(/^, /, ""), "30", "AC-1.1", files,
      one(["record/w/a.md", "record/w/a.md", "`record/w/a.md`", "", "record/w/b.md"]),
    ]);
  });
  const settings = [
    ...maybe(9, `rigor: ${one(["single", "double"])}`), ...maybe(9, `scale: ${one(["task", "wave", "epic"])}`), ...maybe(3, `walk: ${one(["required", "exempt"])}`), ...maybe(3, `architecture: ${one(["required", "exempt"])}`),
    ...maybe(3, "architecture-reason: one file"), ...maybe(2, `regression: ${one(["no", "end", "5"])}`), ...maybe(3, `fix-forecast: ${one(["3", "0", "a few", "1,0"])}`), ...maybe(2, "overrun-code: 10"), ...maybe(2, `overrun-tests: ${one(["0", "x", ""])}`),
    ...maybe(2, "tests-growth-reason: it is old"), ...maybe(5, `spec: ${DESIGN}`), ...(below(9) === 0 ? ["current: 4", "approved-by: Ada"] : []),
    ...(below(9) === 0 ? [one(["regression-override: by Ada on 2026-12-31", "design-interview: false by Ada on 2026-12-31", "design-interview: true", "rigor-override:"])] : []),
  ];
  const reuse = Array.from({ length: count }, (_, at) => (below(6) === 0 ? [] : [`## T${at + 1} — Dig`, "", ...(below(4) > 0 ? [REUSE[0]] : ["```", one(REUSE), "```", one(REUSE), one(REUSE)].slice(below(2) * 3)), ""])).flat();
  const plan = [
    "---", "canonical_sdlc_version: 15", "intent: build", ...settings, "---", "", ...maybe(9, "## Goal", "Dig."), ...(below(9) === 0 ? ["## Handoff", "x"] : []),
    "## Tasks", "", row(TASK_COLUMNS), row(TASK_COLUMNS.map(() => "---")), ...rows, "", ...(below(2) === 0 ? tableOfTests(one, below, count) : []), ...reuse,
  ].join("\n");
  return { plan, design: ["---", "scale: wave", "---", "", ...tableOfTests(one, below, count)].join("\n") };
}
const STANDING = ["---", "scale: wave", "---", "## Test design", "", row(TEST_COLUMNS), row(TEST_COLUMNS.map(() => "---")), row(["REQ-1", "dig", "AC-1.1", "unit", "a.test.ts § DEPTH", "flat", "T1"]), ""].join("\n");
const made: readonly Made[] = [...plans.map((plan) => ({ plan, design: STANDING })), ...some(34, 120, richPlan)];

const SENTENCES_OF_PLANS: Sentences = [
  // The head, from the check at a write.
  [/^head no-(intent|rigor|scale)$/, "head-has-its-settings $1"], [/^head bad-owed (walk|architecture) (.*)$/, "head-is-understood $1 $2"], [/^head bad-cadence(.*)$/, "head-is-understood review-cadence$1"], [/^head bad-(\w+) (.*)$/, "head-is-understood $1 $2"],
  // No head may have this setting, which was retired before the release.
  [/^head mode$/, null],
  [/^line \d+: ## (.*?) — a version-15 plan .*$/, "plan-holds-no-state $1"], [/^line \d+: the Tasks table holds the cell (.*) — .*$/, "plan-holds-no-state $1"], [/^header key (.*): — .*$/, "plan-holds-no-state $1"],
  [/^(.*): task (.*) names no row in the Tasks table; .*$/, "criterion-names-a-task-of-the-plan $1 $2"],
  [/^design: .*$/, "setting-choice-is-recorded design-waived"], [/^(regression|rigor|design-interview): no override event .*$/, "setting-choice-is-recorded $1"],
  // The table of tasks.
  [/^## Tasks: no table found .*$/, null], [/^## Tasks: missing column (.*)$/, (column = "") => `tasks-table-has-its-columns ${column.toLowerCase()}`],
  [/^(.*): \d+ cells for \d+ columns .*$/, "task-row-fits-its-columns $1"], [/^(.*): id does not match .*$/, "task-has-an-id-of-its-own $1 form"], [/^(.*): duplicate id$/, "task-has-an-id-of-its-own $1 twice"],
  [/^(.*): step (.*) is outside 3-9$/, (id = "", step = "") => `task-has-a-step ${id} ${step === "(empty)" ? "" : step}`], [/^(.*): kind (.*) is not one of .*$/, (id = "", kind = "") => `task-has-a-kind ${id} ${kind === "(empty)" ? "" : kind}`],
  [/^(.*): task declares questions: .*; only a review row is dealt questions$/, "questions-are-a-reviews $1 no-review"], [/^(.*): task declares questions: .*, which is no list of questions: .*$/, "questions-are-a-reviews $1 no-list"],
  [/^(.*): dep (.*) names no row in the table$/, "task-waits-for-what-is-there $1 $2"],
  [/^(.*): a correction row comes after the merge: .*$/, "correction-follows-the-merge $1"], [/^(.*): Files entry (.*) has a bracket; .*$/, "file-pattern-has-no-bracket $1 $2"],
  [/^(.*): the (?:regression|release) row comes (?:after|ahead of) the (?:review|release) row ([^;]*); .*$/, "tasks-keep-their-order $1 $2"], [/^.*: read cycle through (.*); each waits .*$/, "no-circle-of-waits $1"],
  // Whether it can be carried out.
  [/^(.*): its test type reads ".*", none of .*$/, "criterion-says-how-it-is-tested $1 type"], [/^(.*): its Fails when cell is empty: .*$/, "criterion-says-how-it-is-tested $1 fault"], [/^the design holds no criteria: .*$/, "plan-has-criteria"],
  [/^the plan reads walk: required and .*$/, "walk-is-planned"], [/^(.*) waits on (.*) and both write one file, .*$/, "wait-on-a-shared-file-says-why $1 $2"], [/^(.*): its Files cell ".*" holds an entry that is no path: .*$/, "files-are-paths $1"],
  [/^(.*): its section names no search .*$/, "task-says-what-it-reuses $1"], [/^reuse: searched .*$/, null], [/^(.*): a \w+ row's Files name no record: .*$/, "task-names-its-records $1 0 1"],
  [/^(.*): its Files name (\d+) record\(s\), and a review row names one per question it owes \((.*)\): .*$/, (id = "", named = "", owed = "") => `task-names-its-records ${id} ${named} ${owed.split(" ").length}`],
  [/^(.*): .*: make its questions one role's$/, "review-is-one-roles $1"], [/^(.*): its artifact cell reads ".*", and a review row's artifact is its first record: write (.*)$/, "review-leaves-its-first-record $1 $2"],
  [/^(.*): its · questions: mark is not last .*$/, "questions-end-the-task $1"],
  // The sizes and the forecasts.
  [/^(overrun-\w+): reads .*$/, "allowance-is-a-number $1"], [/^the plan states the (\w+) budget and no rule .*$/, "growth-limit-is-stated $1"], [/^the tests grow faster than the program \(net (.*) against (.*)\): .*$/, (tests = "", code = "") => `tests-grow-with-a-reason ${Number(tests)} ${Number(code)}`],
  [/^the plan states no fix-forecast: .*$/, "fixes-are-forecast"], [/^add the header line architecture: required, .*$/, "architecture-is-called architecture"], [/^add the header line architecture-reason: .*$/, "architecture-is-called architecture-reason"],
  // The approval, which names one fault alone.
  [/^doc the artifact has no ## Goal section$/, "first document-has-a-goal"], [/^doc the plan has no ## Tasks ledger$/, "first plan-has-its-tasks"], [/^doc .*$/, "first of a part"],
];

/** What is wrong in the cells of a row. With any of it the rest of the plan's tasks is not judged by the new code, and the shell goes on with what it took the row for. */
const OF_CELLS = /^(?:tasks-table-has-its-columns|task-row-fits-its-columns|task-has-an-id-of-its-own|task-has-a-step|task-has-a-kind|questions-are-a-reviews|task-waits-for-what-is-there) /;
const OF_TASKS = /^(?:correction-follows|file-pattern|tasks-keep|no-circle|walk-is|wait-on|files-are|task-says|task-names|review-is|review-leaves|questions-end)/;
function judged(lines: readonly string[]): readonly string[] {
  const cellsAreWrong = lines.some((line) => OF_CELLS.test(line));
  return [...new Set(lines)].filter((line) => !cellsAreWrong || !OF_TASKS.test(line)).toSorted();
}

function oursOfPlan({ plan: text, design }: Made): readonly string[] {
  const [document, file] = [documentOf(text), "a.plan.md"];
  const plan = { document, reading: readPlan(document) };
  const both = { plan: document, design: document.head.values.spec === DESIGN ? documentOf(design) : null };
  const inRun = { ...plan, progress: NOT_BEGUN };
  const settings = headHasItsSettings.decide({ file, isPlan: false, document })?.missing.filter((setting) => setting !== "governing-skill") ?? [];
  // The shell names what is gone by its name alone, whatever its heading says after that.
  const state = planHoldsNoState.decide({ file, document });
  const gone = state === null ? [] : [...state.sections.map((title) => ["Verification Matrix", "SDLC State", "Handoff"].find((name) => title.toLowerCase().startsWith(name.toLowerCase())) ?? title), ...state.columns, ...state.settings];
  const first = documentHasAGoal.decide({ document }) !== null ? ["first document-has-a-goal"] : planHasItsTasks.decide({ document, adding: false }) !== null ? ["first plan-has-its-tasks"] : [];
  return judged([
    ...settings.map((setting) => `head-has-its-settings ${setting}`), ...told("head-is-understood", headIsUnderstood.decide({ file, document }), "settings", "found"), ...gone.map((part) => `plan-holds-no-state ${part}`),
    ...told("criterion-names-a-task-of-the-plan", criterionNamesATaskOfThePlan.decide(both), "criteria", "found"), ...told("setting-choice-is-recorded", settingChoiceIsRecorded.decide({ plan: document, design: null, chosen: [] }), "settings"),
    ...told("tasks-table-has-its-columns", tasksTableHasItsColumns.decide(plan), "columns"), ...told("task-row-fits-its-columns", taskRowFitsItsColumns.decide(plan), "tasks"), ...told("task-has-an-id-of-its-own", taskHasAnIdOfItsOwn.decide(plan), "tasks", "wrong"),
    ...told("task-has-a-step", taskHasAStep.decide(plan), "tasks", "found"), ...told("task-has-a-kind", taskHasAKind.decide(plan), "tasks", "found"), ...told("questions-are-a-reviews", questionsAreAReviews.decide(plan), "tasks", "wrong"),
    ...told("task-waits-for-what-is-there", taskWaitsForWhatIsThere.decide(plan), "tasks", "found"), ...told("correction-follows-the-merge", correctionFollowsTheMerge.decide(plan), "tasks"),
    ...told("file-pattern-has-no-bracket", filePatternHasNoBracket.decide(plan), "tasks", "found"), ...told("tasks-keep-their-order", tasksKeepTheirOrder.decide(inRun), "tasks", "of"), ...told("no-circle-of-waits", noCircleOfWaits.decide(inRun), "circles"),
    ...told("criterion-says-how-it-is-tested", criterionSaysHowItIsTested.decide(both), "criteria", "wrong"), ...told("plan-has-criteria", planHasCriteria.decide(both)), ...told("walk-is-planned", walkIsPlanned.decide(plan)),
    ...told("wait-on-a-shared-file-says-why", waitOnASharedFileSaysWhy.decide(plan), "tasks", "waitFor"), ...told("files-are-paths", filesArePaths.decide(plan), "tasks"), ...told("task-says-what-it-reuses", taskSaysWhatItReuses.decide(plan), "tasks"),
    ...told("task-names-its-records", taskNamesItsRecords.decide(plan), "tasks", "named", "owed"), ...told("review-is-one-roles", reviewIsOneRoles.decide(plan), "tasks"), ...told("review-leaves-its-first-record", reviewLeavesItsFirstRecord.decide(plan), "tasks", "first"),
    ...told("questions-end-the-task", questionsEndTheTask.decide(plan), "tasks"), ...told("growth-limit-is-stated", growthLimitIsStated.decide(plan), "limits"), ...told("tests-grow-with-a-reason", testsGrowWithAReason.decide(plan), "tests", "code"),
    // The shell refuses no other allowance that is no number.
    ...told("allowance-is-a-number", allowanceIsANumber.decide({ document }), "settings").filter((line) => line.includes(" overrun-")),
    ...told("fixes-are-forecast", fixesAreForecast.decide({ document })), ...told("architecture-is-called", architectureIsCalled.decide({ document }), "missing"), ...first,
  ]);
}

describe("VALID-PLAN", () => {
  test("among the plans every rule on tasks speaks, and many a plan's tasks can all be read", () => {
    const all = made.map(oursOfPlan);
    const speaking = new Set(all.flat().map((line) => line.replace(/ .*$/, "")));
    expect([...speaking].toSorted()).toEqual([
      "allowance-is-a-number", "architecture-is-called", "correction-follows-the-merge", "criterion-names-a-task-of-the-plan", "criterion-says-how-it-is-tested", "file-pattern-has-no-bracket", "files-are-paths", "first",
      "fixes-are-forecast", "growth-limit-is-stated", "head-has-its-settings", "head-is-understood", "no-circle-of-waits", "plan-has-criteria", "plan-holds-no-state", "questions-are-a-reviews", "questions-end-the-task",
      "review-is-one-roles", "review-leaves-its-first-record", "setting-choice-is-recorded", "task-has-a-kind", "task-has-a-step", "task-has-an-id-of-its-own", "task-names-its-records", "task-row-fits-its-columns",
      "task-says-what-it-reuses", "task-waits-for-what-is-there", "tasks-keep-their-order", "tasks-table-has-its-columns", "tests-grow-with-a-reason", "wait-on-a-shared-file-says-why", "walk-is-planned",
    ]);
    expect(all.filter((lines) => !lines.some((line) => OF_CELLS.test(line))).length).toBeGreaterThan(150);
  });

  describe("plans", () => comparisonInParts<Made, readonly string[]>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: made,
    given: ({ plan, design }) => ({ files: { "plans/a.plan.md": plan, [DESIGN]: design } }),
    ask: `
      p=plans/a.plan.md; head="$(plan_read_header $p)"; has=0
      v() { plan_header_value "$head" "$1"; }
      ! plan_read_header $p review-cadence >/dev/null || has=1
      say() { printf 'head %s\\n' "\${WG_FAULT[0]} \${WG_FAULT[1]-} \${WG_FAULT[2]-}" | sed -n '1s/ *$//p'; }
      WG_EACH=say; write_gate_header_fault "$(v mode)" "$(v intent)" "$(v rigor)" "$(v scale)" "$(v walk)" $has "$(v review-cadence)" "$(v regression)" "$(v architecture)"
      plan_read_faults $p; plan_read_criterion_faults $p; plan_override_faults $p
      units_validate $p; units_runnable $p; plan_budget_faults $p; plan_growth_faults $p; plan_forecast_faults $p; plan_call_faults $p
      plan_read_doc step3 $p || echo "doc $PLAN_DOC_ERR"
      :`,
    read: ({ out }) => judged(toldBy(SENTENCES_OF_PLANS, out)),
    ours: oursOfPlan,
    // No file is said to be beyond what git can merge, and no review is one.
    fault: ({ plan, design }) => oursOfPlan({ plan: plan.replaceAll("!", "").replaceAll("| review |", "| build |"), design }),
  }, 6));
});

// ---- the requirements and the design

const PAGE_OF_PLAN = (architecture: string): string => ["---", `architecture: ${architecture}`, "---", ""].join("\n");
interface Pages {
  readonly requirements: string;
  readonly design: string;
  readonly plan: string;
  /** The file the design names, where there is one. */
  readonly pointed: string | null;
}
const POINTED = "specs/parts/pond.md";
const SECTION_OF_PARTS: readonly string[] = ["### Architecture", "", "- **Parts** — a pond", "  and a pipe", "- Changes: the pipe", "", "**Connections** - water", "", "Surfaces. none: it is under ground", "* Data -- its depth"];

/** Pages with one fault or none, since the shell's reading of a page names one alone. */
function madePages(one: Draws["pick"], below: Draws["below"]): Pages {
  const wrong = below(3) === 0 ? "" : one(["goal", "provenance", "issues", "theme", "decision", "record", "tests", "criterion", "test", "parts", "pointer", "adrs"]);
  const at = <T>(what: string, sound: T, ...faults: readonly T[]): T => (wrong === what ? one(faults) : sound);
  const scale = one(["wave", "wave", "epic", "task"]);
  const themes = at("theme", ["Water", "Stone", "Fish"], ["Water", "Stone"], ["Requirements", "Stone", "Fish"], ["A", "B", "C", "D", "E", "F", "G"], ["Water", "Stone", "Water", "Fish"]);
  const requirement = (name: string, first: boolean): readonly string[] => [
    `### REQ-${name} — It is so`, one(["It is so.", "", "provenance: asked before"]), at("provenance", "provenance: asked", ...(first ? ["It was asked.", "provenance:", "provenance: ``"] : ["provenance: asked"])),
    ...at("issues", one([[], ["issues: 4"], ["issues: 4, 5 in part"]]), ...(first ? [["", "issues: 4"], ["issues: #4"], ["issues:"], ["issues: 4, 5 in part, in part"], ["issues: 4 5"]] : [[]])), `- AC-${name}.1 It is deep.`, "",
  ];
  const goal = at("goal", ["# The pond", "", "## Goal", "Dig.", ""], ["## Water", "## Goal", "Dig."], ["## Goal", "", "## Water"], ["## Goal of it", "Dig."], ["## Goal", "### Depth"], ["## Goal", "```", "dig", "```"]);
  const requirements = [
    "---", `scale: ${scale}`, "---", ...goal, ...(wrong === "theme" && below(4) === 0 ? requirement("0", true) : []),
    ...themes.flatMap((name, place) => [`## ${name}`, "", at("theme", "So that it holds.", "So that it holds.", "- it holds.", "It holds", "1. It holds.", "why: it holds.", "Does it hold?", "> It holds."), "", ...requirement(String(place + 1), place === 0)]),
  ].join("\n");

  const decision = at("decision", one(["- **Dig.** By hand (D1; REQ-1).", "- Dig,\n  by hand (D1; REQ-1, REQ-2)", "- Dig (D1; REQ-1)\n\n  and more"]), "- **Dig `by` hand.** It is\n  so", "- Dig (D1)", "- a b c d e f g h i j k l", "- Dig\n\n  (D1; REQ-1)");
  const record = at("record", one(["- `adrs/adr-0001.md` (D1)", "- `adrs/adr-0001.md`\n  (D1, D2)", "- none"]), "- `adrs/adr-0001.md`", "- `adrs/adr-0001.md` says (why)");
  const test = at("test", one(["a.test.ts new § DEPTH", "run `a.test.ts` new § DEPTH, WIDTH", "tests/a new § D → deep"]), "the depth", "a.test.ts new §", "-a.ts new § D", "the depth new § D", "a.test.ts new § , b");
  const type = one(["unit", "unit", "human", "T4"]);
  const parts = at("parts", SECTION_OF_PARTS, [], SECTION_OF_PARTS.slice(0, 5), ["### Architecture", "Parts are few."], SECTION_OF_PARTS.map((line) => line.replace("a pond", ". .").replace("  and a pipe", "")), SECTION_OF_PARTS.map((line) => line.replace("the pipe", "None.")));
  const isPointed = below(4) === 0 || wrong === "pointer";
  const pointer = at("pointer", POINTED, "specs/../x.md", "specs/none.md", "", POINTED);
  const own = [
    "## Design", "", "### 2. Component boundaries", decision, "", "### ADR pointers", record, "",
    ...(isPointed && wrong !== "parts" ? [] : parts),
  ];
  const design = [
    "---", `scale: ${scale}`, `sdlc-step: ${one(["2", "3", "4"])}`, ...(isPointed ? [`design: ${pointer}`] : []), `adrs: ${at("adrs", "adrs/adr-0001.md", "adrs/adr-0002.md", "adrs/../adr-0001.md · adrs/adr-0001.md", "adrs/adr-0001.md · adrs/adr-0003.md", "")}`, ...(below(9) === 0 ? ["design-waived: by Ada on 2026-12-31"] : []), "---",
    "## Goal", "Dig.", "", ...(wrong === "pointer" && below(2) === 0 ? [] : own), "",
    at("tests", one(["## Test design", "## Eval design"]), "## Tests", "## test design"), "", row(TEST_COLUMNS.slice(0, 6)), row(["---", "---", "---", "---", "---", "---"]),
    row(["REQ-1", "dig", at("criterion", one(["AC-1.1", "AC-1.1, AC-1.2"]), "it is deep", "", "AC 1"), type, test, "flat"]), "",
  ].join("\n");
  const page = ["# The pond", "", ...(wrong === "pointer" && below(2) === 0 ? [] : ["## Design", "It is dug."]), "", ...(wrong === "parts" ? [] : SECTION_OF_PARTS), ""].join("\n");
  return { requirements, design, plan: PAGE_OF_PLAN(one(["required", "required", "exempt"])), pointed: isPointed ? page : null };
}
const pages = some(35, 260, madePages);

const SENTENCES_OF_PAGES: Sentences = [
  [/^doc (.*) has no provenance: line$/, "requirement-says-where-it-comes-from $1"], [/^doc (.*): its issues: line is not directly after .*$/, "requirement-names-its-issues $1 place"], [/^doc (.*): issues: takes issue numbers .*$/, "requirement-names-its-issues $1 words"],
  [/^doc the artifact has no ## Goal section$/, "document-has-a-goal"], [/^doc the spec has no ## Test design table$/, "design-has-its-table-of-tests"], [/^doc decision bullet carries no \(D<n>; REQ-…\) tag: (.*)$/, "decision-names-what-it-serves $1"],
  [/^doc ADR line names (.*) with no \(D<n>\) group$/, "record-names-its-decision $1"], [/^doc Test design row REQ-1: the Criterion cell '(.*)' holds words .*$/, "row-names-its-criterion $1"], [/^doc Test design row REQ-1 (.*): its Test cell names no section: .*$/, "criterion-names-its-test $1"],
  [/^parts the plan reads architecture: required, and the design has no .*$/, "architecture-states-its-parts none"], [/^parts the ### Architecture does not state (\w+): .*$/, "architecture-states-its-parts $1"],
  [/^refused goal-empty.*$/, "document-opens-on-its-goal empty"], [/^refused goal-first.*$/, "document-opens-on-its-goal not-first"],
  [/^theme flat\t(.*)$/, "requirements-stand-under-themes in-a-list $1"], [/^theme none\t(.*)$/, "requirements-stand-under-themes under-none $1"], [/^theme sentence\t(.*)$/, "requirements-stand-under-themes no-sentence $1"], [/^theme count\t(.*)$/, "requirements-stand-under-themes count $1"],
  [/^theme $/, null],
  [/^refused design \S+ no design\. .*$/, "design-is-stated nowhere"], [/^refused design .* climbs out .*$/, "design-is-stated climbs"], [/^refused design .* names no file .*$/, "design-is-stated absent"], [/^refused design .* which carries no .*$/, "design-is-stated without"],
  [/^refused adrs-climb \S+ (.*)$/, "decision-records-are-there $1 climbs"], [/^refused adrs-missing \S+ (\S+) .*$/, "decision-records-are-there $1 absent"],
];

function oursOfPages({ requirements, design, plan, pointed }: Pages): readonly string[] {
  const [asked, made] = [documentOf(requirements), documentOf(design)];
  const ofWave = asked.head.values.scale !== "task";
  const stated = made.head.values.design;
  const page = pointed === null ? null : documentOf(pointed);
  const at = stated === null || stated === "" || stated.includes("..") ? null : { file: stated, document: stated === POINTED ? page : null };
  const found = (made.head.values.adrs ?? []).map((record) => ({ stated: record, file: record, isThere: record === "adrs/adr-0001.md" }));
  const goal = told("document-has-a-goal", documentHasAGoal.decide({ document: asked }));
  const ofRequirements = [...told("requirement-says-where-it-comes-from", requirementSaysWhereItComesFrom.decide({ document: asked }), "requirements"), ...told("requirement-names-its-issues", requirementNamesItsIssues.decide({ document: asked }), "requirements", "wrong")];
  const ofDesign = [
    ...told("decision-names-what-it-serves", decisionNamesWhatItServes.decide({ document: made }), "decisions"), ...told("record-names-its-decision", recordNamesItsDecision.decide({ document: made }), "records"),
    ...told("design-has-its-table-of-tests", designHasItsTableOfTests.decide({ document: made })), ...told("row-names-its-criterion", rowNamesItsCriterion.decide({ document: made }), "found"), ...told("criterion-names-its-test", criterionNamesItsTest.decide({ document: made }), "criteria"),
  ];
  const parts = ofDesign.length > 0 ? null : architectureStatesItsParts.decide({ plan: documentOf(plan), design: made, pointed: at?.document ?? null });
  const [adr] = told("decision-records-are-there", decisionRecordsAreThere.decide({ file: "", document: made, found }), "records", "wrong");
  const stands = told("design-is-stated", designIsStated.decide({ file: "", document: made, pointed: at }), "wrong");
  return [
    ...(ofRequirements.length > 0 ? ofRequirements.slice(0, 1) : goal), ...ofDesign, ...(parts === null ? [] : parts.hasSection ? told("architecture-states-its-parts", parts, "missing") : ["architecture-states-its-parts none"]),
    ...(ofWave ? told("document-opens-on-its-goal", documentOpensOnItsGoal.decide({ file: "", document: asked }), "wrong") : []), ...told("requirements-stand-under-themes", requirementsStandUnderThemes.decide({ file: "", document: asked }), "wrong", "of"),
    // The shell stops at the first it refuses.
    ...(stands.length > 0 ? stands : adr === undefined ? [] : [adr]),
  ].toSorted();
}

describe("VALID-PAGES", () => {
  test("among the pages every rule on them speaks, and many have no fault", () => {
    const all = pages.map(oursOfPages);
    expect([...new Set(all.flat().map((line) => line.replace(/ .*$/, "")))].toSorted()).toEqual([
      "architecture-states-its-parts", "criterion-names-its-test", "decision-names-what-it-serves", "decision-records-are-there", "design-has-its-table-of-tests", "design-is-stated", "document-has-a-goal", "document-opens-on-its-goal",
      "record-names-its-decision", "requirement-names-its-issues", "requirement-says-where-it-comes-from", "requirements-stand-under-themes", "row-names-its-criterion",
    ]);
    expect(all.filter((lines) => lines.length === 0).length).toBeGreaterThan(40);
  });

  describe("requirements and design", () => comparison<Pages, readonly string[]>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: pages,
    given: ({ requirements, design, plan, pointed }) => ({ files: {
      ".bionic/docs/specs/a.requirements.md": requirements, ".bionic/docs/specs/a.spec.md": design, ".bionic/docs/plans/a.plan.md": plan, ".bionic/docs/adrs/adr-0001.md": "x\n", ...(pointed === null ? {} : { [`.bionic/docs/${POINTED}`]: pointed }),
    } }),
    // Four of these checks stand in the body of a hook, so their lines are taken out of its file and run alone.
    ask: `
      d=.bionic/docs; r=$d/specs/a.requirements.md; s=$d/specs/a.spec.md; p=$d/plans/a.plan.md
      part() { sed -n "$1" "$SHELL_TREE/hooks/canonical-sdlc-governing-skill.sh"; }
      _gs_refuse() { echo "refused $*"; exit 0; }
      plan_read_doc step1 $r || echo "doc $PLAN_DOC_ERR"
      if plan_read_doc step2 $s; then plan_architecture_faults $p | sed 's/^/parts /'; else echo "doc $PLAN_DOC_ERR"; fi
      CONTENT="$(cat $r)"; SCALE="$(plan_scale $r)"; GS_PAGE=$s; DOCS_ROOT=$d; PROJECT_ROOT_FROM_PATH=.
      yaml_get() { plan_frontmatter_get $s "$1"; }
      gs_has_key() { plan_read_header $s "$1" >/dev/null; }
      if [ "$SCALE" != task ]; then
        ( eval "$(part '/GOAL_FIRST_HEADING=\\$(printf/,/^      esac$/p')" )
        ( eval "$(part '/THEME_FAULT=\\$(printf/,/print fault }/p')"; printf 'theme %s\\n' "$THEME_FAULT" )
        ( eval "$(part '/block_design() {/,/adrs: pointer arm/p')"; eval "$(part '/ADRS_STEP=\\$(yaml_get/,/^      esac$/p')" )
      fi
      :`,
    read: ({ out }) => [...toldBy(SENTENCES_OF_PAGES, out)].toSorted(),
    ours: oursOfPages,
    // A heading of the third level is taken for one of the second.
    fault: (one) => oursOfPages({ ...one, requirements: one.requirements.replaceAll("### REQ", "## REQ"), design: one.design.replaceAll("### ", "## ") }),
  }));
});
