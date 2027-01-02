// § NO-BLOCKING: nothing in the core reads a file or starts a process in the form that stands still until it is done.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { EXCEPTIONS, faults } from "./no-blocking.ts";
import { plant, PROGRAM } from "./program.ts";

const WHY = "nothing in the core waits in the blocking form";

describe("NO-BLOCKING", () => {
  test("no file of the program names a blocking form but the exceptions that are written down", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, 60_000);

  // Written in two parts, for a case here is a text and takes nothing of the module that removes files.
  const FS = `${'"node:'}fs"`;
  const planted: readonly (readonly [string, string])[] = [
    ["a file read by its imported name", `import { readFileSync } from ${FS};\nexport const a = (): string => readFileSync("a", "utf8");`],
    ["the same under another name", `import { readFileSync as look } from ${FS};\nexport const a = (): string => look("a", "utf8");`],
    ["the same as a member of the whole module", `import * as fs from ${FS};\nexport const a = (): string => fs.readFileSync("a", "utf8");`],
    ["the same in brackets", `import * as fs from ${FS};\nexport const a = (): string => fs["readFileSync"]("a", "utf8");`],
    ["the same taken out by a pattern", `import * as fs from ${FS};\nconst { readFileSync: look } = fs;\nexport const a = (): string => look("a", "utf8");`],
    ["the same out of a module loaded later", `export const a = async (): Promise<string> => (await import(${FS})).readFileSync("a", "utf8");`],
    ["the same passed on", `export { readFileSync } from ${FS};`],
    ["a file opened", `import { openSync } from ${FS};\nexport const a = (): number => openSync("a", "r");`],
    ["a file written", `import { writeFileSync } from ${FS};\nexport const a = (): void => writeFileSync("a", "b");`],
    ["a program started", 'import { spawnSync } from "node:child_process";\nexport const a = (): unknown => spawnSync("git");'],
    ["a shell line", 'import { execSync } from "node:child_process";\nexport const a = (): unknown => execSync("git");'],
    ["a program's file", 'import { execFileSync } from "node:child_process";\nexport const a = (): unknown => execFileSync("git");'],
    ["a program started by Bun", 'export const a = (): unknown => Bun.spawnSync(["git"]);'],
    ["a wait", "export const a = (): void => Bun.sleepSync(5);"],
    ["a wait for another thread", "export const a = (b: Int32Array): unknown => Atomics.wait(b, 0, 0);"],
    ["a database", 'import { Database } from "bun:sqlite";\nexport const a = (): unknown => new Database("a");'],
  ];
  test("each way to name one is found", async () => {
    const found = await faults(plant(Object.fromEntries(planted.map(([, text], i) => [`${PROGRAM}system/case${i}.ts`, `${text}\n`]))));
    expect(planted.filter((_, i) => !found.some((one) => one.startsWith(`${PROGRAM}system/case${i}.ts:`) && one.includes(`: ${WHY}: `))).map(([name]) => name)).toEqual([]);
  }, 60_000);

  test("a look at a name passes, and so does what waits, a word, and a member of the program's own", async () => {
    const passes = `// readFileSync reads a file.
import { accessSync, lstatSync, readdirSync, readlinkSync, realpathSync, statSync } from "node:fs";
import { readFile } from "node:fs/promises";
import { spawn } from "node:child_process";
export const a = (): readonly unknown[] => [accessSync, lstatSync("a"), readdirSync("a"), readlinkSync("a"), realpathSync.native("a"), statSync("a"), readFile("a"), spawn("git")];
export const b = { readFileSync: (path: string): string => path };
export const c = (): string => b.readFileSync("execSync");
`;
    expect(await faults(plant({ [`${PROGRAM}system/passes.ts`]: passes }))).toEqual([]);
  }, 60_000);

  const [exception] = EXCEPTIONS;
  test("an exception holds for one function of one file and one name", async () => {
    if (exception === undefined) return;
    const reads = (name: string, by: string): string => `import { ${by} } from ${FS};\nexport function ${name}(): unknown { return ${by}("a"); }\n`;
    const found = await faults(plant({ [exception.file]: `${reads(exception.function, exception.name)}export const other = (): unknown => ${exception.name}("b");\nexport const more = { ${exception.function}x: () => ${exception.name}("c") };\n`, [`${PROGRAM}system/other.ts`]: reads(exception.function, exception.name) }));
    expect(found.map((one) => one.split(`: ${WHY}`)[0])).toEqual([`${PROGRAM}system/other.ts:1`, `${PROGRAM}system/other.ts:2`, `${exception.file}:3`, `${exception.file}:4`]);
  }, 60_000);
  test("each exception is still one: the function stands in its file and uses the name", () => {
    for (const { file, function: name, name: used } of EXCEPTIONS) {
      const text = readFileSync(join(ROOT, file), "utf8");
      const from = text.indexOf(`function ${name}(`);
      expect({ name, stands: from !== -1 && text.slice(from, text.indexOf("\n}\n", from)).includes(`${used}(`) }).toEqual({ name, stands: true });
    }
  });
});
