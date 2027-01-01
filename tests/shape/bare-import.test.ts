// § BARE-IMPORT: what ships imports its own files and the standard modules, and no package.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults } from "./bare-import.ts";
import { plant } from "./program.ts";

describe("BARE-IMPORT", () => {
  test("no file of the program imports a package", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  const OTHER = "an import of what is neither a standard module nor a file of the program";
  const UNSAID = "an import that does not say here what it takes";
  const planted: readonly (readonly [string, string, string])[] = [
    ["a package", "import { z } from \"zod\";", OTHER],
    ["a package's type alone", "import type { Node } from \"typescript/ast\";", OTHER],
    ["a package that is installed here", "import { API } from \"typescript/async\";", OTHER],
    ["a package with an owner", "export { a } from \"@owner/a\";", OTHER],
    ["a package run for what it does", "import \"zod\";", OTHER],
    ["a package passed on whole", "export * from \"zod\";", OTHER],
    ["a package in a type", "export type A = import(\"zod\").A;", OTHER],
    ["a package that is added to", "declare module \"zod\" { interface A { readonly b: string } }", OTHER],
    ["a package taken while running", "export const a = (): Promise<unknown> => import(\"zod\");", OTHER],
    ["a package taken by require", "export const a = (): unknown => require(\"zod\");", OTHER],
    ["a standard module by a name a package can have", "import { join } from \"path\";\nexport const a = join;", OTHER],
    ["a module that is standard by its name alone", "import { a } from \"node:unheard-of\";", OTHER],
    ["a file by its place on this machine", "import { a } from \"/srv/a.ts\";", OTHER],
    ["a file at an address", "import { a } from \"https://host.invalid/a.ts\";", OTHER],
    ["a package with its catalog and version", "import { a } from \"jsr:@owner/a@4\";", OTHER],
    ["a name that is worked out", "const name = \"zod\";\nexport const a = (): Promise<unknown> => import(name);", UNSAID],
    ["a name put together", "export const a = (): Promise<unknown> => import(`z${\"od\"}`);", UNSAID],
  ];
  test("each way to take a package is found, in the entry too", async () => {
    const files: Record<string, string> = Object.fromEntries(planted.map(([, text], i) => [`payload/ts/case${i}.ts`, `${text}\nexport {};\n`]));
    const found = await faults(plant({ ...files, "payload/ts/main.ts": "await import(\"zod\");\n" }));
    for (const [i, [name, , why]] of planted.entries()) expect({ name, found: found.filter((one) => one.startsWith(`payload/ts/case${i}.ts:`)).map((one) => one.includes(`: ${why}: `)) }).toEqual({ name, found: [true] });
    expect(found.filter((one) => one.startsWith("payload/ts/main.ts:"))).toEqual([`payload/ts/main.ts:1: ${OTHER}: import("zod")`]);
  }, 60_000);

  test("a file of the program, a standard module and Bun's own are let pass", async () => {
    const passes = "import { readFileSync } from \"node:fs\";\nimport { readFile } from \"node:fs/promises\";\nimport { b } from \"./b.ts\";\nimport { file } from \"bun\";\nimport { c } from \"../core/c.ts\";\nexport const a = [readFileSync, readFile, b, file, c];\n";
    expect(await faults(plant({ "payload/ts/system/a.ts": passes, "payload/ts/system/b.ts": "export const b = \"from zod\";\n", "payload/ts/core/c.ts": "export const c = 1;\n" }))).toEqual([]);
  }, 60_000);
});
