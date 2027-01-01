// The sections of the tests: each stands where tests/sections.tsv says, each section file is run by the test file beside its folder,
// and what is still to be built is printed by name.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join, relative } from "node:path";
import { ROOT } from "../tools/ts/sandbox.ts";
import { sectionFiles, sectionFolder } from "./load-sections.ts";

const TABLE = "tests/sections.tsv";
const LOADER = join(ROOT, "tests/load-sections.ts");

interface Section {
  readonly file: string;
  readonly name: string;
  readonly criteria: readonly string[];
  /** The release leaves it out, so nobody waits for it. */
  readonly deferred: boolean;
}
/** The sections of the table. A line of another form ends the reading, for a section it hides would be missed by nobody. */
function readTable(text: string): readonly Section[] {
  const sections = text.split("\n").filter((line) => line !== "" && !line.startsWith("#")).map((line): Section => {
    const [, file, name, criteria, deferred] = /^(tests\/[\w/-]+\.test\.ts)\t([A-Z][A-Z0-9-]*)\t(AC-\d+\.\d+(?:,AC-\d+\.\d+)*)(\tdeferred)?$/.exec(line) ?? [];
    if (file === undefined || name === undefined || criteria === undefined) throw new Error(`no line of the table of sections: ${line}`);
    return { file, name, criteria: criteria.split(","), deferred: deferred !== undefined };
  });
  const names = sections.map(shown);
  const twice = names.find((one, i) => names.indexOf(one) !== i);
  if (twice !== undefined) throw new Error(`the table of sections names twice: ${twice}`);
  return sections;
}
const shown = ({ file, name }: Pick<Section, "file" | "name">): string => `${file} § ${name}`;

const read = (path: string): string => (existsSync(path) ? readFileSync(path, "utf8") : "");
const holds = (text: string, name: string): boolean => text.includes(`\ndescribe("${name}", `);
const loads = (testFile: string): boolean => read(testFile).includes("\nawait loadSections(import.meta.path);\n");

/** What is wrong with the sections of a tree that stand. */
function faults(root: string, table: readonly Section[]): readonly string[] {
  const found: string[] = [];
  const named = new Set(table.map(shown));
  for (const name of readdirSync(join(root, "tests"), { recursive: true, encoding: "utf8" }).filter((one) => one.endsWith(".test.ts")).sort()) {
    const testFile = join(root, "tests", name);
    for (const path of sectionFiles(testFile)) {
      const section = basename(path, ".ts").toUpperCase();
      const say = (why: string): void => { found.push(`${relative(root, path)}: ${why}`); };
      if (!loads(testFile)) say(`nothing runs it, for tests/${name} does not load its sections`);
      if (!holds(readFileSync(path, "utf8"), section)) say(`holds no section ${section}`);
      if (!named.has(shown({ file: `tests/${name}`, name: section }))) say(`${TABLE} names no § ${section} of tests/${name}. Ask the lead for the line: only the tasks that own the table write it`);
    }
  }
  return found;
}

/** The sections of the table that do not stand in a tree and are not left for a later release. */
function unbuilt(root: string, table: readonly Section[]): readonly Section[] {
  return table.filter(({ file, name, deferred }) => {
    const testFile = join(root, file);
    return !deferred && !holds(read(loads(testFile) ? join(sectionFolder(testFile), `${name.toLowerCase()}.ts`) : testFile), name);
  });
}

/** A tree with the files given. */
function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "sections-")));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}
const LOADS = `import { loadSections } from ${JSON.stringify(LOADER)};\n\nawait loadSections(import.meta.path);\n`;
const section = (name: string, body = "expect(1).toBe(1);"): string => `import { describe, expect, test } from "bun:test";\n\ndescribe("${name}", () => {\n  test("a case of ${name}", () => { ${body} });\n});\n`;
const HELPER = 'import { afterAll, expect } from "bun:test";\n\nafterAll(() => {});\nexport const one = (): void => { expect(1).toBe(1); };\n';

describe("TABLE", () => {
  test("every section that stands is named by the table and run, and the ones still to be built are printed", () => {
    const table = readTable(readFileSync(join(ROOT, TABLE), "utf8"));
    expect(faults(ROOT, table)).toEqual([]);

    const owed = unbuilt(ROOT, table);
    // One section of each kind that stands: a file beside a loader, and a part of a test file.
    const standing = table.filter((one) => !one.deferred && !owed.includes(one)).map(shown);
    expect(standing).toContain("tests/shape.test.ts § REMOVAL");
    expect(standing).toContain("tests/sandbox.test.ts § REFUSED");

    const byFile = Map.groupBy(owed, ({ file }) => file);
    console.log([`sections not yet built: ${owed.length} of ${table.length}`, ...[...byFile].map(([file, all]) => `  ${file}: ${all.map(({ name }) => name).join(", ")}`)].join("\n"));
  });

  test("a line of another form and a section named twice end the reading", () => {
    const line = "tests/a.test.ts\tONE\tAC-1.1";
    expect(readTable(`# words\n${line},AC-2.10\n${line.replace("ONE", "TWO")}\tdeferred\n`)).toEqual([
      { file: "tests/a.test.ts", name: "ONE", criteria: ["AC-1.1", "AC-2.10"], deferred: false },
      { file: "tests/a.test.ts", name: "TWO", criteria: ["AC-1.1"], deferred: true },
    ]);
    for (const wrong of [line.replace("\tAC-1.1", ""), line.replace("ONE", "one"), line.replace(".test", ""), `${line}\tlater`]) {
      expect(() => readTable(`${wrong}\n`)).toThrow(`no line of the table of sections: ${wrong}`);
    }
    expect(() => readTable(`${line}\n${line}\n`)).toThrow("names twice: tests/a.test.ts § ONE");
  });
});

