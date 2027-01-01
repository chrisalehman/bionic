// § IMPORTS: every import follows the order of the folders and of the domain's modules.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./imports.ts";
import { plant } from "./program.ts";

describe("IMPORTS", () => {
  test("every import follows the order, and none goes round in a circle", async () => {
    expect(await faults(ROOT)).toEqual([]);
  });

  /** One file in each folder, and one in two modules of the domain, each giving out a type and a value. */
  const FILES = ["core/a.ts", "formats/a.ts", "domain/plan/a.ts", "domain/landing/a.ts", "domain/declared.ts", "messages/a.ts", "system/a.ts", "operations/a.ts", "tool-calls/a.ts", "events/a.ts", "claude-code/a.ts"];
  const GIVES = "export type A = string;\nexport const a = 1;\n";
  const from = (path: string, other: string): string => `${"../".repeat(path.split("/").length - 1) || "./"}${other}`;
  /** What the folders' order says of each file: the files it may import whole, by their place above, and those it may take types from. */
  const MAY: Readonly<Record<string, readonly [whole: readonly number[], types: readonly number[]]>> = {
    "core/a.ts": [[], []],
    "formats/a.ts": [[0], []],
    "domain/plan/a.ts": [[0, 1], []],
    "domain/landing/a.ts": [[0, 1, 2], []],
    "domain/declared.ts": [[0, 1, 2, 3], []],
    "messages/a.ts": [[0], [1, 2, 3, 4]],
    "system/a.ts": [[0], []],
    "operations/a.ts": [[0, 1, 2, 3, 4, 5, 6], []],
    "tool-calls/a.ts": [[0, 1, 2, 3, 4, 5, 6, 7], []],
    "events/a.ts": [[0, 1, 2, 3, 4, 5, 6, 7], []],
    "claude-code/a.ts": [[0, 1, 2, 3, 4, 5, 6, 7, 8, 9], []],
  };
  const pairs = FILES.flatMap((path) => FILES.filter((other) => other !== path).map((other) => ({ path, other })));
  const passes = (path: string, other: string, typesOnly: boolean): boolean => {
    const [whole, types] = MAY[path] ?? [[], []];
    const at = FILES.indexOf(other);
    return whole.includes(at) || (typesOnly && types.includes(at));
  };
  for (const [kind, typesOnly] of [["{ a as b }", false], ["type { A as B }", true], ["{ type A as B }", true]] as const) {
    test(`each folder takes ${kind} from what stands before it and from nothing else`, async () => {
      const found: { readonly path: string; readonly other: string; readonly passes: boolean }[] = [];
      for (const { path, other } of pairs) {
        const files = { ...Object.fromEntries(FILES.map((one) => [`payload/ts/${one}`, GIVES])), [`payload/ts/${path}`]: `import ${kind} from "${from(path, other)}";\n${GIVES}` };
        found.push({ path, other, passes: (await faults(plant(files))).length === 0 });
      }
      expect(found).toEqual(pairs.map(({ path, other }) => ({ path, other, passes: passes(path, other, typesOnly) })));
    }, 60_000);
  }

  const planted: readonly (readonly [name: string, files: Readonly<Record<string, string>>, faults: readonly string[]])[] = [
    ["a name passed on", { "core/b.ts": 'export { a } from "../formats/a.ts";\n' }, ['payload/ts/core/b.ts:1: core/ may not import formats/: export { a } from "../formats/a.ts";']],
    ["a whole module passed on", { "core/b.ts": 'export * from "../formats/a.ts";\n' }, ['payload/ts/core/b.ts:1: core/ may not import formats/: export * from "../formats/a.ts";']],
    ["an import inside a type", { "core/b.ts": 'export type B = import("../formats/a.ts").A;\n' }, ['payload/ts/core/b.ts:1: core/ may not import formats/: import("../formats/a.ts").A']],
    ["an import inside a type, from a module that stands later", { "domain/run/b.ts": "export type B = import(\"../steps/c.ts\").A;\n", "domain/steps/c.ts": GIVES }, ["payload/ts/domain/run/b.ts:1: a module imports only the modules before it: import(\"../steps/c.ts\").A"]],
    ["types taken from a module that stands later", { "domain/run/types.ts": "import type { A } from \"../agents/types.ts\";\nexport type B = A;\n", "domain/agents/types.ts": GIVES }, ["payload/ts/domain/run/types.ts:1: a module imports only the modules before it: import type { A } from \"../agents/types.ts\";"]],
    ["a file that imports itself", { "domain/run/types.ts": "import type { A } from \"../run/types.ts\";\nexport type B = A;\nexport type A = string;\n" }, ["imports go round in a circle: payload/ts/domain/run/types.ts"]],
    ["a way round by an allowed folder", { "domain/run/b.ts": "import type { A } from \"../../core/../system/c.ts\";\nexport type B = A;\n", "system/c.ts": GIVES }, ["payload/ts/domain/run/b.ts:1: domain/ may not import system/: import type { A } from \"../../core/../system/c.ts\";"]],
    ["a module that is added to from another", { "core/b.ts": "declare module \"../formats/a.ts\" { interface More { readonly b: string } }\nexport const b = 1;\n" }, ["payload/ts/core/b.ts:1: core/ may not import formats/: declare module \"../formats/a.ts\" { interface More { readonly b: string } }"]],
    ["a file that is required", { "core/b.ts": "export const b: unknown = require(\"../formats/a.ts\");\n" }, ["payload/ts/core/b.ts:1: core/ may not import formats/: require(\"../formats/a.ts\")"]],
    ["a file that is required by the file's own means", { "core/b.ts": "export const b: unknown = import.meta.require(\"../formats/a.ts\");\n" }, ["payload/ts/core/b.ts:1: core/ may not import formats/: import.meta.require(\"../formats/a.ts\")"]],
    ["a file that is required under a name", { "core/b.ts": "import b = require(\"../formats/a.ts\");\nexport const c = b;\n" }, ["payload/ts/core/b.ts:1: core/ may not import formats/: require(\"../formats/a.ts\")"]],
    ["an import whose words are put in marks of another kind", { "core/b.ts": "export const b = (): Promise<unknown> => import(`../formats/a.ts`);\n" }, ["payload/ts/core/b.ts:1: core/ may not import formats/: import(`../formats/a.ts`)"]],
    ["a circle of two files that name each other as they would be built", { "core/b.ts": "export * from \"./c.js\";\n", "core/c.ts": "export * from \"./b.js\";\n" }, ["imports go round in a circle: payload/ts/core/b.ts, payload/ts/core/c.ts"]],
    ["an import for what the other does as it loads", { "core/b.ts": 'import "../formats/a.ts";\n' }, ['payload/ts/core/b.ts:1: core/ may not import formats/: import "../formats/a.ts";']],
    ["an import made while running", { "events/b.ts": 'export const b = (): Promise<unknown> => import("../tool-calls/a.ts");\n' }, ['payload/ts/events/b.ts:1: events/ may not import tool-calls/: import("../tool-calls/a.ts")']],
    ["an import of a name made while running", { "events/b.ts": "export const b = (name: string): Promise<unknown> => import(name);\n" }, ["payload/ts/events/b.ts:1: an import that names no file: import(name)"]],
    ["a file that stands in none of the folders", { "helpers/b.ts": "export const b = 1;\n" }, ["payload/ts/helpers/b.ts: stands in none of the program's folders"]],
    ["a module the domain does not have", { "domain/more/b.ts": "export const b = 1;\n" }, ["payload/ts/domain/more/b.ts: stands in none of the program's folders"]],
    ["an import of the program's entry", { "main.ts": "export const main = 1;\n", "events/b.ts": 'export { main } from "../main.ts";\n' }, ['payload/ts/events/b.ts:1: an import of what stands in none of the program\'s folders: export { main } from "../main.ts";']],
    ["two files of one folder that need each other", { "core/b.ts": 'import type { C } from "./c.ts";\nexport type B = C;\n', "core/c.ts": 'import type { B } from "./b.ts";\nexport type C = B;\n' }, ["imports go round in a circle: payload/ts/core/b.ts, payload/ts/core/c.ts"]],
    ["a circle of three, and not the file that leads to it or the one it leads to", {
      "core/b.ts": 'export * from "./c.ts";\n', "core/c.ts": 'export * from "./d.ts";\nexport * from "./a.ts";\n', "core/d.ts": 'export * from "./b.ts";\n', "core/e.ts": 'export * from "./b.ts";\n',
    }, ["imports go round in a circle: payload/ts/core/b.ts, payload/ts/core/c.ts, payload/ts/core/d.ts"]],
  ];
  const AROUND = { "payload/ts/core/a.ts": GIVES, "payload/ts/formats/a.ts": GIVES, "payload/ts/tool-calls/a.ts": GIVES };
  for (const [name, files, said] of planted) {
    test(`it finds ${name}`, async () => {
      expect(await faults(plant({ ...AROUND, ...Object.fromEntries(Object.entries(files).map(([path, text]) => [`payload/ts/${path}`, text])) }))).toEqual([...said]);
    });
  }
  test("the program's entry, which stands beside the folders, may load the adapter", async () => {
    expect(await faults(plant({ "payload/ts/claude-code/a.ts": GIVES, "payload/ts/main.ts": 'const { a } = await import("./claude-code/a.ts");\nexport const b = a;\n' }))).toEqual([]);
  });
});
