// What a person writes is read in the shape the released pages describe: the head and the body of the requirements, the design and the
// plan, and the project's configuration. Each fault is named by its line, and a document that has one is read all the same, since
// whether it may stand is for a rule to say. That each setting reads as the shell reads it is in tests/compare/.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { configurationSettings, type ConfigurationFault, type ConfigurationValues, readConfiguration } from "../payload/ts/formats/documents/configuration.ts";
import { headSettings, type HeadValues } from "../payload/ts/formats/documents/head.ts";
import { type DocumentFault, readWrittenDocument, sectionOf, sectionsNamed, tableIn, type WrittenDocument } from "../payload/ts/formats/documents/written-document.ts";
import { FINAL_BUILD, fileAt, filesAt } from "../tools/ts/recorded.ts";
import { configurationOf, documentOf } from "./formats/documents/reading.ts";

const sectionNamed = (written: WrittenDocument, ...names: readonly string[]) => sectionsNamed(written, ...names)[0] ?? null;
const headed = (...lines: readonly string[]): string => `---\n${lines.join("\n")}\n---\n`;

const HEAD = `---
governing-skill: superpowers:writing-plans
sdlc-step: 3
epic: epic-07-orchard
wave: wave-02-pear-trees
canonical_sdlc_version: 15
intent: build
rigor: double
scale: wave
review-cadence: once
surface_type: cli-plugin
language: typescript
has_ui: false
multi_agent: true
deploy_target: n/a
model_plan: orchestrator opus; implementor sonnet
walk: required
architecture: exempt
architecture-reason: "one part, and nothing it connects to"
design-interview: true
regression: 10
integration-branch: main
adrs: adrs/epic-07-orchard/adr-001-a.md · adrs/epic-07-orchard/adr-002-b.md
---
`;
const REQUIREMENTS = `${HEAD}
# Pear trees

## Goal

The orchard gets pear trees beside its apple trees.

## Planting

Somebody can plant a pear tree.

### REQ-1: plant a tree

- AC-1.1 A tree planted stands the next day. Fails when: it is gone.
`;
const DESIGN = `${HEAD}
# Pear trees: the design

## Goal

Pear trees grow beside the apple trees.

## Design

- **D1: one row of trees** They stand in one row. (D1; REQ-1)

## Test design

| Requirement | Scenario | Criterion | Test type | Test | Fails when |
|---|---|---|---|---|---|
| REQ-1 | plant, then look | AC-1.1 | unit | \`tests/trees.test.ts\` § STANDS | the tree is not planted |
`;
const PLAN = `${HEAD}
# Pear trees: the plan

## Goal

Plant the pear trees.

## Tasks

| id | step | kind | task | deps | size | serves | files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | Dig \\| plant | — | 30 | AC-1.1 | src/trees.ts | record/wave-02-pear-trees/T1.md |
| T2 | 6 | review | Look at the trees | T1 | 20 | AC-1.1 | | record/wave-02-pear-trees/T2.md |

## T1: Dig

Builds: the row.

\`\`\`
## not a heading
\`\`\`
`;
const CONFIGURATION = `# What this project tells bionic.
test-command: bun test
test-files: tests/*.test.ts tests/*/*.test.ts
heavy-commands: bun run build, cargo build --release
release-check: bash tools/check.sh
landing-command: "bun run check"
generated docs/list.md: bun tools/list.ts
pr-draft: true
watch-interval: 5m
rigor-minimum: double

prose: notes/, TODO.md
screen-commands: fly deploy | public | Deploy the site?; stripe charge | paid | Charge the card?
`;

