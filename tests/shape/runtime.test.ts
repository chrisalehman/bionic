// § RUNTIME: what only Bun has stands in one file.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant } from "./program.ts";
import { faults } from "./runtime.ts";

describe("RUNTIME", () => {
  test("no file but system/bun.ts names what only Bun has", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const WHY = "only system/bun.ts names what only Bun has";
  const planted: readonly (readonly [string, string, string])[] = [
    ["the global object of Bun", "export const a = (): string => Bun.version;", "Bun"],
    ["Bun handed on", "export const a = (): unknown => Bun;", "Bun"],
    ["Bun as a member written short", "export const a = { Bun };", "Bun"],
    ["Bun given out by its name", "export { Bun };", "Bun"],
    ["Bun taken apart", "const { version } = Bun;\nexport const a = version;", "Bun"],
    ["Bun as a member of the global object", "export const a = (): unknown => globalThis.Bun;", "globalThis.Bun"],
    ["the same in brackets", "export const a = (): unknown => globalThis[\"Bun\"];", "globalThis[\"Bun\"]"],
    ["the same taken out by a pattern", "const { Bun: own } = globalThis;\nexport const a = own;", "Bun: own"],
    ["the same under another name", "const all = globalThis;\nexport const a = (): unknown => all.Bun;", "all.Bun"],
    ["a name of Bun's beside it", "export const a = (thrown: unknown): boolean => thrown instanceof BuildMessage;", "BuildMessage"],
    ["what a function gives of Bun", "export const a = (): (() => string) => () => Bun.version;", "Bun"],
    ["what an object works out from Bun", "export const a = { get b(): string { return Bun.version; } };", "Bun"],
    ["a member only Bun gives a module", "export const a = import.meta.dir;", "import.meta.dir"],
    ["the version of Bun among the process's", "export const a = (): unknown => process.versions.bun;", "process.versions.bun"],
    ["the module", "import { file } from \"bun\";\nexport const a = file;", "import { file } from \"bun\";"],
    ["a module of its own", "import { dlopen } from \"bun:ffi\";\nexport const a = dlopen;", "import { dlopen } from \"bun:ffi\";"],
    ["a module of its own that no type knows", "export const a = (): Promise<unknown> => import(\"bun:unheard-of\");", "import(\"bun:unheard-of\")"],
    ["the module passed on", "export * from \"bun\";", "export * from \"bun\";"],
    ["a type of the module", "export type A = import(\"bun\").BunFile;", "import(\"bun\").BunFile"],
  ];
  test("each way to name it is found", async () => {
    const found = await faults(plant(Object.fromEntries(planted.map(([, text], i) => [`payload/ts/system/case${i}.ts`, `${text}\n`]))));
    for (const [i, [name, , shown]] of planted.entries()) {
      const mine = found.filter((one) => one.startsWith(`payload/ts/system/case${i}.ts:`));
      expect({ name, found: mine.some((one) => one.endsWith(`: ${WHY}: ${shown}`)) ? shown : mine }).toEqual({ name, found: shown });
    }
  }, 60_000);

  test("one file may, by its whole path, and what Node has too or is only a word is let pass", async () => {
    const names = "import { dlopen } from \"bun:ffi\";\nimport { file } from \"bun\";\nexport const a = (): readonly unknown[] => [Bun.version, dlopen, file(\"b\")];\n";
    const passes = `// Bun runs this.
import { readFileSync } from "node:fs";
export const a = "Bun";
export const b = { Bun: 1, bun: "bun" };
export const c = (): readonly unknown[] => [readFileSync("a"), process.pid, new TextDecoder(), new AbortController(), setTimeout, b.Bun, import.meta.dirname];
export const d = (stop: AbortController): boolean => { stop.signal.addEventListener("abort", () => {}); stop.abort(); return stop.signal.aborted; };
export interface Bunch { readonly Bun: string }
`;
    const others = ["payload/ts/claude-code/system/bun.ts", "payload/ts/core/bun.ts", "payload/ts/system/bad.ts"];
    const found = await faults(plant({ "payload/ts/system/bun.ts": names, "payload/ts/system/passes.ts": passes, ...Object.fromEntries(others.map((path) => [path, names])) }));
    expect([...new Set(found.map((one) => one.split(":")[0]))].sort()).toEqual(others);
    for (const path of others) for (const at of [`${path}:1: ${WHY}: import { dlopen } from "bun:ffi";`, `${path}:2: ${WHY}: import { file } from "bun";`, `${path}:3: ${WHY}: Bun`]) expect(found).toContain(at);
  }, 60_000);
});
