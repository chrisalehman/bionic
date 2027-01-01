// § FORMATS: one place reads and writes each kind of kept file.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./formats.ts";
import { plant } from "./program.ts";

describe("FORMATS", () => {
  test("each format's name stands in its module, and nothing else reads or writes what is kept", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const TREE = {
    "payload/ts/formats/run-record.ts": 'export const runRecord = { form: "record", name: "run-record", version: 1 } as const;\n',
    "payload/ts/formats/tool-call.ts": 'export const toolCall = { form: "one-use-file", name: "tool-call", version: 1 } as const;\n',
    "payload/ts/formats/format.ts": "export const read = (text: string): unknown => JSON.parse(text) as unknown;\n",
    "payload/ts/formats/lines.ts": 'export { jsonLine as line } from "../core/text/json.ts";\n',
    "payload/ts/domain/run/kept.json": "{}\n",
    "payload/ts/core/text/json.ts": "export const jsonLine = (value: string): string => `${JSON.stringify(value)}\\n`;\n",
    "payload/ts/core/ids.ts": "declare const idOf: unique symbol;\nexport type Id<Kind extends string> = string & { readonly [idOf]: Kind };\nexport declare function parseId<Kind extends string>(kind: Kind, text: string): Id<Kind>;\nexport const shout = (text: string): string => text;\n",
    "payload/ts/claude-code/protocol.ts": 'import { type Id, parseId } from "../core/ids.ts";\nimport { jsonLine } from "../core/text/json.ts";\nexport const read = (text: string): unknown => JSON.parse(text) as unknown;\nexport const say = (text: string): string => jsonLine(text);\nexport const id: Id<"tool-call"> = parseId("tool-call", "a");\n',
    "payload/ts/operations/ids.ts": 'import type { Id } from "../core/ids.ts";\ntype IdsOf<Kind extends string> = { readonly [One in Kind]: Id<One> };\ntype CallId = Id<"tool-call">;\nexport const ids = (id: CallId): { readonly "tool-call": CallId } => ({ "tool-call": id });\nexport const given = (take: (ids: IdsOf<"tool-call" | "run-record">) => void, id: CallId, run: Id<"run-record">): void => { take({ "tool-call": id, ["run-record"]: run }); };\nexport const taken = (all: IdsOf<"tool-call">): CallId => all["tool-call"];\nexport const parted = ({ "tool-call": id }: IdsOf<"tool-call">): CallId => id;\n',
    "payload/ts/operations/rest.ts": "export const rest = (one: { readonly json: string; readonly at: number }, all: readonly string[]): unknown => { const { at, ...json } = one; const [text] = all; return [json, text, at]; };\nexport const put = (): unknown => { let kept: unknown = null; const own: { one: unknown } = { one: null }; own.one = kept = { json: kept }; return own; };\n",
    "payload/ts/operations/events/before-task-stop.ts": 'export const tells = (conversation: string, id: string): boolean => conversation.includes(`"taskId":${JSON.stringify(id)}`);\n',
    "payload/ts/messages/a.ts": "export const quoted = (name: string): string => `${JSON.stringify(name)} is no name`;\n",
  };
  const READ = "text is read as JSON outside the formats";
  const WRITTEN = "a value is written as JSON outside the formats";
  const NAMED = "a format's name outside its module";
  const refused: readonly (readonly [name: string, path: string, text: string, why: string])[] = [
    ["a line read by a module", "domain/run/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["a line read by an operation", "operations/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["a line read in the adapter beside its one reader", "claude-code/a.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["the reader under another name", "domain/run/a.ts", "const { parse } = JSON;\nexport const a = (line: string): unknown => parse(line) as unknown;", READ],
    ["a file the runtime reads", "system/a.ts", "export const a = (file: { readonly json: () => Promise<unknown> }): Promise<unknown> => file.json();", READ],
    ["a line written by a module", "domain/run/a.ts", "export const a = (step: number): string => JSON.stringify({ step });", WRITTEN],
    ["an answer for a program, written by a tool itself", "tool-calls/a.ts", "export const a = (step: number): string => JSON.stringify({ step });", WRITTEN],
    ["a line written by the formats' own writer", "operations/a.ts", 'import { jsonLine } from "../core/text/json.ts";\nexport const a = (): string => jsonLine("a");', WRITTEN],
    ["a format's name", "domain/run/a.ts", 'export const a = (name: string): boolean => name === "run-record";', NAMED],
    ["a format's name between marks of another kind", "domain/run/a.ts", "export const a = (name: string): boolean => name === `run-record`;", NAMED],
    ["a format's name handed to a maker of ids that is the module's own", "domain/run/a.ts", 'const parseId = (kind: string): string => kind;\nexport const a = parseId("run-record");', NAMED],
    ["the reader in brackets", "domain/run/a.ts", 'export const a = (line: string): unknown => JSON["parse"](line) as unknown;', READ],
    ["the reader and the writer handed on", "domain/run/a.ts", "export const a = (): unknown => ({ JSON });", READ],
    ["the reader by way of all there is", "domain/run/a.ts", "export const a = (line: string): unknown => globalThis.JSON.parse(line) as unknown;", READ],
    ["a file the runtime reads, by a name in brackets", "system/a.ts", 'export const a = (file: { readonly json: () => Promise<unknown> }): Promise<unknown> => file["json"]();', READ],
    ["a file the runtime reads, by a function taken out of it", "system/a.ts", "export const a = ({ json }: { readonly json: () => Promise<unknown> }): Promise<unknown> => json();", READ],
    ["a file of data that is imported", "domain/run/a.ts", 'import kept from "./kept.json";\nexport const a: unknown = kept;', READ],
    ["the formats' own writer, by a file that passes it on", "operations/a.ts", 'import { line } from "../formats/lines.ts";\nexport const a = (): string => line("a");', WRITTEN],
    ["the formats' own writer, by a name in marks", "operations/a.ts", 'import { "jsonLine" as line } from "../core/text/json.ts";\nexport const a = (): string => line("a");', WRITTEN],
    ["the formats' own writer, in a whole module", "operations/a.ts", 'import * as json from "../core/text/json.ts";\nexport const a = (): string => json.jsonLine("a");', WRITTEN],
    ["the formats' own writer, passed on", "operations/a.ts", 'export { jsonLine as line } from "../core/text/json.ts";', WRITTEN],
    ["a format whose name is a constant", "formats/second.ts", 'const NAME = "more";\nexport const a = { form: "record", name: NAME, version: 2 } as const;', "a format whose name is not written with it"],
    ["a format whose name has the constant's name", "formats/second.ts", 'const name = "more";\nexport const a = { form: "record", name, version: 2 } as const;', "a format whose name is not written with it"],
    ["a format made from another", "formats/second.ts", 'import { runRecord } from "./run-record.ts";\nexport const a = { ...runRecord, version: 2 } as const;', "a format whose name is not written with it"],
    ["a second module of a name in brackets", "formats/second.ts", 'export const a = { "form": "record", "name": "run-record", version: 2 } as const;', "a second module of a format's name"],
    ["a format's name put together of pieces", "domain/run/a.ts", "export const a = (name: string): boolean => name === \"run-\" + \"record\";", NAMED],
    ["a format's name put together of pieces that have names", "domain/run/a.ts", "const KIND = \"record\";\nexport const a = (name: string): boolean => name === `run-${KIND}`;", NAMED],
    ["a file the runtime reads, by a name that is worked out", "system/a.ts", "const HOW = \"json\";\nexport const a = (file: { readonly json: () => Promise<unknown> }): Promise<unknown> => file[HOW]();", READ],
    ["a file the runtime reads, by a function taken out of it later", "system/a.ts", "export function a(file: { readonly json: () => Promise<unknown> }): Promise<unknown> { let json: () => Promise<unknown>; ({ json } = file); return json(); }", READ],
    ["another notation than JSON", "system/bun.ts", "export const a = (text: string): unknown => Bun.YAML.parse(text);", READ],
    ["another notation than JSON, by its own name", "system/bun.ts", "import { TOML } from \"bun\";\nexport const a = (text: string): unknown => TOML.parse(text);", READ],
    ["what only the runtime can read back", "system/a.ts", "import { deserialize } from \"node:v8\";\nexport const a = (bytes: Uint8Array): unknown => deserialize(bytes);", READ],
    ["a file that is imported as text", "domain/run/a.ts", "import kept from \"./kept.txt\" with { type: \"text\" };\nexport const a: unknown = kept;", READ],
    ["the reader of a line by all there is, in brackets", "domain/run/a.ts", "export const a = (line: string): unknown => globalThis[\"JSON\"].parse(line) as unknown;", READ],
    ["the formats' own writer, called for others by the core", "core/a.ts", 'import { jsonLine } from "./text/json.ts";\nexport const a = (text: string): string => jsonLine(text);', WRITTEN],
    ["a line put together by hand", "domain/run/a.ts", "export const a = (step: number): string => `{\"step\":${step}}\\n`;", WRITTEN],
    ["a line put together by hand of pieces", "operations/a.ts", "const KEY = '\"step\"';\nexport const a = (step: number): string => \"{\" + KEY + \":\" + String(step) + \"}\";", WRITTEN],
    ["a line read by what may only look for a member in it", "operations/events/before-task-stop.ts", "export const a = (line: string): unknown => JSON.parse(line) as unknown;", READ],
    ["a line read by a pattern in what may only look for a member in it", "operations/events/before-task-stop.ts", "export const a = (line: string): string | undefined => /\"step\":(\\d+)/.exec(line)?.[1];", READ],
    ["a member looked for by another event", "operations/events/before-shell-command.ts", 'export const a = (conversation: string, id: string): boolean => conversation.includes(`"taskId":"${id}"`);', WRITTEN],
    ["a line read by a pattern", "domain/run/a.ts", "export const a = (line: string): string | undefined => /\"step\":(\\d+)/.exec(line)?.[1];", READ],
    ["a format's name that a function gives", "domain/run/a.ts", "const kind = (): string => \"record\";\nexport const a = (name: string): boolean => name === `run-${kind()}`;", NAMED],
    ["a format's name handed to a function of the core that takes no kind", "domain/run/a.ts", "import { shout } from \"../../core/ids.ts\";\nexport const a = shout(\"run-record\");", NAMED],
    ["a format's name as the key of a plain text", "domain/run/a.ts", 'export const a = { "tool-call": "a" };', NAMED],
    ["a format's name as the key of an id of another kind", "domain/run/a.ts", 'import type { Id } from "../../core/ids.ts";\nexport const a = (id: Id<"run">): unknown => ({ "tool-call": id });', NAMED],
    ["a format's name beside an object of ids", "domain/run/a.ts", 'import type { Id } from "../../core/ids.ts";\nexport const a = (id: Id<"tool-call">): unknown => ({ id, kind: "tool-call" });', NAMED],
    ["a format's name as the key of a mark of the module's own", "domain/run/a.ts", 'export const a = (id: { readonly kind: "tool-call" }): unknown => ({ "tool-call": id });\ntype Kind = "tool-call";\nexport type B = Kind;', NAMED],
    ["a format's name that an object works out", "domain/run/a.ts", "const own = { get kind(): string { return \"record\"; } };\nexport const a = (name: string): boolean => name === `run-${own.kind}`;", NAMED],
    ["a format's name that a function gives by another", "domain/run/a.ts", "const made = (): (() => string) => () => \"record\";\nexport const a = (name: string): boolean => name === `run-${made()()}`;", NAMED],
    ["a format's name taken out of an object", "domain/run/a.ts", "const { kind } = { kind: \"record\" };\nexport const a = (name: string): boolean => name === `run-${kind}`;", NAMED],
    ["a line put together by hand, by what an object works out", "operations/a.ts", "const own = { get key(): string { return '\"step\"'; } };\nexport const a = (step: number): string => `{${own.key}:${step}}`;", WRITTEN],
    ["a source that is imported as text", "domain/run/a.ts", "import kept from \"../../core/ids.ts\" with { type: \"text\" };\nexport const a: unknown = kept;", READ],
    ["another notation in a format", "formats/b.ts", "export const a = (text: string): unknown => Bun.YAML.parse(text);", READ],
    ["a file the runtime reads, by a function taken out of each of a list", "system/a.ts", "export async function a(all: readonly { readonly json: () => Promise<unknown> }[]): Promise<void> { let json: () => Promise<unknown>; for ({ json } of all) await json(); }", READ],
    ["a file the runtime reads, by a function taken out of a list later", "system/a.ts", "export function a(all: readonly { readonly json: () => Promise<unknown> }[]): unknown { let json: (() => Promise<unknown>) | undefined; [{ json } = { json: undefined }] = all; return json; }", READ],
    ["a format that a class is", "formats/second.ts", "class Second { readonly form = \"record\"; readonly name = \"second\"; }\nexport const a = new Second();", "a format whose name is not written with it"],
    ["a format put together by the language's own call", "formats/second.ts", "export const a = Object.assign({ form: \"record\" }, { name: \"second\" });", "a format whose name is not written with it"],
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
