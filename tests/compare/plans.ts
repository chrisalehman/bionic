// The plans the comparisons with the shell are made on: every one the released tests hold at the version the new core reads, and as many
// more made from the words a header and a cell take and do not take. The made ones are the same on every run.
import { KINDS, TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { documents } from "../formats/documents/inputs.ts";
import { documentOf } from "../formats/documents/reading.ts";
import { type Draws, some } from "../support/seeded.ts";

/** Each setting of a header with words it takes and words it does not. */
const SETTINGS: Readonly<Record<string, readonly string[]>> = {
  intent: ["build", "tune", "built"], rigor: ["single", "double", "Double"], scale: ["task", "wave", "epic", "waves"], walk: ["required", "exempt", "no"], architecture: ["required", "exempt", "-"],
  regression: ["yes", "no", "end", "5", "05", "10000", "never"], epic: ["07-orchard"], wave: ["02-pond"], "base-sha": ["0a1b2c3"], release: ["1.4.0", "v1.4.0"], deploy_target: ["none"],
  requirements: ["requirements/07-orchard.md"], spec: ["specs/07-orchard.spec.md", "/a/b.md"], "working-branch": ["wave/02-pond", "wave/02-pond since then", "\"'a\" b", "'", "\"' b\""], "integration-branch": ["main", "\"main\" b", "'dev'"],
  passes: ["2", "0", "1,000", "two"], "live-spend": ["25", "1,250", "$5"], "overrun-code": ["1,200", "0", "010", "x"], "overrun-comment": ["0", "1.5"], "overrun-tests": ["300", "300 lines"], "overrun-tools": ["40", ","],
  goals: ["Dry · under 5 min (run log)", "Dry; Wet · none ;; Deep · (a) two (b)(record/deep.md)", "a · b · c ()", ";", "a · b (c) d"],
};
const CELLS: Readonly<Record<(typeof TASK_COLUMNS)[number], readonly string[]>> = {
  id: ["T1", "T2", "T3", "T4", "T5", "T6", "T7", "T8", "T9", "T10", "T11", "T12", "T13", "T14", "T15", "one", "T1b", "pond.1"],
  step: ["4", "4", "4", "5", "6", "8", "3", "9", "05", "2", "10", "4a", ""],
  kind: [...Object.keys(KINDS), ...Object.keys(KINDS), ...Object.keys(KINDS), "Build", "close-out", ""],
  task: [
    "Dig the pond", "Dig \\| fill · complexity: standard", "Dig · complexity: complex", "a complexity: complex, no: complexity:standard", "no-complexity: complex", "complexity:hard · b", "", "complexity: complexes",
    "Read · questions: evidence", "Read · questions: structure,adversarial · whole", "Read · questions:evidence", "Read · questions: evidence,evidence", "Read · questions: style", "Read · questions: evidence, structure", "Read · questions:",
  ],
  deps: ["", "", "", "-", "T1", "T1, T2", "T3,T4", ", T2 ,,", "approval:plan", "approval:pond", "ext:dns.1, T1", "T99", "`T1`", "T1 T2", "ext:", "pond.1"],
  size: ["30", "30 min · adds: 200", "5-10", "", "~30", "small", "007"],
  serves: ["AC-1.1", "`AC-1.1`, REQ-7", "AC-2.1 AC-1.1", "", "-", "REQ-7,AC-2.1"],
  files: ["a/b.ts", "`a/b.ts`, ./docs/c.md!", "src/*.ts, x", "none", "", "the a.md page, d.lock!!", ",a.md,,?", "`./e f.md`"],
  artifact: ["record/w/T1.md", "`.bionic/docs/record/w/T1.md`", "./tests/a.test.ts", "none", "-", "", "a.md"],
};
export const row = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;

function madePlan(one: Draws["pick"], below: Draws["below"]): string {
  const settings = Array.from({ length: below(24) }, () => {
    const key = one(Object.keys(SETTINGS));
    return `${key}: ${below(12) === 0 ? "" : one(SETTINGS[key] ?? [])}`;
  });
  // Most tables are whole. Some lack a column, have one twice, or have one that says nothing of a task.
  const columns: readonly string[] = one([TASK_COLUMNS, TASK_COLUMNS, TASK_COLUMNS, TASK_COLUMNS.toReversed(), ["id", ...TASK_COLUMNS.slice(1).filter(() => below(6) > 0)], ["status", ...TASK_COLUMNS, "size", "deps"]]);
  const cell = (column: string, at: number): string => {
    if (column === "id" && below(8) > 0) return `T${at + 1}`;
    if (column === "task" && below(3) > 0) return one(["Dig", "Dig · complexity: complex", "Dig · complexity: standard"]);
    if (column === "step" && below(5) > 0) return "4";
    const known = TASK_COLUMNS.find((name) => name === column);
    return known === undefined ? "x" : one(CELLS[known]);
  };
  const rows = Array.from({ length: below(9) }, (_, at) => row([...columns.map((column) => cell(column, at)), ...(below(14) === 0 ? ["more"] : [])]));
  return [
    "---", "canonical_sdlc_version: 15", ...settings, "---", "", one(["## Tasks", "## Tasks", "## Tasks", "## Tasks of it", "## Work"]), "", row(columns), row(columns.map(() => "---")), ...rows, "",
  ].join("\n");
}
/** The shell asks a plan of this version alone for the nine columns of its table. */
const atItsVersion = (text: string): boolean => documentOf(text).head.values.canonical_sdlc_version === "15";
const made = some(33, 150, madePlan);
export const plans: readonly string[] = [...documents.filter(atItsVersion), ...made];
