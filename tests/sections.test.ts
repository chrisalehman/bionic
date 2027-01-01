// The sections of the tests: each test file in a folder of sections is named by tests/sections.tsv and holds its section, and what is
// still to be built is printed by name.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { ROOT } from "../tools/ts/sandbox.ts";

const TABLE = "tests/sections.tsv";

interface Section {
  /** The test file the design gives the section. */
  readonly design: string;
  readonly name: string;
  readonly criteria: readonly string[];
  /** The file that holds it: one of its own, or the design's. */
  readonly file: string;
  /** The release leaves it out, so nobody waits for it. */
  readonly deferred: boolean;
}
const ownFile = (design: string, name: string): string => `${design.replace(/\.test\.ts$/, "")}/${name.toLowerCase()}.test.ts`;
const shown = ({ design, name }: Section): string => `${design} § ${name}`;

/** The sections of the table. A line of another form ends the reading, for a section it hides would be missed by nobody. */
function readTable(text: string): readonly Section[] {
  const sections = text.split("\n").filter((line) => line !== "" && !line.startsWith("#")).map((line): Section => {
    const [, design, name, criteria, file, deferred] = /^(tests\/[\w/-]+\.test\.ts)\t([A-Z][A-Z0-9-]*)\t(AC-\d+\.\d+(?:,AC-\d+\.\d+)*)\t([^\t]+)(\tdeferred)?$/.exec(line) ?? [];
    if (design === undefined || name === undefined || criteria === undefined || file === undefined) throw new Error(`no line of the table of sections: ${line}`);
    if (file !== design && file !== ownFile(design, name)) throw new Error(`the table of sections gives ${design} § ${name} the file ${file}, and not ${ownFile(design, name)}`);
    return { design, name, criteria: criteria.split(","), file, deferred: deferred !== undefined };
  });
  const names = sections.map(shown);
  const twice = names.find((one, i) => names.indexOf(one) !== i);
  if (twice !== undefined) throw new Error(`the table of sections names twice: ${twice}`);
  return sections;
}

function holds(root: string, { file, name }: Section): boolean {
  const path = join(root, file);
  return existsSync(path) && readFileSync(path, "utf8").includes(`\ndescribe("${name}", `);
}

/** What is wrong with the sections of a tree that stand in files of their own. */
function faults(root: string, table: readonly Section[]): readonly string[] {
  const own = table.filter(({ design, file }) => file !== design);
  const found: string[] = [];
  for (const folder of new Set(own.map(({ file }) => dirname(file)))) {
    if (!existsSync(join(root, folder))) continue;
    for (const name of readdirSync(join(root, folder)).filter((one) => one.endsWith(".test.ts")).sort()) {
      const file = `${folder}/${name}`;
      if (!own.some((one) => one.file === file)) found.push(`${file}: ${TABLE} does not name it. Ask the lead for the line: only the tasks that own the table write it`);
    }
  }
  for (const one of own) {
    const unfound = one.file.replace(/\.test\.ts$/, ".ts");
    if (existsSync(join(root, one.file))) {
      if (!holds(root, one)) found.push(`${one.file}: holds no section ${one.name}`);
    } else if (existsSync(join(root, unfound))) found.push(`${unfound}: Bun finds no test in a file of this name; the section's file is ${one.file}`);
  }
  return found;
}

/** The sections of the table that do not stand in a tree and are not left for a later release. */
const unbuilt = (root: string, table: readonly Section[]): readonly Section[] => table.filter((one) => !one.deferred && !holds(root, one));

/** A tree with the files given. */
function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "sections-")));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
}
const section = (name: string): string => `import { describe, expect, test } from "bun:test";\n\ndescribe("${name}", () => {\n  test("a case", () => { expect(1).toBe(1); });\n});\n`;

