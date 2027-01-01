// § HELPERS: every helper for text stands in one folder and on its list.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./helpers.ts";
import { plant } from "./program.ts";

describe("HELPERS", () => {
  test("each helper of the folder is in the list, with a need of bionic's, and none stands elsewhere", async () => {
    expect(await faults(ROOT)).toEqual([]);
  });

  const FOLDER = "payload/ts/core/text";
  const TREE = {
    [`${FOLDER}/order.ts`]: "export type Order = number;\nexport const byBytes = (a: string, b: string): Order => (a < b ? -1 : 1);\n",
    [`${FOLDER}/json.ts`]: "const written = (text: string): string => text;\nexport const jsonLine = (text: string): string => written(text);\nexport function jsonFile(text: string): string { return written(text); }\n",
    "payload/ts/system/bun.ts": "export const columnsOf = (text: string): number => text.length;\nexport const markOf = (path: string): string => `${path}.mark`;\n",
    "payload/ts/domain/plan/size.ts": 'export const isLong = (text: string): boolean => text.length > 80;\nexport const nameOf = (task: { readonly name: string }): string => task.name;\nconst trimmed = (text: string): string => text.trim();\nexport const size = trimmed("a ").length;\n',
  };
  const LINES = ["byBytes\torder.ts\tA list is in the same order on every machine.", "jsonLine\tjson.ts\tAn entry is one line.", "jsonFile\tjson.ts\tA person can read a kept file.", "columnsOf\t../../system/bun.ts\tTables line up."];
  const held = (lines: readonly string[], more: Readonly<Record<string, string>> = {}): Promise<readonly string[]> => faults(plant({ ...TREE, ...more, [`${FOLDER}/LIST.tsv`]: `# words\n${lines.join("\n")}\n` }));

  test("a helper that is not in the list is found, and so is a line with no helper, a line twice and a tool for a need", async () => {
    expect(await held(LINES)).toEqual([]);
    expect(await held(LINES, { [`${FOLDER}/trim.ts`]: "export const trimmed = (text: string): string => text.trim();\n" })).toEqual([`trimmed in ${FOLDER}/trim.ts: stands in the folder and not in the list`]);
    expect(await held(LINES.slice(1))).toEqual([`byBytes in ${FOLDER}/order.ts: stands in the folder and not in the list`]);
    expect(await held([...LINES, "trimmed\ttrim.ts\ta name a person typed"])).toEqual([`trimmed in ${FOLDER}/trim.ts: stands in the list and not in the program`]);
    expect(await held([...LINES, "widthOf\t../../system/bun.ts\tTables line up."])).toEqual(["widthOf in payload/ts/system/bun.ts: stands in the list and not in the program"]);
    expect(await held([...LINES, ...LINES.slice(0, 1)])).toEqual([`byBytes in ${FOLDER}/order.ts: stands in the list twice`]);
    expect(await held(LINES.map((line) => line.replace(/[^\t]*$/, "what sed does to a line")))).toHaveLength(LINES.length);
    await expect(held([...LINES, "trimmed\ttrim.ts"])).rejects.toThrow("a line of the list has not three columns: trimmed\ttrim.ts");
  });

  test("a function from text to text that stands outside the folder is found, by whatever form it is written in", async () => {
    for (const [text, first] of [
      ['export const squeezed = (text: string): string => text.replace(/ +/g, " ");', 'squeezed = (text: string): string => text.replace(/ +/g, " ")'],
      ["export function fieldsOf(line: string, mark: string) { return line.split(mark); }", "export function fieldsOf(line: string, mark: string) { return line.split(mark); }"],
      ["export const joined = function (one: string): readonly string[] { return [one]; };", "joined = function (one: string): readonly string[] { return [one]; }"],
    ] as const) expect(await held(LINES, { "payload/ts/domain/plan/a.ts": `${text}\n` })).toEqual([`payload/ts/domain/plan/a.ts:1: a helper for text that is not on the list: ${first}`]);
  });
});
