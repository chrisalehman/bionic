// § ALL: the one test command runs every test file inside the sandbox, and what it cannot run or cannot read fails it.
import "../preload.ts";
import { describe, expect, spyOn, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { EVERY_TEST, IN_SANDBOX, testRun } from "../../tools/ts/test.ts";
import { command, recordingOf } from "../replay/made.ts";

const LONG = 60_000;
/** A test file of its own, outside the repository, whose tests are the lines given. */
function testsOf(...lines: readonly string[]): string {
  const at = join(realpathSync(mkdtempSync(join(tmpdir(), "tests-"))), "made.test.ts");
  writeFileSync(at, `import { expect, test } from "bun:test";\n${lines.join("\n")}\n`);
  return at;
}
const calls = (): string => recordingOf([[command("ls"), "nothing"]]);
const PASSES = 'test("one and one", () => { expect(1 + 1).toBe(2); });';
/** What the command says of a run of these tests, as it runs all. */
async function run(recordings: string, ...files: readonly string[]): Promise<readonly [code: number, tally: string | undefined, refusals: readonly string[]]> {
  const { code, lines } = await testRun({ command: [...IN_SANDBOX, ...files], recordings, isShown: false });
  return [code, lines.find((line) => / passed, /.test(line)), lines.filter((line) => line.includes("refused"))];
}

describe("ALL", () => {
  test("it is the script `test`, it runs every test file, and it starts them in the sandbox", async () => {
    const { scripts } = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8")) as { readonly scripts: Readonly<Record<string, string>> };
    expect(scripts["test"]).toBe('"$npm_execpath" tools/ts/test.ts');
    expect(IN_SANDBOX.slice(1, 4)).toEqual([join(ROOT, "tools/ts/sandbox.ts"), "bun", "test"]);
    expect(IN_SANDBOX[4]).toBe("--parallel=2");
    expect(EVERY_TEST).toEqual([...IN_SANDBOX, "./tests/"]);
    const asked = testsOf(`test("where", () => { expect(process.env["BIONIC_SANDBOX_KEEP"]).toBeString(); expect(process.cwd()).toBe(${JSON.stringify(ROOT)}); });`);
    expect(await run(calls(), asked)).toEqual([0, "test: 1 passed, 0 failed, 0 not run, in 1 files", []]);
  }, LONG);

  test("the landing's check is the same run without the planted faults", () => {
    const { scripts } = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8")) as { readonly scripts: Readonly<Record<string, string>> };
    expect(scripts["check"]).toBe(`"$npm_execpath" tools/ts/sandbox.ts bun test --path-ignore-patterns 'tests/planted/**' ./tests/`);
  });

  test("a test that fails fails it, among others that pass", async () => {
    const [code, tally, refusals] = await run(calls(), testsOf(PASSES), testsOf(PASSES, 'test("one and two", () => { expect(1 + 2).toBe(2); });'));
    expect([code, tally, refusals]).toEqual([1, "test: 2 passed, 1 failed, 0 not run, in 2 files", ["test: refused — the run of the tests ended with 1"]]);
  }, LONG);

  const PASSED_OVER: readonly (readonly [name: string, line: string])[] = [["skipped", 'test.skip("another", () => {});'], ["still to be written", 'test.todo("another");']];
  for (const [name, line] of PASSED_OVER) {
    test(`a test that is ${name} fails it`, async () => {
      expect(await run(calls(), testsOf(PASSES, line))).toEqual([1, "test: 1 passed, 0 failed, 1 not run, in 1 files", ["test: refused — 1 of the tests did not run"]]);
    }, LONG);
  }

  test("a run that ends before its tests are told fails it", async () => {
    const [code, tally, refusals] = await run(calls(), testsOf(PASSES, 'process.exit(0);'));
    expect([code, tally, refusals]).toEqual([1, undefined, ["test: refused — it did not say what it ran"]]);
  }, LONG);

  test("a recorded call that cannot be read fails it, by the replay's own reading", async () => {
    const replaysOf = (recordings: string): string => testsOf(
      `import { replay } from ${JSON.stringify(join(ROOT, "tests/replay/run.ts"))};`,
      `test("the calls are replayed", async () => { expect(await replay({ recordings: ${JSON.stringify(recordings)} })).toHaveLength(1); }, 60_000);`,
    );
    const whole = calls();
    expect((await run(whole, replaysOf(whole)))[0]).toBe(0);
    const torn = calls();
    appendFileSync(join(torn, "calls/made.test.sh.jsonl"), '{"test":"made.test.sh"\n');
    const { code, lines } = await testRun({ command: [...IN_SANDBOX, replaysOf(torn)], recordings: torn, isShown: false });
    expect([code, lines[0]]).toEqual([1, "test: 0 passed, 1 failed, 0 not run, in 1 files"]);
  }, 2 * LONG);

  test("recordings that are absent or hold no call fail it, and nothing is run", async () => {
    const none = realpathSync(mkdtempSync(join(tmpdir(), "none-")));
    const empty = realpathSync(mkdtempSync(join(tmpdir(), "none-")));
    mkdirSync(join(empty, "calls"));
    const hollow = calls();
    writeFileSync(join(hollow, "calls/made.test.sh.jsonl"), "");
    const ran = join(none, "ran");
    for (const recordings of [none, empty, hollow]) {
      expect(await run(recordings, testsOf(`import { writeFileSync } from "node:fs"; writeFileSync(${JSON.stringify(ran)}, "");`, PASSES))).toEqual([1, undefined, [`test: refused, and nothing was run — there are no recorded calls in ${recordings}, so the replay cannot be made`]]);
      expect(() => readFileSync(ran)).toThrow("ENOENT");
    }
    expect((await run(calls(), testsOf(`import { writeFileSync } from "node:fs"; writeFileSync(${JSON.stringify(ran)}, "ran");`, PASSES)))[0]).toBe(0);
    expect(readFileSync(ran, "utf8")).toBe("ran");
  }, LONG);

  test("what the tests print is shown as it comes", async () => {
    const shown: string[] = [];
    const out = spyOn(process.stdout, "write").mockImplementation((some) => shown.push(String(some)) > 0);
    try {
      await testRun({ command: ["/bin/echo", "said by a test"], recordings: calls() });
    } finally {
      out.mockRestore();
    }
    expect(shown).toEqual(["said by a test\n"]);
  });

  test("a word it does not know is refused", () => {
    for (const words of [["tests/all"], ["--count"]]) {
      const { status, stderr } = spawnSync(process.execPath, [join(ROOT, "tools/ts/test.ts"), ...words], { cwd: ROOT, encoding: "utf8" });
      expect([status, stderr]).toEqual([1, "usage: bun tools/ts/test.ts [--count <program> [argument …]]\n"]);
    }
  });
});