describe("TABLE", () => {
  test("every test file in a folder of sections is named by the table, and the sections still to be built are printed", () => {
    const table = readTable(readFileSync(join(ROOT, TABLE), "utf8"));
    expect(faults(ROOT, table)).toEqual([]);

    const owed = unbuilt(ROOT, table);
    // One section of each kind that stands: in a file of its own, and in the design's test file.
    const standing = table.filter((one) => !one.deferred && !owed.includes(one)).map(shown);
    expect(standing).toContain("tests/shape.test.ts § REMOVAL");
    expect(standing).toContain("tests/sandbox.test.ts § REFUSED");

    console.log([`sections not yet built: ${owed.length} of ${table.length}`, ...[...Map.groupBy(owed, ({ design }) => design)].map(([design, all]) => `  ${design}: ${all.map(({ name }) => name).join(", ")}`)].join("\n"));
  });

  test("a line of another form, a file of another name and a section named twice end the reading", () => {
    const line = "tests/a.test.ts\tONE\tAC-1.1\ttests/a/one.test.ts";
    const whole = "tests/b.test.ts\tTWO\tAC-1.1,AC-2.10\ttests/b.test.ts\tdeferred";
    expect(readTable(`# words\n${line}\n${whole}\n`)).toEqual([
      { design: "tests/a.test.ts", name: "ONE", criteria: ["AC-1.1"], file: "tests/a/one.test.ts", deferred: false },
      { design: "tests/b.test.ts", name: "TWO", criteria: ["AC-1.1", "AC-2.10"], file: "tests/b.test.ts", deferred: true },
    ]);
    for (const wrong of [line.replace("\tAC-1.1", ""), line.replace("ONE", "one"), line.replace(".test", ""), `${line}\tlater`]) {
      expect(() => readTable(`${wrong}\n`)).toThrow(`no line of the table of sections: ${wrong}`);
    }
    expect(() => readTable(`${line.replace("one.test.ts", "one.ts")}\n`)).toThrow("the file tests/a/one.ts, and not tests/a/one.test.ts");
    expect(() => readTable(`${line}\n${line}\n`)).toThrow("names twice: tests/a.test.ts § ONE");
  });
});

describe("TREE", () => {
  const line = (design: string, name: string, file = ownFile(design, name), more = ""): string => `${design}\t${name}\tAC-1.1\t${file}${more}\n`;
  const [A, B] = ["tests/a.test.ts", "tests/b.test.ts"] as const;
  const table = readTable([line(A, "ONE"), line(A, "TWO"), line(A, "LATER", undefined, "\tdeferred"), line(B, "WITHIN", B), line(B, "ABSENT", B), line("tests/none.test.ts", "GONE")].join(""));
  const sound = { "tests/a/one.test.ts": section("ONE"), "tests/a/helper.ts": "export const one = 1;\n", "tests/a/deep/more.test.ts": section("MORE"), "tests/other/free.test.ts": section("FREE"), [B]: section("WITHIN") };

  test("a section not built is listed by its name, whether its file, its place or its folder is missing, and one left for later is not", () => {
    const root = plant(sound);
    expect(faults(root, table)).toEqual([]);
    expect(unbuilt(root, table).map(shown)).toEqual(["tests/a.test.ts § TWO", "tests/b.test.ts § ABSENT", "tests/none.test.ts § GONE"]);
    expect(unbuilt(plant({ ...sound, "tests/a/two.test.ts": section("TWO") }), table).map(shown)).toEqual(["tests/b.test.ts § ABSENT", "tests/none.test.ts § GONE"]);
  });

  const planted: readonly (readonly [string, string, string, string])[] = [
    ["a test file the table does not name", "tests/a/extra.test.ts", section("EXTRA"), "tests/a/extra.test.ts: tests/sections.tsv does not name it. Ask the lead for the line: only the tasks that own the table write it"],
    ["a section under another name than its file's", "tests/a/two.test.ts", section("TOO"), "tests/a/two.test.ts: holds no section TWO"],
    ["a section that is skipped", "tests/a/two.test.ts", section("TWO").replace("describe(\"", "describe.skip(\""), "tests/a/two.test.ts: holds no section TWO"],
    ["a section in a file Bun does not find", "tests/a/two.ts", section("TWO"), "tests/a/two.ts: Bun finds no test in a file of this name; the section's file is tests/a/two.test.ts"],
  ];
  for (const [name, path, text, why] of planted) {
    test(`it finds ${name}`, () => {
      expect(faults(plant({ ...sound, [path]: text }), table)).toEqual([why]);
    });
  }
});