describe("SHAPE", () => {
  test("the three documents, as the pages describe them, are read with no fault", () => {
    for (const text of [REQUIREMENTS, DESIGN, PLAN]) {
      const { head, faults } = documentOf(text);
      expect(faults).toEqual([]);
      expect(head.values).toMatchObject({
        "governing-skill": "superpowers:writing-plans", "sdlc-step": 3, canonical_sdlc_version: "15", intent: "build", rigor: "double", scale: "wave", "review-cadence": "once",
        has_ui: false, multi_agent: true, walk: "required", architecture: "exempt", "architecture-reason": "one part, and nothing it connects to", "design-interview": true,
        regression: 10, adrs: ["adrs/epic-07-orchard/adr-001-a.md", "adrs/epic-07-orchard/adr-002-b.md"], "design-waived": null, goals: [],
      });
      expect(head.stated[0]).toEqual({ line: 2, key: "governing-skill", words: "superpowers:writing-plans" });
      expect(sectionNamed(documentOf(text), "Goal")).toMatchObject({ level: 2, title: "Goal" });
    }
  });

  test("a body keeps every line, under its heading and by its number", () => {
    const { before, sections } = documentOf(PLAN);
    expect(before.map(({ text }) => `${text}\n`).join("")).toBe(`${HEAD}\n`);
    expect(sections.map(({ line, level, title }) => [line, level, title])).toEqual([[26, 1, "Pear trees: the plan"], [28, 2, "Goal"], [32, 2, "Tasks"], [39, 2, "T1: Dig"]]);
    expect(sections.at(-1)?.lines).toEqual([
      { is: "prose", line: 40, text: "" }, { is: "prose", line: 41, text: "Builds: the row." }, { is: "prose", line: 42, text: "" },
      { is: "code", line: 43, text: "```" }, { is: "code", line: 44, text: "## not a heading" }, { is: "code", line: 45, text: "```" },
    ]);
    const kept = [...before, ...sections.flatMap(({ line, lines }) => [{ line, text: PLAN.split("\n")[line - 1] }, ...lines])];
    expect(kept.map(({ line }) => line)).toEqual(PLAN.trimEnd().split("\n").map((_, at) => at + 1));
    expect(kept.map(({ text }) => text).join("\n")).toBe(PLAN.trimEnd());
  });

  test("a table is read under its heading, each row with its line and its cells by the column's name", () => {
    const tasks = sectionNamed(documentOf(PLAN), "Tasks");
    const table = tasks && tableIn(tasks, "id");
    expect(table?.columns).toEqual(["id", "step", "kind", "task", "deps", "size", "serves", "files", "artifact"]);
    expect(table?.rows.map(({ line, cells }) => [line, cells[0], cells[3], cells[7]])).toEqual([[36, "T1", "Dig | plant", "src/trees.ts"], [37, "T2", "Look at the trees", ""]]);
    expect(table?.faults).toEqual([]);

    const criteria = sectionNamed(documentOf(DESIGN), "Test design", "Eval design");
    expect(criteria && tableIn(criteria, "criterion")?.columns).toEqual(["requirement", "scenario", "criterion", "test-type", "test", "fails-when"]);
    expect(tasks && tableIn(tasks, "criterion")).toBeNull();
    expect(sectionNamed(documentOf(PLAN), "Test design")).toBeNull();
  });

  test("the configuration, as the pages describe it, is read with no fault", () => {
    const { values, generated, faults } = configurationOf(CONFIGURATION);
    expect(faults).toEqual([]);
    expect(values).toMatchObject({
      "test-command": "bun test", "test-files": ["tests/*.test.ts", "tests/*/*.test.ts"], "heavy-commands": ["bun run build", "cargo build --release"], "landing-command": "bun run check",
      "pr-draft": true, "watch-interval": 300, "rigor-minimum": "double", prose: ["notes/", "TODO.md"], "release-limits": null,
      "screen-commands": [{ command: "fly deploy", class: "public", question: "Deploy the site?" }, { command: "stripe charge", class: "paid", question: "Charge the card?" }],
    });
    expect(generated).toEqual([{ line: 7, file: "docs/list.md", command: "bun tools/list.ts" }]);
  });

  test("a value has the type its setting declares", () => {
    expectTypeOf<HeadValues["intent"]>().toEqualTypeOf<"build" | "bugfix" | "refactor" | "tune" | "spike" | "incident-response" | null>();
    expectTypeOf<HeadValues["regression"]>().toEqualTypeOf<"yes" | "no" | "end" | number | null>();
    expectTypeOf<HeadValues["goals"]>().toEqualTypeOf<readonly (readonly string[])[]>();
    expectTypeOf<HeadValues["overrun-code"]>().toEqualTypeOf<number | null>();
    expectTypeOf<ConfigurationValues["pr-draft"]>().toEqualTypeOf<boolean | null>();
    expectTypeOf<ConfigurationValues["test-files"]>().toEqualTypeOf<readonly string[] | null>();
  });

  const AMOUNTS = ["passes", "live-spend", "overrun-code", "overrun-comment", "overrun-tests", "overrun-tools"] as const;
  const amounts: readonly (readonly [string, number | null, readonly string[]])[] = [
    ["40", 40, []], ["0", 0, []], ["010", 10, []], ["1,200", 1200, []], ["1,2,0,0,", 1200, []], ["\"1,000\"", 1000, []],
    [",", null, [","]], ["two", null, ["two"]], ["1.5", null, ["1.5"]], ["-3", null, ["-3"]], ["300 lines", null, ["300 lines"]], ["1, 200", null, ["1, 200"]],
  ];
  test("an amount is a whole number, with commas or without, and other words are named as they stand", () => {
    for (const key of AMOUNTS) {
      for (const [words, value, wrong] of amounts) {
        const { head, faults } = documentOf(headed("intent: build", `${key}: ${words}`));
        expect([key, words, head.values[key]]).toEqual([key, words, value]);
        expect(faults).toEqual(wrong.map((part) => ({ line: 3, how: "not-a-value", key, part, words: part })));
      }
    }
  });

  test("of an amount stated twice the first stands, and one with nothing after it is no amount", () => {
    const { head, faults } = documentOf(headed("passes: 1,000", "passes: 2", "overrun-code:", "overrun-tests: x", "overrun-tests: 5"));
    expect(head.values).toMatchObject({ passes: 1000, "overrun-code": null, "overrun-tests": null });
    expect(faults).toEqual([
      { line: 3, how: "again", key: "passes" }, { line: 4, how: "no-value", key: "overrun-code" }, { line: 5, how: "not-a-value", key: "overrun-tests", part: "x", words: "x" }, { line: 6, how: "again", key: "overrun-tests" },
    ]);
  });

  test("a branch is the first word of its line, without the marks about it", () => {
    const branches: readonly (readonly [string, string | null])[] = [["wave/02-pond", "wave/02-pond"], ["wave/02-pond since then", "wave/02-pond"], ["\"'a\" b", "a"], ["'dev'", "dev"], ["'", null], ["\"' b\"", null]];
    for (const key of ["working-branch", "integration-branch"] as const) {
      for (const [words, name] of branches) expect([words, documentOf(headed(`${key}: ${words}`)).head.values[key]]).toEqual([words, name]);
    }
  });

  const bodyOf = (...lines: readonly string[]): string => headed("intent: build") + lines.join("\n");
  const documentFaults: readonly (readonly [string, string, readonly DocumentFault[]])[] = [
    ["a document with no head", "# A title\n", [{ line: 1, how: "no-head" }]],
    ["a document with nothing in it", "", [{ line: 1, how: "no-head" }]],
    ["a byte order mark before the head", `\ufeff${headed("intent: build")}`, [{ line: 1, how: "no-head" }]],
    ["a head that does not end", "---\nintent: build\n", [{ line: 1, how: "head-not-closed" }]],
    ["a line of the head that states nothing", headed("intent: build", "", "# a remark", "  - one", "two words: x"), [{ line: 5, how: "no-setting" }, { line: 6, how: "no-setting" }]],
    ["a key stated again", headed("intent: build", "seed: a", "intent: tune", "seed: a"), [{ line: 4, how: "again", key: "intent" }, { line: 5, how: "again", key: "seed" }]],
    ["a key bionic does not read, stated again", headed("colour: red", "colour: blue"), [{ line: 3, how: "again", key: "colour" }]],
    ["a key with no value", headed("walk:", "seed: \"\""), [{ line: 2, how: "no-value", key: "walk" }, { line: 3, how: "no-value", key: "seed" }]],
    ["values that are none of their setting's", headed("intent: built", "rigor: Double", "regression: 010", "walk: no", "sdlc-step: three", "multi_agent: truest"),
      [["intent", "built"], ["rigor", "Double"], ["regression", "010"], ["walk", "no"], ["sdlc-step", "three"], ["multi_agent", "truest"]].map(([key = "", part = ""], at) => ({ line: at + 2, how: "not-a-value", key, part, words: part }))],
    ["a block that does not end", bodyOf("text", "```sh", "## Tasks", ""), [{ line: 5, how: "code-not-closed" }]],
  ];
  for (const [what, text, faults] of documentFaults) {
    test(`${what} is a fault named by its line`, () => {
      expect(documentOf(text).faults).toEqual(faults);
    });
  }

  test("a fault takes nothing else with it: the first of two lines stands, and what has no value is null", () => {
    const { head } = documentOf(headed("intent: build", "rigor: triple", "walk:", "intent: tune", "scale: task"));
    expect(head.values).toMatchObject({ intent: "build", rigor: null, walk: null, scale: "task" });
    expect(head.stated.map(({ key }) => key)).toEqual(["intent", "rigor", "walk", "intent", "scale"]);
    expect(documentOf(headed("goals: a; b ;; c", "goals: d", "goals: ;"))).toMatchObject({ head: { values: { goals: [["a", "b", "c"], ["d"], []] } }, faults: [] });
    expect(documentOf("---\nintent: build\n## Tasks\n")).toMatchObject({ head: { values: { intent: "build" } }, sections: [{ line: 3, title: "Tasks" }] });
    expect(sectionOf(documentOf(bodyOf("### T10: Plant", "one", "#### T1, dig", "two")), "T1")).toMatchObject({ line: 6, level: 4, lines: [{ line: 7, text: "two" }] });
  });

  test("a row wider than its table, a row without its key and a column named twice are faults of the table", () => {
    const tasks = sectionNamed(documentOf(bodyOf("## Tasks", "| id | size | Size |", "|---|---|---|", "| T1 | 3 | 4 | 5 |", "| T2 |", "| | 3 | 4 |")), "Tasks");
    expect(tasks && tableIn(tasks, "id")).toEqual({
      line: 5, columns: ["id", "size", "size"], rows: [{ line: 7, cells: ["T1", "3", "4"] }, { line: 8, cells: ["T2", "", ""] }],
      faults: [{ line: 5, how: "column-again", column: "size" }, { line: 7, how: "too-many-cells" }, { line: 9, how: "no-key" }],
    });
  });

  const configurationFaults: readonly (readonly [string, string, readonly ConfigurationFault[]])[] = [
    ["a line that states nothing", "test-command: a\n\n  # a remark\n- b\n", [{ line: 4, how: "no-setting" }]],
    ["a setting bionic does not have", "test-comand: a\nrigor-floor: double\n", [{ line: 1, how: "unknown", key: "test-comand" }, { line: 2, how: "unknown", key: "rigor-floor" }]],
    ["a setting stated again", "test-command: a\ntest-command: b\ngenerated f: x\ngenerated f: y\n", [{ line: 2, how: "again", key: "test-command" }, { line: 4, how: "again", key: "generated f" }]],
    ["a setting with no value", "pr-draft:\ngenerated f:\n", [{ line: 1, how: "no-value", key: "pr-draft" }, { line: 2, how: "no-value", key: "generated f" }]],
    ["values that are none of their setting's", "pr-draft: yes\ndecision-line: 0\nwatch-interval: soon\nnotify-repeat: 30m later\n",
      [["pr-draft", "yes"], ["decision-line", "0"], ["watch-interval", "soon"], ["notify-repeat", "later", "30m later"]].map(([key = "", part = "", words = part], at) => ({ line: at + 1, how: "not-a-value", key, part, words }))],
    ["a setting read only where its line begins with it", "  farm-out-mode: off\nrigor-minimum : double\n", [{ line: 1, how: "not-at-the-start", key: "farm-out-mode" }, { line: 2, how: "not-at-the-start", key: "rigor-minimum" }]],
  ];
  for (const [what, text, faults] of configurationFaults) {
    test(`in the configuration, ${what} is a fault named by its line`, () => {
      expect(configurationOf(text).faults).toEqual(faults);
    });
  }

  test("of a list with one faulty row the rows that are whole stand, and a list of spans stands only whole", () => {
    const { values, faults } = configurationOf("screen-commands: a b | public | Go?; c | loud | Go?;; d\nnotify-repeat: 30m 1h\n");
    expect(values["screen-commands"]).toEqual([{ command: "a b", class: "public", question: "Go?" }]);
    expect(faults).toEqual(["c", "d"].map((part) => ({ line: 1, how: "not-a-value", key: "screen-commands", part, words: "a b | public | Go?; c | loud | Go?;; d" })));
    expect(values["notify-repeat"]).toEqual([1800, 3600]);
    expect(configurationOf("screen-commands: a | public | | This | or that? |\n").values["screen-commands"]).toEqual([{ command: "a", class: "public", question: " This \t or that? " }]);
    expect(configurationOf("notify-repeat: 30m later\n").values["notify-repeat"]).toBeNull();
  });

  test("no file, an error of the system and bytes that are no text are three answers", () => {
    const error = { why: "no-permission" } as const;
    for (const [read, format] of [[readWrittenDocument, "document"], [readConfiguration, "configuration"]] as const) {
      expect(read(succeeded(null))).toEqual(succeeded({ found: false }));
      expect(read(failed(error))).toEqual(failed(error));
      expect(read(succeeded(Uint8Array.of(45, 255, 10)))).toEqual(failed({ why: "damaged", format, how: "not-text" }));
    }
  });
});

