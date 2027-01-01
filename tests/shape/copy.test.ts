// § COPY: the program is no copy of the shell.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./copy.ts";
import { FOLDERS } from "./imports.ts";
import { plant } from "./program.ts";

describe("COPY", () => {
  test("no module gives out a shell file's functions, and no file says which function became which place", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const MODULE = "payload/ts/domain/plan/plan-read.ts";
  const TREE = { "payload/ts/core/a.ts": "export const a = 1;\n" };
  const given = (...names: readonly string[]): string => names.map((name) => `export const ${name} = 1;\n`).join("");
  const COPIED = [`${MODULE}: gives out the functions of payload/scripts/lib/plan-read.sh`];
  test("more than half of a module's names are a copy, and half of them or one are none", async () => {
    expect(await faults(plant({ [MODULE]: given("planReadRow", "plan_read_rows", "more") }))).toEqual(COPIED);
    expect(await faults(plant({ [MODULE]: "const planReadRow = 1;\nexport function plan_read_rows(): number { return planReadRow; }\nexport { planReadRow };\n" }))).toEqual(COPIED);
    const FROM = { "payload/ts/domain/plan/more.ts": given("planReadRow", "planReadRows") };
    expect(await faults(plant({ ...FROM, [MODULE]: "export * from \"./more.ts\";\n" }))).toEqual([COPIED[0]?.replace("plan-read.ts", "more.ts") ?? "", ...COPIED]);
    for (const text of ["export const plan = { planReadRow: 1, planReadRows: 2 };\n", "export class Plan { planReadRow(): void {} planReadRows(): void {} }\n", "export class Plan { static planReadRow(): void {} static planReadRows(): void {} }\n",
      "export const plan = { table: { planReadRow: 1, planReadRows: 2 } };\n", "export const plan = (): unknown[] => [];\nexport const made = () => ({ planReadRow: 1, planReadRows: 2 });\n", "export const all = [{ planReadRow: 1, planReadRows: 2 }];\n", "export class Plan { get planReadRow(): number { return 1; } get planReadRows(): number { return 2; } }\n", "export const made = () => () => ({ planReadRow: 1, planReadRows: 2 });\n"]) {
      expect({ text, found: await faults(plant({ [MODULE]: text })) }).toEqual({ text, found: [...COPIED] });
    }
    expect(await faults(plant({ [MODULE]: "const [a, b] = [1, 2];\nexport { a as planReadRow, b as plan_read_rows };\n" }))).toEqual(COPIED);
    expect(await faults(plant({ [MODULE]: "export const { planReadRow, planReadRows } = { planReadRow: 1, planReadRows: 2 };\n" }))).toEqual(COPIED);
    expect(await faults(plant({ [MODULE]: given("planReadRow", "planReadRows", "more", "other") }))).toEqual([]);
    expect(await faults(plant({ [MODULE]: given("planReadRow") }))).toEqual([]);
  });

  test("a table of functions and places is found in any kind of file, and a sentence that names one is none", async () => {
    const lines = ["plan_read_row", "plan_read_rows", "plan_read_header"].map((name) => `| \`${name}\` | \`domain/plan/table.ts\` |\n`);
    for (const file of ["docs/map.md", "tools/map.json", "tests/map.ts"]) {
      expect(await faults(plant({ ...TREE, [file]: lines.join("") }))).toEqual([`${file}: says which shell function became which place of the program`]);
    }
    // A table may give each pair on two lines.
    const pairs = lines.join("").replaceAll(" | ", "\n").replaceAll("|", "");
    expect(await faults(plant({ ...TREE, "docs/map.txt": pairs }))).toEqual(["docs/map.txt: says which shell function became which place of the program"]);
    const kept = [".git/a.md", ".bionic/a.md", ".worktrees/a.md", "node_modules/a.md", "deep/node_modules/a.md", "tests/fixtures/a.md", "tests/shape/breach/a.md", "hooks/a.sh"];
    expect(await faults(plant({ ...TREE, ...Object.fromEntries(kept.map((path) => [path, lines.join("")])) }))).toEqual([]);
    const files = Object.keys(FOLDERS).map((folder) => [`docs/${folder}.md`, lines.join("").replaceAll("domain/plan/", `${folder}/`)] as const);
    expect(await faults(plant({ ...TREE, ...Object.fromEntries(files) }))).toHaveLength(files.length);
    expect(await faults(plant({ ...TREE, "docs/a.md": lines.slice(0, 2).join(""), "docs/places.md": lines.join("").replaceAll("domain/plan/table.ts", "hooks/stop.sh") }))).toEqual([]);
  });
});
