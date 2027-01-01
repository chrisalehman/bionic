// § FORMATS: one place reads and writes each kind of kept file.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./formats.ts";
import { plant } from "./program.ts";

describe("FORMATS", () => {
  test("each format's name stands in its module, and nothing else reads or writes what is kept", async () => {
    expect(await faults(ROOT)).toEqual([]);
  });

  const TREE = {
    "payload/ts/formats/run-record.ts": 'export const runRecord = { form: "record", name: "run-record", version: 1 } as const;\n',
    "payload/ts/formats/tool-call.ts": 'export const toolCall = { form: "one-use-file", name: "tool-call", version: 1 } as const;\n',
    "payload/ts/formats/format.ts": "export const read = (text: string): unknown => JSON.parse(text) as unknown;\n",
    "payload/ts/formats/lines.ts": 'export { jsonLine as line } from "../core/text/json.ts";\n',
    "payload/ts/domain/run/kept.json": "{}\n",
    "payload/ts/core/text/json.ts": "export const jsonLine = (value: string): string => `${JSON.stringify(value)}\\n`;\n",
    "payload/ts/core/ids.ts": "export const parseId = (kind: string, text: string): string => kind + text;\nexport type Id<Kind extends string> = Kind;\n",
    "payload/ts/claude-code/protocol.ts": 'import { type Id, parseId } from "../core/ids.ts";\nimport { jsonLine } from "../core/text/json.ts";\nexport const read = (text: string): unknown => JSON.parse(text) as unknown;\nexport const say = (text: string): string => jsonLine(text);\nexport const id: Id<"tool-call"> | string = parseId("tool-call", "a");\n',
    "payload/ts/messages/a.ts": "export const quoted = (name: string): string => `${JSON.stringify(name)} is no name`;\n",
  };
  const READ = "text is read as JSON outside the formats";
  const WRITTEN = "a value is written as JSON outside the formats";
  const refused: readonly (readonly [name: string, path: string, text: string, why: string])[] = [
    ["a line read by a module", "domain/run/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["a line read by an operation", "operations/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["a line read in the adapter beside its one reader", "claude-code/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["the reader under another name", "domain/run/a.ts", "const { parse } = JSON;\nexport const a = (line: string): unknown => parse(line) as unknown;", READ],
    ["a file the runtime reads", "system/a.ts", "export const a = (file: { readonly json: () => Promise<unknown> }): Promise<unknown> => file.json();", READ],
    ["a line written by a module", "domain/run/a.ts", "export const a = (step: number): string => JSON.stringify({ step });", WRITTEN],
    ["an answer for a program, written by a tool itself", "tool-calls/a.ts", "export const a = (step: number): string => JSON.stringify({ step });", WRITTEN],
    ["a line written by the formats' own writer", "operations/a.ts", 'import { jsonLine } from "../core/text/json.ts";\nexport const a = (): string => jsonLine("a");', WRITTEN],
    ["a format's name", "domain/run/a.ts", 'export const a = (name: string): boolean => name === "run-record";', "a format's name outside its module"],
    ["a format's name between marks of another kind", "domain/run/a.ts", "export const a = (name: string): boolean => name === `run-record`;", "a format's name outside its module"],
    ["a format's name handed to a maker of ids that is the module's own", "domain/run/a.ts", 'const parseId = (kind: string): string => kind;\nexport const a = parseId("run-record");', "a format's name outside its module"],
    ["the reader in brackets", "domain/run/a.ts", 'export const a = (line: string): unknown => JSON["parse"](line) as unknown;', READ],
    ["the reader and the writer handed on", "domain/run/a.ts", "export const a = (): unknown => ({ JSON });", READ],
    ["the reader by way of all there is", "domain/run/a.ts", "export const a = (line: string): unknown => globalThis.JSON.parse(line) as unknown;", READ],
    ["a file the runtime reads, by a name in brackets", "system/a.ts", 'export const a = (file: { readonly json: () => Promise<unknown> }): Promise<unknown> => file["json"]();', READ],
    ["a file the runtime reads, by a function taken out of it", "system/a.ts", "export const a = ({ json }: { readonly json: () => Promise<unknown> }): Promise<unknown> => json();", READ],
    ["a file of data that is imported", "domain/run/a.ts", 'import kept from "./kept.json";\nexport const a: unknown = kept;', READ],
    ["the formats' own writer, by a file that passes it on", "operations/a.ts", 'import { line } from "../formats/lines.ts";\nexport const a = (): string => line("a");', WRITTEN],
    ["the formats' own writer, in a whole module", "operations/a.ts", 'import * as json from "../core/text/json.ts";\nexport const a = (): string => json.jsonLine("a");', WRITTEN],
    ["the formats' own writer, passed on", "operations/a.ts", 'export { jsonLine as line } from "../core/text/json.ts";', WRITTEN],
    ["a format whose name is a constant", "formats/second.ts", 'const NAME = "more";\nexport const a = { form: "record", name: NAME, version: 2 } as const;', "a format whose name is not written with it"],
    ["a format whose name has the constant's name", "formats/second.ts", 'const name = "more";\nexport const a = { form: "record", name, version: 2 } as const;', "a format whose name is not written with it"],
    ["a format made from another", "formats/second.ts", 'import { runRecord } from "./run-record.ts";\nexport const a = { ...runRecord, version: 2 } as const;', "a format whose name is not written with it"],
    ["a second module of a name in brackets", "formats/second.ts", 'export const a = { "form": "record", "name": "run-record", version: 2 } as const;', "a second module of a format's name"],
    ["a second module of a name", "formats/second.ts", 'export const a = { form: "record", name: "run-record", version: 2 } as const;', "a second module of a format's name"],
  ];
  for (const [name, path, text, why] of refused) {
    test(`it finds ${name}`, async () => {
      const found = await faults(plant({ ...TREE, [`payload/ts/${path}`]: `${text}\n` }));
      expect(found.map((one) => one.replace(/^(.*?):\d+: (.*?): .*$/, "$1: $2"))).toEqual([`payload/ts/${path}: ${why}`]);
    });
  }
  test("it lets pass the one reader and the one writer of each text, and a format's name that is another thing's too", async () => {
    expect(await faults(plant(TREE))).toEqual([]);
  });
});
