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

  test("a function from text to text that stands outside the folder is found, by whatever form it is given out in", async () => {
    for (const [text, first] of [
      ["const squeezed = (text: string): string => text.trim();\nexport { squeezed };", "squeezed = (text: string): string => text.trim()"],
      ["const squeezed = (text: string): string => text.trim();\nexport { squeezed as short };", "squeezed = (text: string): string => text.trim()"],
      ["const squeezed = (text: string): string => text.trim();\nexport default squeezed;", "squeezed = (text: string): string => text.trim()"],
      ["export default (text: string): string => text.trim();", "export default (text: string): string => text.trim();"],
      ["export default function (text: string): string { return text.trim(); }", "export default function (text: string): string { return text.trim(); }"],
      ["type Make = (text: string) => string;\nexport const squeezed: Make = (text) => text.trim();", "squeezed: Make = (text) => text.trim()"],
      ["export const { squeezed } = { squeezed: (text: string): string => text.trim() };", "squeezed"],
      ["export const words = { squeezed: (text: string): string => text.trim() };", "squeezed: (text: string): string => text.trim()"],
      ["export class Words { static squeezed(text: string): string { return text.trim(); } }", "static squeezed(text: string): string { return text.trim(); }"],
      ["export class Words { squeezed(text: string): string { return text.trim(); } }", "squeezed(text: string): string { return text.trim(); }"],
      ["export const by = (mark: number) => (text: string): string => text.slice(mark);", "by = (mark: number) => (text: string): string => text.slice(mark)"],
      ["export function cut(text: string, width: number): string;\nexport function cut(text: string, width?: number): string { return text.slice(0, width); }", "export function cut(text: string, width: number): string;"],
      ["export const parts = (text: string, mark: RegExp, whole = false): readonly string[] | null => (whole ? [text] : text.split(mark));", "parts = (text: string, mark: RegExp, whole = false): readonly string[] | null => (whole ? [text] : text.split(mark))"],
      ["export const joined = (...all: readonly string[]): string => all.join(\"\");", "joined = (...all: readonly string[]): string => all.join(\"\")"],
      ["export const late = async (text: string): Promise<string> => text.trim();", "late = async (text: string): Promise<string> => text.trim()"],
      ["export function* lines(text: string): Generator<string> { yield* text.split(\"\\n\"); }", "export function* lines(text: string): Generator<string> { yield* text.split(\"\\n\"); }"],
      ["export const words = (text: string): ReadonlySet<string> => new Set(text.split(\" \"));", "words = (text: string): ReadonlySet<string> => new Set(text.split(\" \"))"],
      ["export const same = <T extends string>(text: T): T => text;", "same = <T extends string>(text: T): T => text"],
      ['export const squeezed = (text: string): string => text.replace(/ +/g, " ");', 'squeezed = (text: string): string => text.replace(/ +/g, " ")'],
      ["export function fieldsOf(line: string, mark: string) { return line.split(mark); }", "export function fieldsOf(line: string, mark: string) { return line.split(mark); }"],
      ["export const joined = function (one: string): readonly string[] { return [one]; };", "joined = function (one: string): readonly string[] { return [one]; }"],
    ] as const) {
      const found = await held(LINES, { "payload/ts/domain/plan/a.ts": `${text}\n` });
      expect({ text, found: found.map((one) => one.replace(/:\d+: /, ": ")) }).toEqual({ text, found: [`payload/ts/domain/plan/a.ts: a helper for text that is not on the list: ${first}`] });
    }
  });

  test("a helper that another file passes on is found once, where it is declared", async () => {
    const one = "export const squeezed = (text: string): string => text.trim();\nexport default squeezed;\n";
    const passes = ["export { squeezed } from \"./a.ts\";", "export { squeezed as short } from \"./a.ts\";", "export * from \"./a.ts\";", "export * as words from \"./a.ts\";", "import { squeezed } from \"./a.ts\";\nexport { squeezed };"];
    for (const pass of passes) {
      const found = await held(LINES, { "payload/ts/domain/plan/a.ts": one.split("\n")[0] ?? "", "payload/ts/domain/plan/b.ts": `${pass}\n` });
      expect({ pass, found }).toEqual({ pass, found: ["payload/ts/domain/plan/a.ts:1: a helper for text that is not on the list: squeezed = (text: string): string => text.trim()"] });
    }
    // What the folder gives out stays the folder's, whoever passes it on.
    expect(await held(LINES, { "payload/ts/domain/plan/b.ts": "export { jsonLine as line } from \"../../core/text/json.ts\";\n" })).toEqual([]);
  });

  test("a helper of the folder is asked for its line in whatever form it is given out, and under the name it is given", async () => {
    for (const [text, name] of [
      ["const trimmed = (text: string): string => text.trim();\nexport { trimmed };", "trimmed"],
      ["const trimmed = (text: string): string => text.trim();\nexport { trimmed as short };", "short"],
      ["export default (text: string): string => text.trim();", "default"],
      ["export { jsonLine as line } from \"./json.ts\";", "line"],
    ] as const) expect(await held(LINES, { [`${FOLDER}/trim.ts`]: `${text}\n` })).toEqual([`${name} in ${FOLDER}/trim.ts: stands in the folder and not in the list`]);
  });

  test("what takes or gives something else than text is no helper for it", async () => {
    const text = `export type Id = string & { readonly id: true };
export type Way = "in" | "out";
export type Tree = readonly (string | Tree)[];
export const idOf = (text: string): Id | null => (isId(text) ? text : null);
const isId = (text: string): text is Id => text !== "";
export const wayOf = (text: string): Way => (text === "in" ? "in" : "out");
export const sizeOf = (text: string): number => text.length;
export const nameOf = (way: Way): string => way;
export const named = (task: { readonly name: string }, text: string): string => task.name + text;
export const treeOf = (text: string): Tree => [text];
export const MARK = "text";
`;
    expect(await held(LINES, { "payload/ts/domain/plan/a.ts": text })).toEqual([]);
  });
});
