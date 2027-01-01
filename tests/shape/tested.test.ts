// § TESTED: each part below the handlers has tests of its own, and they fail when the part does nothing.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { plant } from "./program.ts";
import { faults } from "./tested.ts";

describe("TESTED", () => {
  // Each part's tests run in a process of their own, one file at a time until one of them fails.
  const LONG = 300_000;

  test("each part has tests of its own that need neither the shell nor a recording, and fail when it does nothing", async () => {
    expect(await faults(ROOT)).toEqual([]);
  }, LONG);

  const PART = {
    "payload/ts/domain/plan/size.ts": "export const double = (size: number): number => size * 2;\nexport function half(size: number): number {\n  return size / 2;\n}\nexport const FOUR = double(2);\n",
  };
  const TAKES = 'import { expect, test } from "bun:test";\nimport { double, half, FOUR } from "../payload/ts/domain/plan/size.ts";\n';
  const NONE = ["domain/plan: has no test of its own that needs neither the shell nor a recording"];
  const cases: readonly (readonly [name: string, tests: Readonly<Record<string, string>>, faults: readonly string[]])[] = [
    ["a part whose second test fails when it does nothing", {
      "tests/plan.test.ts": `${TAKES}test("a", () => { expect([typeof double, FOUR]).toEqual(["function", 4]); });\ntest("the half (of two)", () => { expect(half(2)).toBe(1); });\n`,
    }, []],
    ["a part whose second file fails when it does nothing", {
      "tests/a.test.ts": `${TAKES}test("a", () => { expect([typeof half, typeof double, FOUR]).toEqual(["function", "function", 4]); });\n`,
      "tests/b.test.ts": `${TAKES}test("a", () => { expect([half(2), double(2), FOUR]).toEqual([1, 4, 4]); });\n`,
    }, []],
    ["a part whose test names files of the shell and starts nothing", {
      "tests/plan.test.ts": `${TAKES}const PLACES = ["hooks/a.sh", "bash -c true"];\ntest("a", () => { expect(half(double(FOUR)) + PLACES.length).toBe(6); });\n`,
    }, []],
    ["a part whose test starts a shell by what Bun gives", {
      "tests/plan.test.ts": `${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(Bun.spawnSync(["/bin/sh", "-c", "exit 0"]).exitCode)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test names a shell and has the program start it", {
      "payload/ts/system/run.ts": 'import { spawnSync } from "node:child_process";\nexport const run = (words: readonly string[]): number => Number(spawnSync(words[0] ?? "", words.slice(1)).status);\n',
      "tests/system.test.ts": 'import { expect, test } from "bun:test";\nimport { run } from "../payload/ts/system/run.ts";\ntest("a", () => { expect(run(["true"])).toBe(0); });\n',
      "tests/support/shell.ts": 'import { run } from "../../payload/ts/system/run.ts";\nexport const ran = (): number => run(["/bin/sh", "-c", "exit 0"]);\n',
      "tests/plan.test.ts": `import { ran } from "./support/shell.ts";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + ran()).toBe(4); });\n`,
    }, NONE],
    ["a part with no test", { "tests/plan.test.ts": 'import { test } from "bun:test";\ntest("a", () => {});\n' }, NONE],
    ["a part only a handler's test reaches", {
      "payload/ts/events/a.ts": "export const a = 1;\n",
      "tests/plan.test.ts": `import { a } from "../payload/ts/events/a.ts";\n${TAKES}test("a", () => { expect(double(a) + half(a) + FOUR).toBe(6.5); });\n`,
    }, NONE],
    ["a part only a later part's test reaches", {
      "payload/ts/domain/landing/a.ts": "export const a = 1;\n",
      "tests/plan.test.ts": `import { a } from "../payload/ts/domain/landing/a.ts";\n${TAKES}test("a", () => { expect(double(a) + half(a) + FOUR).toBe(6.5); });\n`,
    }, NONE],
    ["a part whose test needs a recording, by way of another file", {
      "tools/ts/recorded.ts": 'export const kept = (): string => "";\n',
      "tests/help.ts": 'export { kept } from "../tools/ts/recorded.ts";\n',
      "tests/plan.test.ts": `import { kept } from "./help.ts";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + kept()).toBe("4"); });\n`,
    }, NONE],
    ["a part whose test starts a shell", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync("/bin/sh", ["-c", "exit 0"]).status)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts a shell by what it is asked to run", {
      "tests/plan.test.ts": `import { execSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + execSync("printf 1").length).toBe(5); });\n`,
    }, NONE],
    ["a part whose test asks for a shell", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync("exit 0", { shell: true }).status)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts a shell by way of another file", {
      "tests/help.ts": 'import { spawnSync } from "node:child_process";\nexport const ran = (): number => Number(spawnSync("bash", ["-c", "exit 0"]).status);\n',
      "tests/plan.test.ts": `import { ran } from "./help.ts";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + ran()).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts a shell whose name is put together", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\nconst BIN = "/bin/";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync(BIN + "sh", ["-c", "exit 0"]).status)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts a shell that a function names", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\nconst named = { shell: (): string => "sh" };\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync("/bin/" + named.shell(), ["-c", "exit 0"]).status)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test runs a file of the shell", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync("./hooks/a.sh").status ?? 0)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts the person's own shell", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(spawnSync(process.env["SHELL"] ?? "", ["-c", "exit 0"]).status ?? 0)).toBe(4); });\n`,
    }, NONE],
    ["a part whose test starts a shell by a member", {
      "tests/plan.test.ts": `import * as child from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + child.execSync("printf 1").length).toBe(5); });\n`,
    }, NONE],
    ["a part whose test names a shell with its words", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + "env bash -c true".split(" ").length + Number(spawnSync("true").status)).toBe(8); });\n`,
    }, NONE],
    ["a part whose test starts a shell by what another file passes on", {
      "tests/support/start.ts": 'export { execSync as start } from "node:child_process";\n',
      "tests/plan.test.ts": `import { start } from "./support/start.ts";\n${TAKES}test("a", () => { expect(half(double(FOUR)) + start("printf 1").length).toBe(5); });\n`,
    }, NONE],
    ["a part whose test starts a shell an object names, by another name of what starts it", {
      "tests/plan.test.ts": `import { spawnSync } from "node:child_process";\nconst start = spawnSync;\nconst own = { get name(): string { return "sh"; } };\n${TAKES}test("a", () => { expect(half(double(FOUR)) + Number(start("/bin/" + own.name, ["-c", "exit 0"]).status)).toBe(4); });\n`,
    }, NONE],
    ["a part whose tests pass when it does nothing", {
      "tests/plan.test.ts": `${TAKES}test("a", () => { expect(typeof half(double(FOUR))).not.toBe("string"); });\n`,
    }, ["domain/plan: its tests pass when it does nothing: tests/plan.test.ts"]],
    ["a part whose test fails as it is", {
      "tests/plan.test.ts": `${TAKES}test("a", () => { expect(half(double(FOUR))).toBe(5); });\n`,
    }, ["domain/plan: tests/plan.test.ts fails with the part as it is too: a"]],
  ];
  for (const [name, tests, said] of cases) {
    test(said.length === 0 ? `it lets pass ${name}` : `it finds ${name}`, async () => {
      expect(await faults(plant({ ...PART, ...tests }))).toEqual([...said]);
    }, LONG);
  }
});
