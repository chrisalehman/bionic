// Whether a plan may stand, and the requirements and the design beside it: for each rule what it refuses, in which words, and what it
// lets pass; what a task waits for that its cell does not say; and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { parseId, type TaskId } from "../../../payload/ts/core/ids.ts";
import { parseTimestamp } from "../../../payload/ts/core/time.ts";
import {
  allowanceIsANumber, architectureIsCalled, architectureStatesItsParts, choiceOf, criterionNamesItsTest, decisionNamesWhatItServes, decisionRecordsAreThere, designHasItsTableOfTests, designIsStated,
  documentHasAGoal, documentHasAHead, documentHasContent, documentOpensOnItsGoal, documentStandsInItsFolder, headHasItsSettings, headIsUnderstood, linesOfChoice, namedTestStands, planHoldsNoState,
  planIsWrittenInTheMainCheckout, recordNamesItsDecision, requirementNamesItsIssues, requirementSaysWhereItComesFrom, requirementsStandUnderThemes, rowNamesItsCriterion, settingChoiceIsRecorded,
} from "../../../payload/ts/domain/plan/document-rules.ts";
import type { PlanFault } from "../../../payload/ts/domain/plan/types.ts";
import { dropFollowsTheApprovedPlan, namedTaskCanBeRead, namedTaskIsOfThePlan, noDropOfLandedTask, noDropOfTaskAtWork, noStartOfLandedTask, noStartOutsideTheApprovedPlan } from "../../../payload/ts/domain/plan/drop-rules.ts";
import { readBrief } from "../../../payload/ts/domain/agents/brief-reader.ts";
import { noStartWithoutSearchForReuse } from "../../../payload/ts/domain/agents/briefs.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import { rules } from "../../../payload/ts/domain/plan/rules.ts";
import {
  correctionFollowsTheMerge, criterionNamesATaskOfThePlan, criterionSaysHowItIsTested, filePatternHasNoBracket, filesArePaths, fixesAreForecast, growthLimitIsStated, noCircleOfWaits, planHasCriteria,
  planHasItsTasks, type PlanText, questionsAreAReviews, questionsEndTheTask, reviewIsOneRoles, reviewLeavesItsFirstRecord, taskHasAKind, taskHasAnIdOfItsOwn, taskHasAStep,
  taskNamesItsRecords, taskRowFitsItsColumns, taskSaysWhatItReuses, tasksKeepTheirOrder, tasksTableHasItsColumns, taskWaitsFor, taskWaitsForWhatIsThere, testsGrowWithAReason, waitOnASharedFileSaysWhy,
  walkIsPlanned,
} from "../../../payload/ts/domain/plan/task-rules.ts";
import { TASK_COLUMNS } from "../../../payload/ts/formats/documents/tasks-table.ts";
import type { WrittenDocument } from "../../../payload/ts/formats/documents/written-document.ts";
import { wordings } from "../../../payload/ts/messages/rules/plan.ts";
import { documentOf } from "../../formats/documents/reading.ts";
import { DIFFERENCES, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { valueOf } from "../../support/value-of.ts";

const { rule, tried } = ruleCases();

// ---- the documents the cases are made from

type Cells = Partial<Record<(typeof TASK_COLUMNS)[number], string>>;
const SOUND: Cells = { id: "T1", step: "4", kind: "build", task: "Dig the pond", size: "30" };
const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
const table = (columns: readonly string[], ...rows: readonly (readonly string[])[]): readonly string[] => [line(columns), line(columns.map(() => "---")), ...rows.map(line)];
/** A section with a row for each of the tasks. What a row does not give is as in a sound one. */
function tasks(rows: readonly Cells[], columns: readonly string[] = TASK_COLUMNS): readonly string[] {
  const written = rows.map((cells) => new Map(Object.entries({ ...SOUND, ...cells })));
  return ["## Tasks", "", ...table(columns, ...written.map((cells) => columns.map((column) => cells.get(column) ?? "")))];
}
const headed = (head: readonly string[], ...body: readonly string[]): WrittenDocument => documentOf(["---", ...head, "---", ...body, ""].join("\n"));
function planOf(head: readonly string[], ...body: readonly string[]): PlanText {
  const document = headed(head, ...body);
  return { document, reading: readPlan(document) };
}
/** A plan of these tasks and nothing else. */
const withTasks = (...rows: readonly Cells[]): PlanText => planOf([], ...tasks(rows));
const ids = (...names: readonly string[]): readonly TaskId[] => names.map((name) => valueOf(parseId("task", name)));

const TESTS = ["Requirement", "Approach", "Criterion", "Test type", "Test", "Fails when"] as const;
const TESTED = ["REQ-1", "Dig", "AC-1.1", "unit", "`tests/pond.test.ts` § DEPTH", "the pond is flat"] as const;
/** A design whose table of tests has these rows. The first of them stands on line 10. */
const withTests = (...rows: readonly (readonly string[])[]): WrittenDocument => headed(["scale: wave"], "## Goal", "Dig.", "## Test design", "", ...table(TESTS, ...rows));

const FILE = "/a/.bionic/docs/plans/pond.plan.md";

// ---- where a document stands, and its head

rule(documentStandsInItsFolder, wordings["document-stands-in-its-folder"], [
  ["a document outside the project's folder of documents", { file: "/a/notes/pond.plan.md", folder: "/a/.bionic/docs", stands: "elsewhere" }, { file: "/a/notes/pond.plan.md", folder: "/a/.bionic/docs", stands: "elsewhere" }, ["/a/notes/pond.plan.md", "/a/.bionic/docs"]],
  ["one in another copy of that folder", { file: "/w/.bionic/docs/plans/pond.plan.md", folder: "/a/.bionic/docs", stands: "in-another-copy" }, { file: "/w/.bionic/docs/plans/pond.plan.md", folder: "/a/.bionic/docs", stands: "in-another-copy" }, ["/w/.bionic", "worktree"]],
], [["a document in it", { file: FILE, folder: "/a/.bionic/docs", stands: "there" }]]);

rule(documentHasContent, wordings["document-has-content"], [
  ["a document nothing is written in", { file: FILE, text: "\n" }, { file: FILE }, [FILE]],
  ["a change that leaves no text to judge", { file: FILE, text: null }, { file: FILE }, [FILE]],
], [["a document with a line", { file: FILE, text: "---\n" }]]);

rule(documentHasAHead, wordings["document-has-a-head"], [
  ["a document that begins with no head", { file: FILE, document: documentOf("# The pond\n---\nintent: build\n---\n") }, { file: FILE }, [FILE, "intent", "---"]],
], [["a document with a head", { file: FILE, document: headed([]) }], ["one whose head says a thing twice", { file: FILE, document: headed(["intent: build", "intent: tune"]) }]]);

const ASKED = ["governing-skill: planning", "intent: build", "rigor: single", "scale: task"];
const OF_THE_PROJECT = ["surface_type: cli", "language: none", "has_ui:", "multi_agent: true", "deploy_target: none", "model_plan: -"];
rule(headHasItsSettings, wordings["head-has-its-settings"], [
  ["a head without the four of the run, one of them with nothing after it", { file: FILE, andTheProjects: false, document: headed(["intent:"]) }, { file: FILE, missing: ["governing-skill", "intent", "rigor", "scale"] }, ["governing-skill", "rigor", "scale"]],
  ["one without the six of the project beside them", { file: FILE, andTheProjects: true, document: headed([...ASKED, ...OF_THE_PROJECT.slice(0, 4)]) }, { file: FILE, missing: ["deploy_target", "model_plan"] }, ["deploy_target, model_plan"]],
], [
  ["one with all of them, one of the project's with nothing after it", { file: FILE, andTheProjects: true, document: headed([...ASKED, ...OF_THE_PROJECT]) }],
  ["one with the four, where those alone are asked", { file: FILE, andTheProjects: false, document: headed(ASKED) }],
  ["a setting whose words are not understood, which is there", { file: FILE, andTheProjects: false, document: headed([...ASKED.slice(0, 3), "scale: waves"]) }],
]);

const WRONG_HEAD = ["intent: built", "rigor: Double", "scale: waves", "review-cadence: twice", "walk: no", "architecture: maybe", "regression: never"];
rule(headIsUnderstood, wordings["head-is-understood"], [
  ["each setting whose words are none of its own", { file: FILE, document: headed(WRONG_HEAD) }, {
    file: FILE, settings: ["intent", "rigor", "scale", "review-cadence", "walk", "architecture", "regression"], found: ["built", "Double", "waves", "twice", "no", "maybe", "never"],
  }, ["“built”", "incident-response", "single, double", "task, wave, epic", "once", "required, exempt", "yes, no, end"]],
  ["a cadence with nothing after it", { file: FILE, document: headed(["review-cadence:"]) }, { file: FILE, settings: ["review-cadence"], found: [""] }, ["review-cadence", "once"]],
], [
  ["words each setting takes, and settings with nothing after them", { file: FILE, document: headed(["intent: tune", "rigor:", "scale: epic", "review-cadence: once", "walk: exempt", "architecture: required", "regression: 12"]) }],
  ["an allowance that is no number, which the approval is asked about", { file: FILE, document: headed(["overrun-code: many"]) }],
]);

rule(allowanceIsANumber, wordings["allowance-is-a-number"], [
  ["each allowance that is no number or says nothing", { document: headed(["overrun-code: many", "overrun-tests:", "passes: 1.5"]) }, { settings: ["overrun-code", "overrun-tests", "passes"], found: ["many", "", "1.5"] }, ["overrun-code", "“many”", "whole number"]],
], [["numbers, with commas too", { document: headed(["overrun-code: 1,200", "passes: 0"]) }], ["another setting that is not understood", { document: headed(["scale: waves"]) }]]);

rule(planIsWrittenInTheMainCheckout, wordings["plan-is-written-in-the-main-checkout"], [
  ["a plan the main thread writes from a worktree", { file: FILE, byAgent: false, worktree: "/w", main: "/a" }, { file: FILE, worktree: "/w", main: "/a" }, ["/w", "/a"]],
], [["one an agent writes in its own worktree", { file: FILE, byAgent: true, worktree: "/w", main: "/a" }], ["one written from the main checkout", { file: FILE, byAgent: false, worktree: null, main: "/a" }]]);

const ENDED = { setting: "regression", value: "end", by: "Ada", day: "2026-12-31" } as const;
rule(settingChoiceIsRecorded, wordings["setting-choice-is-recorded"], [
  ["each setting said to be the principal's choice that the run has no choice of", {
    plan: headed(["regression: end", "regression-override: by Ada on 2026-12-31", "rigor: single", "rigor-override: by Ada", "design-interview: false by Ada on 2026-12-31"]), design: headed(["design-waived: by Ada on 2026-12-31"]), chosen: [],
  }, { settings: ["regression", "rigor", "design-interview", "design-waived"], chosen: ["", "", "", ""], by: ["", "", "", ""], on: ["", "", "", ""] }, ["regression", "no choice"]],
  ["a line that is not what the newest choice says", { plan: headed(["regression: no", "regression-override: by Ada on 2026-12-31"]), design: null, chosen: [{ ...ENDED, value: "no" }, ENDED] },
    { settings: ["regression"], chosen: ["end"], by: ["Ada"], on: ["2026-12-31"] }, ["regression: end", "regression-override: by Ada on 2026-12-31"]],
  ["a line that names another than who chose", { plan: headed(["regression: end", "regression-override: by Ben on 2026-12-31"]), design: null, chosen: [ENDED] }, { settings: ["regression"], chosen: ["end"], by: ["Ada"], on: ["2026-12-31"] }, ["by Ada"]],
  ["a design said to be waived where the choice was to hold it", { plan: headed([]), design: headed(["design-waived: by Ada on 2026-12-31"]), chosen: [{ ...ENDED, setting: "design-waived", value: "held" }] },
    { settings: ["design-waived"], chosen: ["held"], by: ["Ada"], on: ["2026-12-31"] }, ["design-waived"]],
], [
  ["lines that say what was chosen", {
    plan: headed(["regression: end", "regression-override: by Ada on 2026-12-31", "design-interview: false by Ada on 2026-12-31"]), design: headed(["design-waived: by Ada on 2026-12-31"]),
    chosen: [ENDED, { ...ENDED, setting: "design-interview", value: "false" }, { ...ENDED, setting: "design-waived", value: "waived" }],
  }],
  ["settings nobody is said to have chosen", { plan: headed(["regression: end", "rigor: single", "design-interview: true"]), design: headed([]), chosen: [] }],
]);

test("the lines that say a choice are those its rule takes for it, and a design that is asked for after all has none", () => {
  const at = valueOf(parseTimestamp("2026-12-31T09:00:00Z"));
  const linesFor = (setting: string, value: string): readonly string[] => linesOfChoice(choiceOf({ setting, value, at })).map(([name, ...said]) => `${name}: ${said.join(" ")}`);
  const who = "by the principal on 2026-12-31";
  for (const [setting, value, lines] of [
    ["regression", "end", ["regression: end", `regression-override: ${who}`]], ["rigor", "single", ["rigor: single", `rigor-override: ${who}`]],
    ["design-interview", "false", [`design-interview: false ${who}`]], ["design", "waived", [`design-waived: ${who}`]],
  ] as const) {
    expect([setting, linesFor(setting, value)]).toEqual([setting, [...lines]]);
    const [plan, design] = setting === "design" ? [headed([]), headed(lines)] : [headed(lines), headed([])];
    const chosen = choiceOf({ setting, value, at });
    expect([setting, settingChoiceIsRecorded.decide({ plan, design, chosen: [chosen] })]).toEqual([setting, null]);
    expect([setting, settingChoiceIsRecorded.decide({ plan, design, chosen: [] })]).not.toEqual([setting, null]);
  }
  expect(linesFor("design", "required")).toEqual([]);
  expect(settingChoiceIsRecorded.decide({ plan: headed([]), design: headed([`design-waived: ${who}`]), chosen: [choiceOf({ setting: "design", value: "required", at })] }))
    .toEqual({ settings: ["design-waived"], chosen: ["required"], by: ["the principal"], on: ["2026-12-31"] });
});

// ---- the sections a document owes

rule(documentHasAGoal, wordings["document-has-a-goal"], [
  ["a document without the section", { document: headed(["scale: task"], "## Goal of it", "Dig.", "### Goal") }, { section: "Goal" }, ["## Goal"]],
], [["a document with it, wherever it stands", { document: headed(["scale: task"], "## Tasks", "## Goal") }]]);

rule(documentOpensOnItsGoal, wordings["document-opens-on-its-goal"], [
  ["a document whose first section is another", { file: FILE, document: headed(["scale: wave"], "# The pond", "## Tasks", "## Goal", "Dig.") }, { file: FILE, wrong: "not-first" }, ["first"]],
  ["one with no section", { file: FILE, document: headed(["scale: epic"]) }, { file: FILE, wrong: "not-first" }, ["first"]],
  ["one whose first section begins with the same letters", { file: FILE, document: headed(["scale: wave"], "## Goals", "Dig.") }, { file: FILE, wrong: "not-first" }, ["first"]],
  ["a goal with nothing under it but a block of code", { file: FILE, document: headed(["scale: wave"], "## Goal", "", "```", "dig", "```", "## Tasks", "Dig.") }, { file: FILE, wrong: "empty" }, ["says nothing"]],
], [
  ["a goal that says something, under a longer title", { file: FILE, document: headed(["scale: wave"], "# The pond", "## Goal of the wave", "", "Dig.") }],
  ["a goal that says it under a heading of its own", { file: FILE, document: headed(["scale: wave"], "## Goal", "### Depth", "## Tasks") }],
  ["any document of the smallest scale", { file: FILE, document: headed(["scale: task"], "## Tasks") }],
]);

const sourced = (...lines: readonly string[]): WrittenDocument => headed(["scale: wave"], "## Water", "### REQ-1 — Deep", ...lines, "### REQ-2 — Wide", "provenance: asked", "- AC-2.1 It is wide.");
rule(requirementSaysWhereItComesFrom, wordings["requirement-says-where-it-comes-from"], [
  ["a requirement without the line, and one whose line says nothing", { document: headed([], "### REQ-1 — Deep", "Deep.", "### REQ-2", "provenance: ``", "### REQ-3", "provenance: asked", "### REQ-4", "provenance: asked", "provenance:") }, { requirements: ["REQ-1", "REQ-2", "REQ-4"] }, ["REQ-1, REQ-2, REQ-4", "provenance:"]],
], [["requirements that each say it", { document: sourced("It is deep.", "provenance: asked") }], ["a document with no requirement", { document: headed([], "### REQUIREMENT", "## REQ-1") }]]);

rule(requirementNamesItsIssues, wordings["requirement-names-its-issues"], [
  ["an issue line that does not follow where the requirement comes from", { document: sourced("provenance: asked", "", "issues: 4") }, { requirements: ["REQ-1"], wrong: ["place"], found: ["4"] }, ["REQ-1", "directly after"]],
  ["one that holds more than numbers", { document: sourced("provenance: asked", "issues: #4 in part") }, { requirements: ["REQ-1"], wrong: ["words"], found: ["#4 in part"] }, ["“#4 in part”", "in part"]],
], [["numbers, some in part", { document: sourced("provenance: asked", "issues: 4 in part, 5 in part ,6") }], ["no such line", { document: sourced("provenance: asked") }]]);

const themed = (...lines: readonly string[]): { readonly file: string; readonly document: WrittenDocument } => ({ file: FILE, document: headed(["scale: wave"], "## Goal", "Dig.", ...lines) });
const theme = (name: string, opens = "So that it holds water."): readonly string[] => [`## ${name}`, "", opens, `### REQ-${name} — It is so`];
rule(requirementsStandUnderThemes, wordings["requirements-stand-under-themes"], [
  ["a requirement above every section", { file: FILE, document: headed(["scale: wave"], "### REQ-1 — Deep") }, { file: FILE, wrong: "under-none", of: "REQ-1" }, ["REQ-1", "under no section"]],
  ["one in a flat list", themed("## Requirements of it", "### REQ-1 — Deep"), { file: FILE, wrong: "in-a-list", of: "REQ-1" }, ["REQ-1", "theme"]],
  ["a theme that opens on no sentence", themed(...theme("A"), ...theme("B", "- deep."), ...theme("C")), { file: FILE, wrong: "no-sentence", of: "B" }, ["“B”", "sentence"]],
  ...["1. It is deep.", "depth: it is deep.", "It is deep"].map((opens) => [`a theme that opens on “${opens}”`, themed(...theme("A"), ...theme("B", opens), ...theme("C")), { file: FILE, wrong: "no-sentence", of: "B" }, ["“B”"]] as const),
  ["a theme that opens on a heading", themed(...theme("A"), "## B", "### Depth", "Deep.", "### REQ-2", ...theme("C")), { file: FILE, wrong: "no-sentence", of: "B" }, ["“B”"]],
  ["two themes", themed(...theme("A"), ...theme("B")), { file: FILE, wrong: "count", of: "2" }, ["2", "three to six"]],
  ["seven themes", themed(...["A", "B", "C", "D", "E", "F", "G"].flatMap((name) => theme(name))), { file: FILE, wrong: "count", of: "7" }, ["7"]],
], [
  ["three themes with a sentence each, one of them in two parts", themed(...theme("A"), ...theme("B", "Is it wide?"), ...theme("C"), ...theme("A"))],
  ["one that is taken up again with no sentence", themed(...theme("A"), ...theme("B"), ...theme("C"), "## A", "### REQ-9")],
  ["six themes", themed(...["A", "B", "C", "D", "E", "F"].flatMap((name) => theme(name)))],
  ["requirements of the smallest scale", { file: FILE, document: headed(["scale: task"], "### REQ-1") }],
  ["a document that has no requirement yet", themed("## A")],
]);

const designed = (...lines: readonly string[]): WrittenDocument => headed(["scale: wave"], "## Goal", "Dig.", "## Design", ...lines);
rule(decisionNamesWhatItServes, wordings["decision-names-what-it-serves"], [
  ["a decision with no number, or none of what it serves", { document: designed("### 2. Component boundaries", "- **Dig by hand.** It is", "  cheap (D1).", "- Fill by `rain` (D2; REQ-1)", "- Cover it", "", "  (D3; REQ-1)", "- One two three four five six seven eight nine ten eleven") },
    { decisions: ["Dig by hand. It is cheap (D1).", "Cover it", "One two three four five six seven eight nine ten"] }, ["Dig by hand", "(D<n>; REQ-"]],
], [["decisions that say it, and a list elsewhere", { document: designed("- no decision", "### Component boundaries and interfaces", "- Dig", "  (D1; REQ-1, REQ-2).", "text", "```", "- Dig", "```", "### Risks", "- it rains") }]]);

rule(recordNamesItsDecision, wordings["record-names-its-decision"], [
  ["a decision record that names no decision", { document: designed("### ADR pointers", "- `adrs/adr-0001.md` says why", "- `adrs/adr-0002.md` (D2)") }, { records: ["adrs/adr-0001.md"] }, ["adrs/adr-0001.md", "(D<n>)"]],
], [["records that name theirs, and a line that names no record", { document: designed("### ADR pointers", "- `adrs/adr-0001.md`", "  (D1, D2)", "- none yet, see `risks.md`") }]]);

rule(designHasItsTableOfTests, wordings["design-has-its-table-of-tests"], [
  ["a design without the section", { document: designed() }, { scale: "wave" }, ["## Test design"]],
  ["one that does not say its scale", { document: headed([], "## Goal") }, { scale: "" }, ["## Test design"]],
], [["a design with it, by either name", { document: designed("## Eval design") }], ["a design of the smallest scale, whose plan may hold it", { document: headed(["scale: task"]) }]]);

rule(rowNamesItsCriterion, wordings["row-names-its-criterion"], [
  ["a row whose criterion is words, and one that has none", { document: withTests(TESTED, ["REQ-1", "Dig", "it is deep", "unit", "a.ts § B", "x"], ["REQ-1", "Dig", "", "unit", "a.ts § B", "x"]) }, { lines: ["11", "12"], found: ["it is deep", ""] }, ["line 11", "“it is deep”"]],
], [["rows that name one or several", { document: withTests(TESTED, ["REQ-1", "Dig", "AC-1.2, AC-1.3", "unit", "a.ts § B", "x"]) }], ["a design with no table", { document: designed() }]]);

const NO_TESTS = [["AC-1", "the depth"], ["AC-2, AC-3", "a.ts § ` `"], ["AC-4", "-x.y § B"], ["AC-5", "pond § B"], ["AC-6", "a.ts § → T4"], ["AC-7", "a.ts §, then"], ["AC-8", "a.ts §§"]] as const;
rule(criterionNamesItsTest, wordings["criterion-names-its-test"], [
  ["a test that is no file, those with no title, and files that are none", { document: withTests(...NO_TESTS.map(([criterion, found]) => ["R", "a", criterion, "unit", found, "x"])) },
    { criteria: NO_TESTS.map(([criterion]) => criterion), found: NO_TESTS.map(([, found]) => found) }, ["AC-2, AC-3", "“the depth”", "§"]],
], [
  ["a test that stands, a new one and one a person makes", { document: withTests(TESTED, ["R", "a", "AC-2", "unit", "run `a.ts` new § B", "x"], ["R", "a", "AC-3", "Human", "Ada", "x"], ["R", "a", "AC-4", "t4", "Ada", "x"]) }],
  ["a row that names no criterion, which is told of by itself", { document: withTests(["R", "a", "it is deep", "unit", "nothing", "x"]) }],
]);

rule(namedTestStands, wordings["named-test-stands"], [
  ["a test that is said to stand and does not", { absent: [{ criterion: "AC-1.1", file: "tests/pond.test.ts", title: "DEPTH" }] }, { criteria: ["AC-1.1"], files: ["tests/pond.test.ts"], titles: ["DEPTH"] }, ["AC-1.1", "tests/pond.test.ts", "DEPTH", "new §"]],
], [["tests that are all there", { absent: [] }]]);

const POINTED = ["scale: wave", "design: specs/pond.md"];
rule(designIsStated, wordings["design-is-stated"], [
  ["a page with neither a design nor a file that has it", { file: FILE, document: headed(["scale: wave"], "## Goal"), pointed: null }, { file: FILE, wrong: "nowhere", pointer: "", leadsTo: "" }, ["## Design"]],
  ["a path that climbs out of its folder", { file: FILE, document: headed(["scale: epic", "design: specs/../../pond.md"], "## Design"), pointed: null }, { file: FILE, wrong: "climbs", pointer: "specs/../../pond.md", leadsTo: "" }, ["specs/../../pond.md", ".."]],
  ["a file that is not there, though the page has a design", { file: FILE, document: headed(POINTED, "## Design"), pointed: { file: "/a/specs/pond.md", document: null } }, { file: FILE, wrong: "absent", pointer: "specs/pond.md", leadsTo: "/a/specs/pond.md" }, ["specs/pond.md", "/a/specs/pond.md"]],
  ["a file with no design in it", { file: FILE, document: headed(POINTED), pointed: { file: "/a/specs/pond.md", document: headed([], "### Design") } }, { file: FILE, wrong: "without", pointer: "specs/pond.md", leadsTo: "/a/specs/pond.md" }, ["/a/specs/pond.md", "## Design"]],
], [
  ["a page with its design", { file: FILE, document: headed(["scale: wave"], "## Design"), pointed: null }],
  ["a file that has it", { file: FILE, document: headed(POINTED), pointed: { file: "/a/specs/pond.md", document: headed([], "## Design") } }],
  ["one whose name holds two dots", { file: FILE, document: headed(["scale: wave", "design: specs/a..b.md"]), pointed: { file: "/a/specs/a..b.md", document: headed([], "## Design") } }],
  ["a design that is waived, whatever else it says", { file: FILE, document: headed(["scale: wave", "design-waived: by Ada", "design: ../x"]), pointed: null }],
  ["a page of the smallest scale", { file: FILE, document: headed(["scale: task"]), pointed: null }],
]);

const ofRecords = (step: string, ...adrs: readonly string[]): WrittenDocument => headed(["scale: wave", `sdlc-step: ${step}`, `adrs: ${adrs.join(" · ")}`]);
const THERE = { stated: "adrs/adr-0001.md", file: "/a/adrs/adr-0001.md", isThere: true } as const;
rule(decisionRecordsAreThere, wordings["decision-records-are-there"], [
  ["a record that is not there and a path that climbs out", { file: FILE, document: ofRecords("3", "adrs/adr-0001.md", "adrs/../adr-0002.md", "adrs/adr-0003.md"), found: [THERE, { stated: "adrs/adr-0003.md", file: "/a/adrs/adr-0003.md", isThere: false }] },
    { file: FILE, records: ["adrs/../adr-0002.md", "adrs/adr-0003.md"], wrong: ["climbs", "absent"], leadTo: ["", "/a/adrs/adr-0003.md"] }, ["adrs/../adr-0002.md", "/a/adrs/adr-0003.md"]],
  ["one that climbs out to a file that is there, and one that was not looked for", { file: FILE, document: ofRecords("4", "../adr-0002.md", "adrs/adr-0004.md"), found: [{ stated: "../adr-0002.md", file: "/a/adr-0002.md", isThere: true }] },
    { file: FILE, records: ["../adr-0002.md", "adrs/adr-0004.md"], wrong: ["climbs", "absent"], leadTo: ["", ""] }, ["../adr-0002.md", "adrs/adr-0004.md"]],
], [
  ["records that are there", { file: FILE, document: ofRecords("3", "adrs/adr-0001.md"), found: [THERE] }],
  ["a page before the plan, whose records may still be written", { file: FILE, document: ofRecords("2", "adrs/adr-0003.md"), found: [] }],
  ["a page that names none", { file: FILE, document: headed(["scale: wave", "sdlc-step: 4"]), found: [] }],
  ["a page that does not say its step", { file: FILE, document: headed(["scale: wave", "adrs: adrs/adr-0003.md"]), found: [] }],
]);

rule(architectureIsCalled, wordings["architecture-is-called"], [
  ["a plan that says neither whether an architecture is owed nor why", { document: headed(["architecture-reason:"]) }, { missing: ["architecture", "architecture-reason"] }, ["architecture: required", "architecture-reason:"]],
  ["one that gives no reason", { document: headed(["architecture: exempt"]) }, { missing: ["architecture-reason"] }, ["architecture-reason:"]],
], [["a plan that says both", { document: headed(["architecture: exempt", "architecture-reason: one file"]) }]]);

const OWES_ONE = headed(["architecture: required"]);
const ARCHITECTURE = ["### Architecture", "", "- **Parts** — a pond", "  and a pipe", "- Changes:", "- the pipe", "", "**Connections** - water", "", "Surfaces. none: it is under ground", "* Data -- its depth"];
rule(architectureStatesItsParts, wordings["architecture-states-its-parts"], [
  ["a design that states none", { plan: OWES_ONE, design: designed("### Architecture"), pointed: null }, { missing: ["Parts", "Changes", "Connections", "Surfaces", "Data"], hasSection: false }, ["### Architecture", "Parts, Changes"]],
  ["one that leaves parts out, or says none of them", { plan: OWES_ONE, design: designed("### Architecture", "- Parts: . .", "- Changes — None.", "- Data: x"), pointed: null }, { missing: ["Parts", "Changes", "Connections", "Surfaces"], hasSection: true }, ["Parts, Changes, Connections, Surfaces"]],
  ["one that names a part in the words of another", { plan: OWES_ONE, design: designed(...ARCHITECTURE.slice(0, -1), "", "  Data: its depth"), pointed: null }, { missing: ["Data"], hasSection: true }, ["Data"]],
], [
  ["a design that states each", { plan: OWES_ONE, design: designed(...ARCHITECTURE), pointed: null }],
  ["a design whose file states each", { plan: OWES_ONE, design: designed(), pointed: designed(...ARCHITECTURE) }],
  ["a design that states each, whose file states none", { plan: OWES_ONE, design: designed(...ARCHITECTURE), pointed: designed() }],
  ["a plan that owes none", { plan: headed(["architecture: exempt"]), design: designed(), pointed: null }],
]);

rule(planHoldsNoState, wordings["plan-holds-no-state"], [
  ["each section, column and setting that the run's record holds now", { file: FILE, document: headed(["current: 4", "approved-by: Ada"], "## verification Matrix", ...tasks([{}], ["id", "status", "step", "worktree"]), "## SDLC State now", "## Handoff") },
    { file: FILE, sections: ["verification Matrix", "SDLC State now", "Handoff"], columns: ["status", "worktree"], settings: ["current", "approved-by"] }, ["status, worktree", "current, approved-by", "verification Matrix"]],
], [["a plan with the nine columns", { file: FILE, document: headed(["goals: x"], ...tasks([{}]), "## Handoffs") }]]);

// ---- the cells of the tasks

rule(planHasItsTasks, wordings["plan-has-its-tasks"], [
  ["a plan without the section", { document: headed([], "## Tasks of it"), adding: false }, { missing: "section" }, ["## Tasks"]],
  ["one with no table, where a task is added", { document: headed([], "## Tasks", "Dig."), adding: true }, { missing: "table" }, ["table", "id, step, kind"]],
], [["a plan with both", { document: headed([], ...tasks([{}])), adding: true }], ["a section with no table, where the plan is approved", { document: headed([], "## Tasks", "Dig."), adding: false }]]);

rule(tasksTableHasItsColumns, wordings["tasks-table-has-its-columns"], [
  ["each column that is missing", planOf([], ...tasks([{}], ["id", "step", "kind", "task", "size", "files"])), { columns: ["deps", "serves"] }, ["deps, serves"]],
], [["a table with all but the one for what a task leaves", planOf([], ...tasks([{}], TASK_COLUMNS.filter((column) => column !== "artifact")))]]);

rule(taskRowFitsItsColumns, wordings["task-row-fits-its-columns"], [
  ["a row with more cells than columns", withTasks({ task: "Dig | fill" }), { tasks: ["T1"] }, ["T1", "\\|"]],
], [["a row with a mark that divides no cell", withTasks({ task: "Dig \\| fill" })]]);

rule(taskHasAnIdOfItsOwn, wordings["task-has-an-id-of-its-own"], [
  ["an id of another form and one given twice", withTasks({ id: "one" }, { id: "T2" }, { id: "T2" }), { tasks: ["one", "T2"], wrong: ["form", "twice"] }, ["“one”", "T2"]],
], [["ids that differ", withTasks({}, { id: "T2" })]]);

rule(taskHasAStep, wordings["task-has-a-step"], [
  ["a step that is none a task may have, and none", withTasks({ step: "2" }, { id: "T2", step: "" }), { tasks: ["T1", "T2"], found: ["2", ""] }, ["T1", "“2”", "T2", "3 to 9"]],
], [["the first and the last", withTasks({ step: "3" }, { id: "T2", step: "9" })]]);

rule(taskHasAKind, wordings["task-has-a-kind"], [
  ["a kind there is none of, and none", withTasks({ kind: "dig" }, { id: "T2", kind: "" }), { tasks: ["T1", "T2"], found: ["dig", ""] }, ["“dig”", "build", "correction"]],
], [["a kind by its word", withTasks({ kind: "doc" })]]);

rule(questionsAreAReviews, wordings["questions-are-a-reviews"], [
  ["questions of a task that is no review, and a list that is none", withTasks({ task: "Dig · questions: evidence" }, { id: "T2", kind: "review", task: "Read · questions: style" }), { tasks: ["T1", "T2"], found: ["evidence", "style"], wrong: ["no-review", "no-list"] }, ["T1", "only a review", "“style”", "evidence, adversarial, structure"]],
], [["a review's questions", withTasks({ kind: "review", task: "Read · questions: evidence,structure" })]]);

rule(taskWaitsForWhatIsThere, wordings["task-waits-for-what-is-there"], [
  ["each wait that names nothing", withTasks({ deps: "T9, T1 T2" }, { id: "T2", deps: "approval:" }), { tasks: ["T1", "T1", "T2"], found: ["T9", "T1 T2", "approval:"] }, ["“T9”", "approval:<name>", "ext:<name>"]],
], [["a task, an approval and something outside", withTasks({ deps: "T2, approval:plan, ext:dns" }, { id: "T2" })]]);

rule(correctionFollowsTheMerge, wordings["correction-follows-the-merge"], [
  ["a correction before the merge, and one after the close", withTasks({ kind: "correction", step: "4" }, { id: "T2", kind: "correction", step: "9" }), { tasks: ["T1", "T2"] }, ["T1, T2", "step 8"]],
], [["a correction after it", withTasks({ kind: "correction", step: "8" }, { id: "T2" })]]);

rule(filePatternHasNoBracket, wordings["file-pattern-has-no-bracket"], [
  ["a pattern with a bracket", withTasks({ files: "a/[bc].ts, a/b]!" }), { tasks: ["T1", "T1"], found: ["a/[bc].ts", "a/b]"] }, ["“a/[bc].ts”", "* and ?"]],
], [["a pattern of the two marks there are", withTasks({ files: "a/*.ts, a/?.ts" })]]);

const criteriaFor = (...rows: readonly (readonly string[])[]): readonly string[] => ["## Test design", "", ...table(["Criterion", "Task"], ...rows)];
rule(criterionNamesATaskOfThePlan, wordings["criterion-names-a-task-of-the-plan"], [
  ["a criterion whose task is not in the table", { plan: planOf([], ...tasks([{}]), ...criteriaFor(["AC-1", "T1, T9"], ["AC-2", "9, T1"])).document, design: null }, { criteria: ["AC-1", "AC-2"], found: ["T9", "9"] }, ["AC-1", "“T9”"]],
  ["one of the design, where the plan has no table of tests", { plan: withTasks({}).document, design: headed([], ...criteriaFor(["AC-1", "one"])) }, { criteria: ["AC-1"], found: ["one"] }, ["AC-1"]],
], [
  ["tasks of the table, the close alone, and none", { plan: planOf([], ...tasks([{}]), ...criteriaFor(["AC-1", "T1"], ["AC-2", "9"], ["AC-3", ""], ["AC-3", "T9"], ["AC-4", "-"])).document, design: null }],
  ["a table that has no column for it", { plan: planOf([], ...tasks([{}]), "## Test design", "", ...table(["Criterion"], ["AC-1"])).document, design: null }],
]);

// ---- the order of the tasks

const A_TEST: Cells = { id: "T1", kind: "test", step: "5" };
const A_REVIEW: Cells = { id: "T2", kind: "review", step: "6" };
const THE_RELEASE: Cells = { id: "T3", kind: "doc", step: "7" };
const NOTHING = { begun: [], landed: [], dropped: [] } as const;
type Done = Partial<Record<keyof typeof NOTHING, readonly TaskId[]>>;
const after = (done: Done, ...rows: readonly Cells[]) => ({ ...withTasks(...rows), progress: { ...NOTHING, ...done } });
const swapped: readonly Cells[] = [{ ...A_TEST, step: "6" }, { ...A_REVIEW, step: "5" }];
rule(tasksKeepTheirOrder, wordings["tasks-keep-their-order"], [
  ["a test after the review", after({}, ...swapped), { tasks: ["T1"], are: ["test"], of: ["T2"], is: ["review"] }, ["T1", "T2", "step 5"]],
  ["a test below the release in the table, at one step", after({}, THE_RELEASE, { ...A_TEST, step: "7" }), { tasks: ["T1"], are: ["test"], of: ["T3"], is: ["release"] }, ["T1", "T3"]],
  ["a release before the review", after({}, THE_RELEASE, { ...A_REVIEW, step: "8" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3", "T2", "step 7"]],
  ["a release that landed before a review that reads earlier work too", after({ landed: ids("T4", "T3") }, { id: "T4" }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "T4" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3"]],
  ["one before a review that names no work", after({ landed: ids("T3") }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "approval:plan" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3"]],
  ["one that has not landed, before a review of work that has", after({ landed: ids("T4") }, { id: "T4" }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "T4" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3"]],
  ["one before a review that waits for itself", after({ landed: ids("T3") }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "T2" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3"]],
  ["one before a review of work that was dropped", after({ landed: ids("T3"), dropped: ids("T4") }, { id: "T4" }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "T4" }), { tasks: ["T3"], are: ["release"], of: ["T2"], is: ["review"] }, ["T3"]],
], [
  ["tests, then the review, then the release", after({}, A_TEST, A_REVIEW, THE_RELEASE)],
  ["a test above a review, at one step", after({}, { ...A_TEST, step: "6" }, A_REVIEW)],
  ["a review of work that landed after the release", after({ landed: ids("T3", "T4") }, { id: "T4" }, { id: "T5" }, THE_RELEASE, { ...A_REVIEW, step: "8", deps: "T4, T5, approval:plan" })],
  ["a pair of which both are done", after({ landed: ids("T1", "T2") }, ...swapped)],
  ["a pair of which one was dropped", after({ dropped: ids("T2") }, ...swapped)],
  ["a document that is written before the release", after({}, { ...THE_RELEASE, step: "6" }, { ...A_REVIEW, step: "8" })],
  ["a run that cannot be read, of which nothing is known", { ...withTasks(...swapped), progress: null }],
]);

rule(noCircleOfWaits, wordings["no-circle-of-waits"], [
  ["each circle once, in the order of its tasks", after({}, { deps: "T3" }, { id: "T2", deps: "T2" }, { id: "T3", deps: "T4" }, { id: "T4", deps: "T1" }, { id: "T5", deps: "T1" }), { circles: ["T1, T3, T4", "T2"] }, ["T1, T3, T4", "T2"]],
  ["one that goes through what a kind waits for", after({}, { kind: "integrate", step: "8", files: "-" }, { id: "T2", kind: "test", step: "6", files: "a.test.ts", deps: "T1" }), { circles: ["T1, T2"] }, ["T1, T2"]],
  ["one that goes through a file git cannot merge", after({}, { deps: "T2", files: "a.lock" }, { id: "T2", files: "a.lock!" }), { circles: ["T1, T2"] }, ["T1, T2"]],
  ["one in a run that cannot be read", { ...withTasks({ deps: "T1" }), progress: null }, { circles: ["T1"] }, ["T1"]],
], [
  ["tasks that follow each other", after({}, { files: "a.lock!" }, { id: "T2", deps: "T1", files: "a.lock" })],
  ["a circle one of whose tasks is begun", after({ begun: ids("T1") }, { deps: "T2" }, { id: "T2", deps: "T1" })],
  ["a circle one of whose tasks has landed, and one where one was dropped", after({ landed: ids("T1"), dropped: ids("T3") }, { deps: "T2" }, { id: "T2", deps: "T1" }, { id: "T3", deps: "T4" }, { id: "T4", deps: "T3" })],
  ["a task that waits for a review, which reads the code as it then is", after({}, { deps: "T2", files: "src/a.ts" }, A_REVIEW)],
  ["a file git can merge", after({}, { deps: "T2", files: "a.ts" }, { id: "T2", files: "a.ts" })],
]);

// ---- whether the plan can be carried out

const ofTests = (...rows: readonly (readonly string[])[]): { readonly plan: WrittenDocument; readonly design: WrittenDocument } => ({ plan: withTasks({}).document, design: withTests(...rows) });
rule(planHasCriteria, wordings["plan-has-criteria"], [
  ["a plan whose design has no criterion, nor has it one itself", ofTests(), { section: "Test design" }, ["## Test design"]],
  ["a plan with no design", { plan: withTasks({}).document, design: null }, { section: "Test design" }, ["## Test design"]],
], [["a design with one", ofTests(TESTED)], ["a plan with one of its own", { plan: withTests(TESTED), design: null }]]);

rule(criterionSaysHowItIsTested, wordings["criterion-says-how-it-is-tested"], [
  ["a type there is none of, and no fault", ofTests(["R", "a", "AC-1, AC-2", "manual", "x", "—"], ["R", "a", "AC-1", "no", "x", ""], ["R", "a", "AC-3", "t5", "x", "y"]), {
    criteria: ["AC-1", "AC-1", "AC-2", "AC-2", "AC-3"], wrong: ["type", "fault", "type", "fault", "type"], found: ["manual", "—", "manual", "—", "t5"],
  }, ["AC-1", "“manual”", "static, unit, hermetic, live, human, measure", "Fails when"]],
], [["each type by its word and by its number", ofTests(...["static", "Unit", "hermetic", "live", "human", "measure", "T0", "t4"].map((type, at) => ["R", "a", `AC-${at}`, type, "x", "y"]))], ["a plan with a table of its own, whatever its design says", { plan: withTests(TESTED), design: withTests(["R", "a", "AC-1", "manual", "x", ""]) }]]);

rule(walkIsPlanned, wordings["walk-is-planned"], [["a plan that owes a walk and has none", planOf(["walk: required"], ...tasks([{}])), { walk: "required" }, ["walk: exempt"]]], [
  ["one with a walk", planOf(["walk: required"], ...tasks([{ kind: "walk" }]))], ["one that owes none", planOf(["walk: exempt"], ...tasks([{}]))],
]);

const EACH_WRITES = "record/a.md, .bionic/a.md, adrs/a.md, tests/CENSUS.md, tests/timing.tsv";
rule(waitOnASharedFileSaysWhy, wordings["wait-on-a-shared-file-says-why"], [
  ["a wait on a task that writes the same file", withTasks({ files: "src/*.ts" }, { id: "T2", deps: "T1", files: "src/a.ts" }), { tasks: ["T2"], waitFor: ["T1"] }, ["T2", "T1", "waits-row:"]],
  ["one that says why and then nothing", withTasks({ files: "src/a.ts" }, { id: "T2", deps: "T1", files: "src/a.ts", task: "Fill · waits-row:  · adds: 3" }), { tasks: ["T2"], waitFor: ["T1"] }, ["T2"]],
  ...([["src/pond/", "src/pond/a.ts"], ["src/pond", "src/pond/a.ts"], ["a.ts", "src/a.ts"], ["src/a.ts", "a.ts"], ["src/?.ts", "src/a.ts"], ["src/*.ts", "src/a*"]] as const)
    .map(([files, other]) => [`one where ${files} may name the file of ${other}`, withTasks({ files }, { id: "T2", deps: "T1", files: other }), { tasks: ["T2"], waitFor: ["T1"] }, ["T2"]] as const),
], [
  ["one that says why", withTasks({ files: "src/a.ts" }, { id: "T2", deps: "T1", files: "src/a.ts", task: "Fill · waits-row: its depth" })],
  ["one on a task that writes other files", withTasks({ files: "src/a.ts" }, { id: "T2", deps: "T1", files: "src/b.ts" })],
  ["one on a task whose file begins as its own does", withTasks({ files: "src/po, src/*.ts" }, { id: "T2", deps: "T1", files: "src/pond/a.js, src/b.js" })],
  ["one over a document, or a list every test changes", withTasks({ files: EACH_WRITES }, { id: "T2", deps: "T1", files: EACH_WRITES })],
  ["one on a file git cannot merge, which is reason enough", withTasks({ files: "src/a.lock" }, { id: "T2", deps: "T1", files: "src/a.lock!" })],
  ["tasks that share a file and do not wait", withTasks({ files: "src/a.ts" }, { id: "T2", files: "src/a.ts" })],
  ["waits in a circle, which is told of by itself", withTasks({ files: "src/a.ts", deps: "T2" }, { id: "T2", deps: "T1", files: "src/a.ts" })],
]);

rule(filesArePaths, wordings["files-are-paths"], [
  ["words that are no path, a place nobody filled in, and none", withTasks({ files: "src/a.ts, the page" }, { id: "T2", files: "src/<name>.ts" }, { id: "T3", files: "none" }), { tasks: ["T1", "T2", "T3"], found: ["the page", "src/<name>.ts", "none"] }, ["T1", "“the page”"]],
], [["paths, one of them twice", withTasks({ files: "`src/a.ts`, src/a.ts, README, b/!" })], ["a cell with nothing or a dash", withTasks({}, { id: "T2", files: "—" }, { id: "T3", files: "-" })]]);

const reuse = (words: string, kind = "build"): PlanText => planOf([], ...tasks([{ kind }]), "## T1 — Dig", "", ...words.split("\n"));
rule(taskSaysWhatItReuses, wordings["task-says-what-it-reuses"], [
  ["a build, a test and a correction with no section", withTasks({}, { id: "T2", kind: "doc" }, { id: "T3", kind: "test" }, { id: "T4", kind: "correction", step: "8" }), { tasks: ["T1", "T3", "T4"] }, ["T1, T3, T4", "searched '<pattern>' in <paths>"]],
  ["a search for a mark alone", reuse("reuse: searched '-' in src · reused a.ts"), { tasks: ["T1"] }, ["T1"]],
  ["a form nobody filled in", reuse("reuse: searched '<pattern>' in src · reused a.ts"), { tasks: ["T1"] }, ["T1"]],
  ["a reason that is none", reuse("reuse: searched 'dig' in src · none fits: none."), { tasks: ["T1"] }, ["T1"]],
  ["a line in a block of code", reuse("```\nreuse: searched 'dig' in src · reused a.ts\n```"), { tasks: ["T1"] }, ["T1"]],
  ["a second line where the first says nothing", reuse("reuse: nothing\nreuse: searched 'dig' in src · reused a.ts"), { tasks: ["T1"] }, ["T1"]],
], [
  ["what it reuses, in a list", reuse("- Reuse: searched 'dig' in src tests · reused src/a.ts", "correction")],
  ...["1. ", "2) ", "* ", "  "].map((mark) => [`a line that begins with “${mark}”`, reuse(`${mark}Reuse : searched 'dig' in src · reused src/a.ts`)] as const),
  ["why nothing fits", reuse("reuse: searched 'dig' in src · none fits: each digs by hand", "test")],
]);

/** The words both the plan and the brief of a task may say of what was searched for, and whether they say it: as 2.16.0 takes them. */
const SEARCHES: readonly (readonly [string, boolean])[] = [
  ["searched 'dig' in src · reused src/a.ts", true], ["searched 'graben, é' in src · reused src/a.ts", true], ["searched 'é' in src · reused src/a.ts", true], ["searched 'dig' in 池 · none fits: 深", true],
  ["searched '٣' in src · reused src/a.ts", true], ["searched '½' in src · reused src/a.ts", false], ["searched '→' in src · reused src/a.ts", false],
  ["searched 'dig' in src · reused x · reused -", true], ["searched 'dig' in src · reused x · none fits: none", false], ["searched 'dig' in <paths> · reused src/a.ts", false],
];
describe("SEARCHED", () => {
  test.each(SEARCHES)("the plan and the brief judge alike: %s", (words, says) => {
    const ofPlan = taskSaysWhatItReuses.consult(reuse(`reuse: ${words}`)) === null;
    const ofBrief = noStartWithoutSearchForReuse.consult({ task: valueOf(parseId("task", "T1")), kind: "build", brief: readBrief(`Row: T1\nreuse: ${words}`) }) === null;
    expect({ ofPlan, ofBrief }).toEqual({ ofPlan: says, ofBrief: says });
  });
});

const DEALS_THREE = ["rigor: single", "scale: task"];
rule(taskNamesItsRecords, wordings["task-names-its-records"], [
  ["a walk, a check and a test with no record, and a review with fewer than it has questions", planOf(DEALS_THREE, ...tasks([
    { kind: "walk", files: "record/a.progress.md, record/assumptions.md, record/a.txt, docs/a.md" }, { ...A_REVIEW, files: "record/a.md, `record/a.md`" }, { id: "T3", kind: "verify" }, { id: "T4", kind: "test" },
  ])), { tasks: ["T1", "T2", "T3", "T4"], named: ["0", "1", "0", "0"], owed: ["1", "3", "1", "1"] }, ["T1", "T2 names 1 of 3", "record/"]],
], [
  ["a record for each", planOf(DEALS_THREE, ...tasks([{ kind: "test", files: "record/a.md, record/b.md" }, { ...A_REVIEW, files: "record/a.md, `record/b.md`, .bionic/docs/record/c.md" }]))],
  ["as many as the questions a review is dealt", withTasks({ ...A_REVIEW, task: "Read · questions: evidence,structure", files: "record/a.md, record/b.md" })],
  ["a task that builds, and a review whose plan deals nothing", withTasks({}, A_REVIEW)],
]);

rule(reviewLeavesItsFirstRecord, wordings["review-leaves-its-first-record"], [
  ["a review whose artifact is another file", withTasks({ ...A_REVIEW, files: "a.ts, record/a.md, record/b.md", artifact: "record/b.md" }), { tasks: ["T2"], found: ["record/b.md"], first: ["record/a.md"] }, ["T2", "“record/b.md”", "record/a.md"]],
], [
  ["its first record", withTasks({ ...A_REVIEW, files: "a.ts, record/a.md, record/b.md", artifact: "record/a.md" })],
  ["a review with no record, and another task", withTasks({ ...A_REVIEW, files: "a.ts", artifact: "x" }, { files: "record/a.md", artifact: "x" })],
]);

const read = (rigor: string, scale: string, task: string): PlanText => planOf([rigor, scale], ...tasks([{ ...A_REVIEW, task }]));
rule(reviewIsOneRoles, wordings["review-is-one-roles"], [
  ["questions of two roles", read("rigor: double", "scale: wave", "Read · questions: evidence,structure"), { tasks: ["T2"], questions: ["evidence, structure"], rigor: "double", scale: "wave" }, ["T2", "evidence, structure", "double"]],
  ["a review that names none, where its rigor deals them to two", read("rigor: double", "scale: wave", "Read"), { tasks: ["T2"], questions: ["evidence, adversarial, structure"], rigor: "double", scale: "wave" }, ["T2"]],
  ["a review of a plan that deals nothing", read("rigor: single", "x: y", "Read"), { tasks: ["T2"], questions: [""], rigor: "single", scale: "" }, ["T2", "scale"]],
  ["one that names its question, of such a plan", read("rigor: double", "x: y", "Read · questions: evidence"), { tasks: ["T2"], questions: ["evidence"], rigor: "double", scale: "" }, ["T2", "scale"]],
], [
  ["the two that are one role's", read("rigor: double", "scale: wave", "Read · questions: adversarial,structure")],
  ["all three where one role reads them all", read("rigor: single", "scale: task", "Read")],
]);

rule(questionsEndTheTask, wordings["questions-end-the-task"], [["words after the questions", withTasks({ ...A_REVIEW, task: "Read · questions: evidence · whole" }), { tasks: ["T2"] }, ["T2", "last"]]], [
  ["questions at the end", withTasks({ ...A_REVIEW, task: "Read · whole · questions: evidence" })], ["a review that names none", withTasks({ ...A_REVIEW, task: "Read · whole" })],
]);

// ---- sizes and forecasts

rule(growthLimitIsStated, wordings["growth-limit-is-stated"], [
  ["an amount of lines with no word on going over it", planOf(["overrun-tests: 0"], ...tasks([{ task: "Dig · adds: 1,200 · tests-adds: 3" }, { id: "T2", task: "tools-removes:2" }])), { limits: ["code", "tools"] }, ["overrun-code:", "overrun-tools:"]],
  ["an amount that is none", planOf([], ...tasks([{ task: "Dig · tests-adds: 0" }])), { limits: ["tests"] }, ["overrun-tests:"]],
], [["a limit for each amount", planOf(["overrun-code: 10"], ...tasks([{ task: "Dig · removes: 0" }]))], ["tasks that state none, and a word that ends as the mark does", planOf([], ...tasks([{ task: "it re-adds: 5 · adds: many" }]))]]);

rule(testsGrowWithAReason, wordings["tests-grow-with-a-reason"], [
  ["tests that grow faster than the program", planOf([], ...tasks([{ task: "adds: 10 · removes: 4 · tests-adds: 9" }, { id: "T2", task: "tests-removes: 1" }])), { tests: 8, code: 6 }, ["+8", "+6", "tests-growth-reason:"]],
], [
  ["a reason", planOf(["tests-growth-reason: old code"], ...tasks([{ task: "adds: 1 · tests-adds: 2" }]))],
  ["tests that grow as the program does", planOf([], ...tasks([{ task: "adds: 2 · tests-adds: 2" }]))],
  ["a program that grows by more than a thousand", planOf([], ...tasks([{ task: "adds: 1,200 · tests-adds: 2" }]))],
  ["tests that do not grow, beside a program that shrinks", planOf([], ...tasks([{ task: "removes: 9 · tests-adds: 2 · tests-removes: 2" }]))],
]);

rule(fixesAreForecast, wordings["fixes-are-forecast"], [
  ["a plan that says none", { document: headed([]) }, { found: "" }, ["fix-forecast: 3"]], ["one that says it in words", { document: headed(["fix-forecast: a few"]) }, { found: "a few" }, ["“a few”"]],
], [["a number", { document: headed(["fix-forecast: 0"]) }]]);

// ---- what is chosen

describe("task-waits-for", () => {
  tried.add(taskWaitsFor.name);
  function waits(head: readonly string[], ...rows: readonly Cells[]): Readonly<Record<string, readonly string[]>> {
    const { reading } = planOf(head, ...tasks(rows));
    if (!reading.valid) throw new Error("the plan has a fault");
    return Object.fromEntries([...taskWaitsFor.decide(reading.plan)].map(([id, all]) => [id, all.map(({ on, isStated, tasks: of }) => {
      const what = on.on === "task" ? on.task : "name" in on ? `${on.on} ${on.name}` : on.on;
      return `${isStated ? "says " : ""}${what}${on.on === "task" || of.length === 0 ? "" : ` (${of.join(", ")})`}`;
    })]));
  }
  const code: Cells = { files: "src/a.ts" };
  test("what its cell names comes first and is not said again", () => {
    expect(waits([], { deps: "T2, approval:plan, ext:dns" }, { id: "T2" })).toEqual({ T1: ["says T2", "says approval plan", "says outside dns"], T2: ["approval plan"] });
  });
  test("a test, a walk, a check and a document wait for the code, and for none that waits for it too at their own step or later", () => {
    expect(waits([], { ...code }, { id: "T2", kind: "test", step: "5", ...code }, { id: "T3", kind: "verify", step: "5", ...code }, { id: "T4", kind: "doc", step: "6", files: "docs/a.md" }, { id: "T5", kind: "walk", step: "5", files: "record/a.md" })).toEqual({
      T1: ["approval plan"], T2: ["approval plan", "code (T1)"], T3: ["approval plan", "code (T1)"], T4: ["approval plan", "code (T1, T2, T3)"], T5: ["approval plan", "code (T1)"],
    });
  });
  test("a test after the reviews waits for them", () => {
    expect(waits([], { kind: "test", step: "6" }, { ...A_REVIEW, task: "Read · questions: structure" })["T1"]).toEqual(["approval plan", "reviews (T2)", "code"]);
  });
  test("a review of the evidence waits for each walk and each earlier test, and one that writes code for no test", () => {
    const ofReview = (cells: Cells): readonly string[] | undefined => waits([], { ...A_TEST, ...code }, { id: "T4", kind: "test", step: "6" }, { id: "T5", kind: "walk", step: "7" }, { ...A_REVIEW, ...cells })["T2"];
    expect(ofReview({})).toEqual(["approval plan", "code (T1)", "T1", "T5"]);
    expect(ofReview({ task: "Read · questions: evidence,structure", ...code })).toEqual(["approval plan", "code (T1)", "T5"]);
    expect(ofReview({ task: "Read · questions: structure" })).toEqual(["approval plan", "code (T1)"]);
  });
  test("the merge waits for the tests, the reviews, the code, the release's approval and every earlier step", () => {
    const rows: readonly Cells[] = [{ kind: "integrate", step: "8", ...code }, { ...A_TEST, id: "T4" }, A_REVIEW, { id: "T8", kind: "verify", step: "5" }, { id: "T5", ...code }, { id: "T6", kind: "close", step: "9", ...code }, { id: "T7", kind: "correction", step: "8", ...code }];
    expect(waits([], ...rows)).toMatchObject({ T1: ["full-test-run (T4, T8)", "reviews (T2)", "code (T5, T6)", "earlier-steps"], T6: ["merge (T1)", "earlier-steps"], T7: ["merge (T1)"] });
    expect(waits(["regression: no"], ...rows, THE_RELEASE)["T1"]).toEqual(["reviews (T2)", "code (T5, T6)", "approval release", "earlier-steps"]);
  });
  test("a correction is waited for only by another correction and by a later step", () => {
    const correction: Cells = { id: "T2", kind: "correction", step: "8", ...code };
    expect(waits([], { kind: "doc", step: "8" }, correction, { id: "T3", kind: "doc", step: "9" })).toMatchObject({ T1: ["approval plan", "code"], T3: ["approval plan", "code (T2)"] });
  });
});

// ---- a task that a call names, and dropping one

const two = { tasks: new Map(ids("T1", "T2").map((id) => [id, null] as const)) };
rule(namedTaskIsOfThePlan, wordings["named-task-is-of-the-plan"], [
  ["a task the plan does not have", { task: "T3", plan: two }, { task: "T3", tasks: ["T1", "T2"] }, ["has no task T3", "Its tasks are: T1, T2.", "task add"]],
  ["any task where the plan has none", { task: "T1", plan: { tasks: new Map() } }, { task: "T1", tasks: [] }, ["The plan has no task."]],
], [["one of the plan's", { task: "T2", plan: two }]]);
const faultAt = (task: string, column: string | null, why: PlanFault["why"], found: string | null): PlanFault => ({ line: 1, in: { part: "task", task, column }, why, found });
const atHead: PlanFault = { line: 1, in: { part: "header", setting: "scale" }, why: "missing", found: null };
rule(namedTaskCanBeRead, wordings["named-task-can-be-read"], [
  ["a task whose row has a fault", { task: "T1", faults: [atHead, faultAt("T2", "step", "missing", null), faultAt("T1", "kind", "not-understood", "digging")] }, { task: "T1", columns: ["kind"], why: ["not-understood"], found: ["digging"] },
    ["row of T1 is not understood", "`kind` says “digging”", "Mend the row"]],
  ["one with several, each of them told", {
    task: "T1", faults: [faultAt("T1", null, "not-understood", null), faultAt("T1", "step", "missing", null), faultAt("T1", "id", "given-twice", "T1"), faultAt("T1", "deps", "names-nothing", "T9"), faultAt("T1", "task", "out-of-place", "structure")],
  }, { task: "T1", columns: ["", "step", "id", "deps", "task"], why: ["not-understood", "missing", "given-twice", "names-nothing", "out-of-place"], found: ["", "", "T1", "T9", "structure"] },
    ["The row has more cells than the table has columns", "`step` says nothing", "`id` is the id of another row too", "`deps` names “T9”, which is no task", "deals the questions “structure” to a task that is no review"]],
], [["one whose row has none, whatever another lacks", { task: "T1", faults: [atHead, faultAt("T2", "step", "missing", null)] }], ["any where the plan has none", { task: "T1", faults: [] }]]);
const other = { tasks: new Map(ids("T3").map((id) => [id, null] as const)) };
rule(noStartOutsideTheApprovedPlan, wordings["no-start-outside-the-approved-plan"], [
  ["a task that came into the plan after its approval", { task: "T3", approved: [two] }, { task: "T3", isApproved: true }, ["T3 was not started", "task add"]],
  ["any task of a plan nobody approved", { task: "T1", approved: [] }, { task: "T1", isApproved: false }, ["has not approved the plan"]],
], [["one the approved plan has", { task: "T1", approved: [two] }], ["one that was registered since", { task: "T3", approved: [two, other] }]]);
rule(noStartOfLandedTask, wordings["no-start-of-landed-task"], [["a task that has landed", { task: "T1", hasLanded: true }, { task: "T1" }, ["T1 was not started", "has landed", "task add"]]],
  [["any other", { task: "T1", hasLanded: false }]]);
rule(dropFollowsTheApprovedPlan, wordings["drop-follows-the-approved-plan"], [
  ["a drop at the step of the plan", { task: "T1", step: 3 }, { task: "T1", step: 3 }, ["the run stands at step 3", "by an edit"]], ["one at the first step", { task: "T1", step: 0 }, { task: "T1", step: 0 }, ["step 0"]],
], [["one at the step of the work", { task: "T1", step: 4 }], ["one at a later step", { task: "T1", step: 7 }]]);
rule(noDropOfLandedTask, wordings["no-drop-of-landed-task"], [["a task that has landed", { task: "T1", hasLanded: true }, { task: "T1" }, ["T1 was not dropped", "has landed", "task add"]]],
  [["any other", { task: "T1", hasLanded: false }]]);
rule(noDropOfTaskAtWork, wordings["no-drop-of-task-at-work"], [
  ["a task an agent works on", { task: "T1", waitsToLand: false, agents: ["digger"] }, { task: "T1", agents: ["digger"], waitsToLand: false }, ["digger works on it", "agent request-stop", "agent confirm-stopped"]],
  ["one two agents work on", { task: "T1", waitsToLand: false, agents: ["a", "b"] }, { task: "T1", agents: ["a", "b"], waitsToLand: false }, ["a, b work on it"]],
  ["one that waits to land", { task: "T1", waitsToLand: true, agents: [] }, { task: "T1", agents: [], waitsToLand: true }, ["landing withdraw", "Then make this call again."]],
  ["one that waits to land while its agent goes on", { task: "T1", waitsToLand: true, agents: ["a"] }, { task: "T1", agents: ["a"], waitsToLand: true }, ["a works on it", "It waits to land"]],
], [["a task no agent has and that does not wait to land", { task: "T1", waitsToLand: false, agents: [] }]]);

// ---- the whole list, and the places of the shell

/** The rules no place of the list says, each with the function of the shell it is carried from. */
const WITHOUT_A_PLACE: Readonly<Record<string, string>> = {
  "full-test-runs-by-default": "plan_regression_at",
  "allowance-is-a-number": "plan_budget_faults",
  "architecture-is-called": "plan_call_faults",
  "architecture-states-its-parts": "plan_architecture_faults",
  "growth-limit-is-stated": "plan_budget_faults",
  "tests-grow-with-a-reason": "plan_growth_faults",
  "fixes-are-forecast": "plan_forecast_faults",
  "task-waits-for": "plan_read_waits",
  "named-task-can-be-read": "poker_verb_brief",
  "no-start-outside-the-approved-plan": "poker_verb_start",
  "no-start-of-landed-task": "poker_verb_start",
};
/** The lines of `plan.sh` that judge the record of a measurement, which a rule of the evidence does. */
const OF_THE_EVIDENCE: readonly number[] = [443, 458, 459, 460, 462, 464, 466, 468, 469, 470, 471];

describe("PLACES", () => {
  const places = placesOf("plan");
  const ofEvidence = places.filter(({ file, line: at }) => file.endsWith("/plan.sh") && OF_THE_EVIDENCE.includes(at));
  test("each place names a rule there is, a difference there is or why it has none, but those that are the evidence's", () => {
    expect(ofEvidence.length).toBe(OF_THE_EVIDENCE.length);
    expect(new Set(ofEvidence.map(({ carriedBy }) => carriedBy))).toEqual(new Set([""]));
    const ours = places.filter((place) => !ofEvidence.includes(place));
    expect(ours.length).toBe(125);
    expect(faultsIn(ours, rules)).toEqual([]);
    expect(faultsIn(WRONG_CARRIERS.flatMap((carriedBy) => ours.slice(0, 1).map((one) => ({ ...one, carriedBy }))), rules).length).toBe(WRONG_CARRIERS.length);
    expect(DIFFERENCES).toBeGreaterThan(12);
  });
  test("each rule carries a place, or is one of those that come from elsewhere", () => {
    // What the shell refuses of a drop stands in its list of the steps.
    const carrying = new Set([...places, ...placesOf("steps")].map(({ carriedBy }) => carriedBy));
    expect(rules.map(({ name }): string => name).filter((name) => !carrying.has(name)).toSorted()).toEqual(Object.keys(WITHOUT_A_PLACE).toSorted());
  });
  test("each rule of the module has its cases here, but the two the reader's test holds", () => {
    expect([...tried, "scale-sets-the-work", "full-test-runs-by-default"].toSorted()).toEqual(rules.map(({ name }): string => name).toSorted());
  });
});
