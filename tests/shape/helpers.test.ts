// § HELPERS: every helper for text stands in one folder and on its list.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./helpers.ts";
import { plant } from "./program.ts";

describe("HELPERS", () => {
  test("each helper of the folder is in the list, with a need of bionic's, and none stands elsewhere", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const FOLDER = "payload/ts/core/text";
  const TREE = {
    [`${FOLDER}/order.ts`]: "export type Order = number;\nexport const byBytes = (a: string, b: string): Order => (a < b ? -1 : 1);\n",
    [`${FOLDER}/json.ts`]: "const written = (text: string): string => text;\nexport const jsonLine = (text: string): string => written(text);\nexport function jsonFile(text: string): string { return written(text); }\n",
    "payload/ts/system/bun.ts": "export const columnsOf = (text: string): number => text.length;\nexport const markOf = (path: string): string => `${path}.mark`;\n",
    "payload/ts/domain/plan/size.ts": 'export const isLong = (text: string): boolean => text.length > 80;\nexport interface Task { readonly name: string }\nexport const nameOf = (task: Task): string => task.name;\nconst trimmed = (text: string): string => text.trim();\nexport const size = trimmed("a ").length;\n',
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
    for (const tool of ["awk", "sed", "grep", "tr", "jq", "perl", "printf", "cut", "sort", "wc", "cksum", "shasum", "bash", "shell", "tool"]) {
      expect(await held(LINES.map((line) => line.replace(/[^\t]*$/, `what ${tool} does to a line`)))).toHaveLength(LINES.length);
    }
    await expect(held([...LINES, "trimmed\ttrim.ts\ta name\tmore"])).rejects.toThrow("a line of the list has not three columns");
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
      ["interface Maker { readonly squeezed: (text: string) => string }\nexport const maker: Maker = { squeezed: (text) => text.trim() };", "readonly squeezed: (text: string) => string"],
      ["export function cut(text: string, width: number): string;\nexport function cut(text: string, width?: number): string { return text.slice(0, width); }", "export function cut(text: string, width: number): string;"],
      ["export const parts = (text: string, mark: RegExp, whole = false): readonly string[] | null => (whole ? [text] : text.split(mark));", "parts = (text: string, mark: RegExp, whole = false): readonly string[] | null => (whole ? [text] : text.split(mark))"],
      ["export const joined = (...all: readonly string[]): string => all.join(\"\");", "joined = (...all: readonly string[]): string => all.join(\"\")"],
      ["export const late = async (text: string): Promise<string> => text.trim();", "late = async (text: string): Promise<string> => text.trim()"],
      ["export function* lines(text: string): Generator<string> { yield* text.split(\"\\n\"); }", "export function* lines(text: string): Generator<string> { yield* text.split(\"\\n\"); }"],
      ["export const words = (text: string): ReadonlySet<string> => new Set(text.split(\" \"));", "words = (text: string): ReadonlySet<string> => new Set(text.split(\" \"))"],
      ["export const made = (text: string) => ({ squeezed: (): string => text.trim() });", "squeezed: (): string => text.trim()"],
      ["export class Words { readonly #text: string; constructor(text: string) { this.#text = text; } squeezed(): string { return this.#text.trim(); } }", "squeezed(): string { return this.#text.trim(); }"],
      ["export class Words { readonly #text: string; constructor(text: string) { this.#text = text; } get squeezed(): string { return this.#text.trim(); } }", "get squeezed(): string { return this.#text.trim(); }"],
      ["export const cut = ({ text, width }: { readonly text: string; readonly width: number }): string => text.slice(0, width);", "cut = ({ text, width }: { readonly text: string; readonly width: number }): string => text.slice(0, width)"],
      ["export const cut = (text: string, how: { readonly width: number }): string => text.slice(0, how.width);", "cut = (text: string, how: { readonly width: number }): string => text.slice(0, how.width)"],
      ["export const halves = (text: string): { readonly first: string; readonly rest: string } => ({ first: text.slice(0, 1), rest: text.slice(1) });", "halves = (text: string): { readonly first: string; readonly rest: string } => ({ first: text.slice(0, 1), rest: text.slice(1) })"],
      ["export const each = (text: string, change: (word: string) => string): string => text.split(\" \").map(change).join(\" \");", "each = (text: string, change: (word: string) => string): string => text.split(\" \").map(change).join(\" \")"],
      ["export const put = (text: string, words: ReadonlyMap<string, string>): string => words.get(text) ?? text;", "put = (text: string, words: ReadonlyMap<string, string>): string => words.get(text) ?? text"],
      ["export const same = <T extends string>(text: T): T => text;", "same = <T extends string>(text: T): T => text"],
      ["export const all = (text: string): Iterable<string> => text.split(\" \");", "all = (text: string): Iterable<string> => text.split(\" \")"],
      ["export const all = (text: string): Iterator<string> => text.split(\" \").values();", "all = (text: string): Iterator<string> => text.split(\" \").values()"],
      ["export const late = (text: string): PromiseLike<string> => Promise.resolve(text);", "late = (text: string): PromiseLike<string> => Promise.resolve(text)"],
      ["export interface Words { readonly rest: Words; squeezed(text: string): string }\nexport const words: Words = { get rest() { return words; }, squeezed: (text) => text.trim() };", "squeezed(text: string): string"],
      ['export const squeezed = (text: string): string => text.replace(/ +/g, " ");', 'squeezed = (text: string): string => text.replace(/ +/g, " ")'],
      ["export function fieldsOf(line: string, mark: string) { return line.split(mark); }", "export function fieldsOf(line: string, mark: string) { return line.split(mark); }"],
      ["export const joined = function (one: string): readonly string[] { return [one]; };", "joined = function (one: string): readonly string[] { return [one]; }"],
    ] as const) {
      const found = await held(LINES, { "payload/ts/domain/plan/a.ts": `${text}\n` });
      expect({ text, found: found.map((one) => one.replace(/:\d+: /, ": ")) }).toEqual({ text, found: [`payload/ts/domain/plan/a.ts: a helper for text that is not on the list: ${first}`] });
    }
  });

  test("what the messages make of an object of facts is their words, and what they make of a text is a helper", async () => {
    const facts = "export const late = (facts: { readonly task: string }): string => `${facts.task} is late`;\n";
    expect(await held(LINES, { "payload/ts/messages/a.ts": facts })).toEqual([]);
    expect(await held(LINES, { "payload/ts/messages/a.ts": "export const squeezed = (text: string): string => text.trim();\n" })).toEqual(["payload/ts/messages/a.ts:1: a helper for text that is not on the list: squeezed = (text: string): string => text.trim()"]);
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

  test("what a rule decides is no helper, and a function beside the form of a rule is one", async () => {
    const form = "export interface Rule<Input, Facts> { readonly decide: (input: Input) => Facts | null }\n";
    const rule = "import type { Rule } from \"../../core/rule.ts\";\nexport const a: Rule<string, { readonly name: string }> = { decide: (name) => ({ name }) };\n";
    expect(await held(LINES, { "payload/ts/core/rule.ts": form, "payload/ts/domain/plan/a.ts": rule })).toEqual([]);
    expect(await held(LINES, { "payload/ts/core/rule.ts": `${form}export const squeezed = (text: string): string => text.trim();\n` })).toEqual(["payload/ts/core/rule.ts:2: a helper for text that is not on the list: squeezed = (text: string): string => text.trim()"]);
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
export interface Task { readonly name: string }
export const named = (task: Task, text: string): string => task.name + text;
export const treeOf = (text: string): Tree => [text];
export const MARK = "text";
type Named = { readonly name: string };
export const nameIn = (one: Named): string => one.name;
export const none = (text: string): readonly [] => (text === "" ? [] : []);
export const nothing = (text: string): null => (text === "" ? null : null);
export const sized = <T extends object>(one: T, text: string): string => text + String(Object.keys(one).length);
export const sizes = (text: string): ReadonlySet<number> => new Set([text.length]);
export const counts = (text: string): ReadonlyMap<string, number> => new Map([[text, text.length]]);
export const both = (text: string, task: Task): { readonly text: string; readonly task: Task } => ({ text, task });
export const taskOf = (text: string): { readonly text: string; readonly task: Task } => ({ text, task: { name: text } });
export const firstOf = (all: readonly { readonly file: string; readonly title: string }[]): readonly { readonly file: string; readonly title: string }[] => all.slice(1);
export const linesOf = (text: string): readonly { readonly name: string; readonly says: string }[] => [{ name: text, says: text }];
export const told = (text: string, of: (task: Task) => string): string => text + of({ name: text });
`;
    expect(await held(LINES, { "payload/ts/domain/plan/a.ts": text })).toEqual([]);
  });
});