// A key is renamed only where the glossary replaces its word, and it replaces none of these. So the keys the release reads, found in its
// own source, are the keys declared.
describe("NAMES", () => {
  const shell = filesAt(FINAL_BUILD).filter((path) => /^(hooks|payload\/scripts)\/.*\.sh$/.test(path)).map((path) => fileAt(FINAL_BUILD, path)).join("\n");
  const found = (...patterns: readonly RegExp[]): readonly string[] => [...new Set(patterns.flatMap((pattern) => [...shell.matchAll(pattern)].map(([, key = ""]) => key)))].sort();
  /** Read by the release to say that they are no longer read. */
  const RETIRED = ["docs-root"];

  test("every key of a document's head the release reads is declared under its own name", () => {
    const read = found(
      /(?:plan_frontmatter_get|plan_read_header) "[^"]+" "?([a-z][a-z_-]+[a-z])\b(?![=-])/g, /\b(?:yaml_get|gs_has_key|frontmatter_get) ([a-z][a-z_-]+)/g, /REQUIRED_DISCRIMINATORS=\("([a-z_]+)/g,
    );
    expect(read.length).toBeGreaterThan(25);
    expect(read).toContain("working-branch");
    expect(read.filter((key) => !Object.hasOwn(headSettings, key))).toEqual([]);

    // The list its facts are printed from, less the settings it takes from elsewhere.
    const elsewhere = ["name", "whole-run", "project-regression", "marks", "merges", "project", "docs", "tmp", "permission-answers", "permission-screen", "screen-commands", "notify"];
    const list = /^_READER_CONFIG="([^"]+)"/m.exec(shell)?.[1]?.replace(/\$\{PLAN_BUDGETS[^}]*\}/, "code").replace("$_READER_BRANCHES", "working-branch base-sha integration-branch").split(/\s+/) ?? [];
    expect(list).toContain("overrun-code");
    expect(list.filter((word) => !word.endsWith(":") && !elsewhere.includes(word) && !Object.hasOwn(headSettings, word))).toEqual([]);
    for (const budget of /^PLAN_BUDGETS="([^"]+)"/m.exec(shell)?.[1]?.split(" ") ?? ["none"]) expect(headSettings).toHaveProperty(`overrun-${budget}`);
  });

  test("every key the release reads by the variable of a loop is declared too", () => {
    // Each loop goes over a list of keys: the allowances a person may raise, and where the documents of a run stand.
    const loops = [/\bfor n in ([a-z$][^;\n]*); do\n\s*if \[ \$# -eq 0 \]/, /\bfor k in ([a-z][a-z -]*); do\n\s*v="\$\(plan_frontmatter_get/].map((loop) => (loop.exec(shell)?.[1] ?? "").split(/\s+/).filter((key) => /^[a-z][a-z-]*[a-z]$/.test(key)));
    expect(loops).toEqual([["size-room", "passes", "live-spend"], ["requirements", "design", "adrs", "design-ledger"]]);
    expect(loops.flat().filter((key) => !Object.hasOwn(headSettings, key))).toEqual([]);
  });

  test("the settings of the configuration are the ones the release reads, each under its own name", () => {
    const read = found(
      /\bconfig_value "[^"]+" "?([a-z][a-z-]+[a-z])\b/g, /\bconfig_read ([a-z][a-z-]+) ["\/]/g, /\b(farm-out-[a-z-]+):\*\)/g,
      /\^\[\[:space:\]\]\*([a-z]+-interval)\[\[:space:\]\]/g, /index\(\$0, "(rigor-minimum):"\)/g,
    );
    expect(read.filter((key) => key !== "generated" && !RETIRED.includes(key))).toEqual(Object.keys(configurationSettings).sort());
    expect(read).toContain("generated");
  });
});
