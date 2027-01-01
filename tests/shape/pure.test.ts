// § PURE: nothing but the system folder reaches the machine, and what decides does not name that folder either.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant } from "./program.ts";
import { faults } from "./pure.ts";

describe("PURE", () => {
  test("no part that decides reaches the machine or names the folder that does", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const refused: readonly (readonly [string, string])[] = [
    ["Node in a module", "import { readFileSync } from \"node:fs\";\nexport const a = (): string => String(readFileSync(\"b\"));"],
    ["the process in a module", "export const a = (): number => process.pid;"],
    ["the clock in a module", "export const a = (): number => Date.now();"],
    ["chance in a module", "export const a = (): number => Math.random();"],
    ["the console in a module", "export const a = (): void => { console.log(\"\"); };"],
    ["the global object in a module", "export const a = (): unknown => globalThis;"],
    ["a stream of text in a module", "export const a = (): unknown => new TextDecoderStream();"],
    ["a signal that waits for the clock in a module", "export const a = (): unknown => AbortSignal.timeout(5);"],
    ["the process as a member of something else", "export const a = (): unknown => ({ process });"],
    ["what the file knows of itself", "export const a = (): string => import.meta.url;"],
    ["what the file can load by itself", "export const a = (): unknown => import.meta.require(\"node:fs\");"],
    ["a module that is required", "export const a = (): unknown => require(\"node:fs\");"],
    ["chance in brackets", "export const a = (): number => Math[\"random\"]();"],
    ["chance by another name", "const { random } = Math;\nexport const a = (): number => random();"],
    ["all that counts, handed on", "export const a = (): unknown => Math;"],
    ["the machine's language", "export const a = (b: string, c: string): number => b.localeCompare(c);"],
    ["the machine's language in brackets", "export const a = (b: number): string => b[\"toLocaleString\"]();"],
    ["the machine's language by a name that is worked out", "const HOW = \"localeCompare\";\nexport const a = (b: string, c: string): number => b[HOW](c);"],
    ["the machine's language, taken out of a text", "export const a = (b: string): string => { const { toLocaleUpperCase } = b; return toLocaleUpperCase.call(b); };"],
    ["the machine's language, taken out of a text later", "export const a = (b: string): string => { let up: () => string; ({ toLocaleUpperCase: up } = b); return up.call(b); };"],
    ["where the program stands, taken out of a fault in an object later", "export const a = (one: { readonly of: Error }): unknown => { let b: unknown; ({ of: { stack: b } } = one); return b; };"],
    ["where the program stands, taken out of a fault in a list later", "export const a = (all: readonly Error[]): unknown => { let b: unknown; [{ stack: b }] = all; return b; };"],
    ["where the program stands, taken out of a fault in the rest of a list later", "export const a = (all: readonly Error[]): unknown => { let b: unknown; [...[{ stack: b }]] = all; return b; };"],
    ["where the program stands, by a fault", "export const a = (): string | undefined => new Error(\"\").stack;"],
    ["what each fault is told of the place", "export const a = (one: object): void => Error.captureStackTrace(one);"],
    ["how deep a fault says where it is", "export const a = (): void => { Error.stackTraceLimit = 1; };"],
    ["how a fault says where it is", "export const a = (): unknown => Error.prepareStackTrace;"],
    ["a maker of functions", "export const a = (): unknown => \"\".constructor;"],
    ["a name the file says is there", "declare const Bun: { readonly version: string };\nexport const a = (): string => Bun.version;"],
    ["a class made from one of the runtime's", "export class A extends URLSearchParams {}"],
    ["a class the file says is there", "declare class Worker { readonly a: string }\nexport const a = (one: Worker): string => one.a;"],
    ["a group of names the file says is there", "declare namespace Bun2 { const version: string }\nexport const a = (): string => Bun2.version;"],
    ["the machine's language, of what a function gives", "const own = (b: string) => (): string => b;\nexport const a = (b: string, c: string): number => own(b)().localeCompare(c);"],
    ["the machine's language, of what an object works out", "const own = { get word(): string { return \"\"; } };\nexport const a = (c: string): number => own.word.localeCompare(c);"],
    ["the process, in what an object works out", "export const own = { get at(): unknown { return process; } };"],
    ["the process, by a function that a function gives", "export const own = () => (): unknown => process;"],
    ["a function the file says is there", "declare function fetch(from: string): unknown;\nexport const a = (): unknown => fetch(\"\");"],
    ["the types of a module of the system", "import type { Stats } from \"node:fs\";\nexport const a = (one: Stats): number => one.size;"],
    ["what a class is made from", "export class A extends EventTarget {}"],
    ["a name of the runtime's that is given out", "export { process };"],
    ["a module of the system passed on", "export { readFileSync } from \"node:fs\";"],
  ];
  const allowed = `export interface Kept { readonly at: string; process: string }
export const known = (k: Kept): string => (k.process === "" ? "Date" : k.process.slice(1));
export const most = (n: number): number => (Number.isInteger(n) ? Math.max(n, 2) : 0);
export const decoded = (bytes: Uint8Array): string => new TextDecoder("utf-8", { fatal: true }).decode(bytes);
declare const marked: unique symbol;
export type Marked = string & { readonly [marked]: true };
export const words = { Math: 1, random: 2, process: 3 };
export const sum = words.random + words.process;
export interface Listed extends Iterable<string> { readonly size: number }
export class How implements ErrorOptions { readonly cause = undefined; }
export const least = (text: string): unknown => [BigInt(text), Boolean(text), Infinity, NaN, undefined];
export const first = (all: readonly string[], how: Intl.NumberFormatOptions): string => { const [stack = ""] = all; return stack + String(how.style); };
export const isNone = (one: unknown): boolean => [{ stack: 1 }] === one;
export const ended = (): boolean => { const one = new AbortController(); one.abort(); return one.signal.aborted; };
`;
  test("each way to the machine is found, and only it", async () => {
    const cases = refused.map(([name, text], i) => ({ name, path: `payload/ts/case${i}.ts`, text }));
    const found = await faults(plant({ "payload/ts/allowed.ts": allowed, ...Object.fromEntries(cases.map(({ path, text }) => [path, `${text}\n`])) }));
    expect(cases.map(({ name, path }) => ({ name, found: found.some((one) => one.startsWith(`${path}:`) && one.includes(": only the system folder reaches the machine: ")) }))).toEqual(cases.map(({ name }) => ({ name, found: true })));
    expect(found.filter((one) => !one.startsWith("payload/ts/case"))).toEqual([]);
  });

  test("a tree with no program is none a rule can be held to", async () => {
    await expect(faults(plant({ "tests/a.test.ts": "export {};\n" }))).rejects.toThrow("holds no program");
  });

  test("the system folder may reach the machine, one file of the core may make a digest, and nothing else may", async () => {
    expect(await faults(plant({
      "payload/ts/system/worse.ts": "import { API } from \"typescript/async\";\nexport const a = (): unknown => API;\n",
      "payload/ts/module.ts": "import { dlopen } from \"bun:ffi\";\nexport const a = (): unknown => dlopen;\nexport const b = (): string => Bun.version;\n",
      "payload/ts/core/text/digest.ts": "import { createHash } from \"node:crypto\";\nexport const a = (text: string): string => createHash(\"sha256\").update(text).digest(\"hex\");\n",
      "payload/ts/core/other.ts": "import { createHash } from \"node:crypto\";\nexport const a = (): unknown => createHash;\n",
      "payload/ts/core/text/other.ts": "import { createHash } from \"node:crypto\";\nexport const a = (): unknown => createHash;\n",
      "payload/ts/system/bun.ts": "import { dlopen } from \"bun:ffi\";\nimport { YAML } from \"bun\";\nexport const a = (): unknown => [dlopen, YAML];\n",
      "payload/ts/system/good.ts": "import { readFileSync } from \"node:fs\";\nexport const a = (): number => readFileSync(\"b\").length + process.pid;\n",
    }))).toEqual([
      "payload/ts/core/other.ts:1: only the system folder reaches the machine: import { createHash } from \"node:crypto\";",
      "payload/ts/core/text/other.ts:1: only the system folder reaches the machine: import { createHash } from \"node:crypto\";",
      "payload/ts/module.ts:1: only the system folder reaches the machine: import { dlopen } from \"bun:ffi\";",
      "payload/ts/module.ts:3: only the system folder reaches the machine: Bun",
      "payload/ts/system/worse.ts:1: only the system folder reaches the machine: import { API } from \"typescript/async\";",
    ]);
  });

  test("one file of the adapter may name the two streams of the process and no more of it, and no other file may", async () => {
    const streams = "export const a = (): readonly unknown[] => [process.stdin, process.stdout];\n";
    expect(await faults(plant({
      "payload/ts/claude-code/serve.ts": `${streams}export const c = (): unknown => process.stderr;\nexport const d = (): unknown => process;\n`,
      "payload/ts/claude-code/other.ts": streams,
      "payload/ts/domain/serve.ts": streams,
    }))).toEqual([
      "payload/ts/claude-code/other.ts:1: only the system folder reaches the machine: process",
      "payload/ts/claude-code/other.ts:1: only the system folder reaches the machine: process",
      "payload/ts/claude-code/serve.ts:2: only the system folder reaches the machine: process",
      "payload/ts/claude-code/serve.ts:3: only the system folder reaches the machine: process",
      "payload/ts/domain/serve.ts:1: only the system folder reaches the machine: process",
      "payload/ts/domain/serve.ts:1: only the system folder reaches the machine: process",
    ]);
  });

  test("the file of the digest may take nothing else", async () => {
    const text = "import { readFileSync } from \"node:fs\";";
    expect(await faults(plant({ "payload/ts/core/text/digest.ts": `${text}\nexport const a = (): string => String(readFileSync("b"));\n` }))).toEqual([`payload/ts/core/text/digest.ts:1: only the system folder reaches the machine: ${text}`]);
  });

  test("a part that decides may not take even a type from the system folder, and what serves a call may", async () => {
    const passes = "export type { Clock } from \"../system/clock.ts\";\n";
    expect(await faults(plant({ "payload/ts/system/clock.ts": "export interface Clock { readonly passed: () => number }\n", "payload/ts/core/a.ts": passes }))).toEqual([`payload/ts/core/a.ts:1: what decides is handed what the system folder reads: ${passes.trim()}`]);
    const takes = "import type { Clock } from \"../system/clock.ts\";\nexport const a = (clock: Clock): number => clock.passed();\n";
    const found = await faults(plant({
      "payload/ts/system/clock.ts": "export interface Clock { readonly passed: () => number }\n",
      ...Object.fromEntries(["core", "formats", "domain", "messages", "operations", "events"].map((folder) => [`payload/ts/${folder}/a.ts`, takes])),
    }));
    expect(found).toEqual(["core", "domain", "formats", "messages"].map((folder) => `payload/ts/${folder}/a.ts:1: what decides is handed what the system folder reads: import type { Clock } from "../system/clock.ts";`));
  });
});