describe("TREE", () => {
  const table = readTable(["a\tONE", "a\tTWO", "a\tLATER", "b\tWITHIN", "b\tABSENT", "none\tGONE"].map((one) => `tests/${one.replace("\t", ".test.ts\t")}\tAC-1.1${one.endsWith("LATER") ? "\tdeferred" : ""}\n`).join(""));
  const sound = { "tests/a.test.ts": LOADS, "tests/a/one.ts": section("ONE"), "tests/a/helper.ts": HELPER, "tests/a/other.test.ts": section("OTHER"), "tests/b.test.ts": section("WITHIN") };

  test("a section not built is listed by its name, whether its file, its place or its test file is missing, and one left for later is not", () => {
    const root = plant(sound);
    expect(faults(root, table)).toEqual([]);
    expect(unbuilt(root, table).map(shown)).toEqual(["tests/a.test.ts § TWO", "tests/b.test.ts § ABSENT", "tests/none.test.ts § GONE"]);
    expect(unbuilt(plant({ ...sound, "tests/a/two.ts": section("TWO") }), table).map(shown)).toEqual(["tests/b.test.ts § ABSENT", "tests/none.test.ts § GONE"]);
  });

  const ASK = (name: string): string => `tests/sections.tsv names no § ${name} of tests/a.test.ts. Ask the lead for the line: only the tasks that own the table write it`;
  const planted: readonly (readonly [string, Readonly<Record<string, string>>, readonly string[]])[] = [
    ["a section file the table does not name", { "tests/a/extra.ts": section("EXTRA") }, [`tests/a/extra.ts: ${ASK("EXTRA")}`]],
    ["a file that reaches the test runner in a way this test cannot read", { "tests/a/extra.ts": 'import * as runner from "bun:test";\n\nrunner.test("a", () => {});\n' }, ["tests/a/extra.ts: holds no section EXTRA", `tests/a/extra.ts: ${ASK("EXTRA")}`]],
    ["a section under another name than its file's", { "tests/a/two.ts": section("TOO") }, ["tests/a/two.ts: holds no section TWO"]],
    ["a section that is skipped", { "tests/a/two.ts": section("TWO").replace("describe(\"", "describe.skip(\"") }, ["tests/a/two.ts: holds no section TWO"]],
    ["a section beside a test file that loads none", { "tests/a.test.ts": section("ONE") }, ["tests/a/one.ts: nothing runs it, for tests/a.test.ts does not load its sections"]],
  ];
  for (const [name, files, why] of planted) {
    test(`it finds ${name}`, () => {
      expect(faults(plant({ ...sound, ...files }), table)).toEqual(why);
    });
  }
});

describe("LOADER", () => {
  const ran = (root: string, file: string): { readonly rc: number | null; readonly said: string } => {
    const heard = spawnSync(process.execPath, ["test", `./${file}`], { cwd: root, encoding: "utf8" });
    return { rc: heard.status, said: heard.stderr };
  };

  test("a test file runs every section file of its folder, and fails when one of them does", () => {
    const files = { "tests/a.test.ts": LOADS, "tests/a/one.ts": section("ONE"), "tests/a/two.ts": section("TWO"), "tests/a/helper.ts": HELPER };
    const good = ran(plant(files), "tests/a.test.ts");
    expect(good.said).toMatch(/^ 2 pass\n 0 fail$/m);
    expect(good.rc).toBe(0);
    const bad = ran(plant({ ...files, "tests/a/two.ts": section("TWO", "expect(1).toBe(2);") }), "tests/a.test.ts");
    expect(bad.said).toMatch(/^\(fail\) TWO > a case of TWO/m);
    expect(bad.said).toMatch(/^ 1 pass\n 1 fail$/m);
    expect(bad.rc).toBe(1);
    expect(ran(plant({ ...files, "tests/a/two.ts": "throw new Error(\"broken\");\nimport \"bun:test\";\n" }), "tests/a.test.ts").rc).toBe(1);
  });

  test("a test file with no section file yet runs nothing and passes", () => {
    const heard = ran(plant({ "tests/a.test.ts": LOADS }), "tests/a.test.ts");
    expect(heard.said).toMatch(/^Ran 0 tests across 1 file\./m);
    expect(heard.rc).toBe(0);
  });
});
