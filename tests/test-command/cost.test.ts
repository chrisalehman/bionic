// § COST: what a run of the tests cost is told beside what the shell's suite cost.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileAt, FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { costOf, countingStarts, SHELL_SUITE, startsBetween, testRun } from "../../tools/ts/test.ts";
import { command, recordingOf } from "../replay/made.ts";

const STARTS = 200;
const MANY = `for one in $(/usr/bin/seq ${STARTS}); do /usr/bin/true; done`;

describe("COST", () => {
  test("the report has the time and the count of this run, those of the shell's suite beside them, and when they hold", async () => {
    const tests = join(realpathSync(mkdtempSync(join(tmpdir(), "said-"))), "said");
    writeFileSync(tests, " 3 pass\n 0 fail\n 4 expect() calls\nRan 3 tests across 2 files. [1.00ms]\n");
    const { code, lines } = await testRun({ command: ["/bin/sh", "-c", `/bin/sleep 1; ${MANY}; /bin/cat ${tests}`], recordings: recordingOf([[command("ls"), "nothing"]]), isShown: false });
    expect(code).toBe(0);
    expect(lines).toHaveLength(4);
    expect(lines[0]).toBe("test: 3 passed, 0 failed, 0 not run, in 2 files");
    const [, seconds, starts] = /^test: this run: (\d+) seconds, (\d+) programs started$/.exec(lines[1] ?? "") ?? [];
    expect(Number(seconds)).toBeGreaterThanOrEqual(1);
    expect(Number(starts)).toBeGreaterThanOrEqual(STARTS);
    expect(lines[2]).toBe(`test: the shell's suite: ${SHELL_SUITE.seconds} seconds, ${SHELL_SUITE.starts === null ? "programs started not measured" : `${SHELL_SUITE.starts} programs started`}`);
    expect(lines[3]).toBe("test: the count is of every program started on the machine during the run, so it holds on a quiet machine only");
  });

  test("the time of the shell's suite is the one the released commit's own table states", () => {
    expect(fileAt(FINAL_BUILD, "tests/timing.tsv").split("\n")[0]).toContain(`(Wall ${SHELL_SUITE.seconds}s, `);
  });

  test("the count goes on where the numbers of processes begin again", () => {
    expect(startsBetween(4_000, 4_010)).toBe(10);
    expect(startsBetween(99_997, 99_998)).toBe(1);
    expect(startsBetween(99_998, 100)).toBe(1);
    expect(startsBetween(99_990, 109)).toBe(18);
  });

  test("programs are counted wherever they are started from, and the counter's own are not", async () => {
    const count = countingStarts(20);
    spawnSync("/bin/sh", ["-c", `(${MANY}) & wait`]);
    await Bun.sleep(300);
    expect(count()).toBeGreaterThanOrEqual(STARTS);
    // The numbers of each look's own program: nothing else was started before the second, and nine others before the third.
    const numbers = [500, 501, 511];
    const told = countingStarts(5, () => numbers.shift() ?? 512);
    while (numbers.length > 0) await Bun.sleep(1);
    expect(told()).toBe(9);
  });

  test("any other command is counted in the same way, in the folder it is started in", async () => {
    const folder = realpathSync(mkdtempSync(join(tmpdir(), "counted-")));
    const { status, stdout } = spawnSync(process.execPath, [join(ROOT, "tools/ts/test.ts"), "--count", "/bin/sh", "-c", `/bin/pwd; ${MANY}; exit 3`], { cwd: folder, encoding: "utf8" });
    const [said, counted = ""] = stdout.split("\n");
    expect([status, said]).toEqual([3, folder]);
    expect(Number(/^count: \d+ seconds, (\d+) programs started, ended with 3; the count is of every program started on the machine /.exec(counted)?.[1])).toBeGreaterThanOrEqual(STARTS);
    await expect(costOf([join(folder, "no-such-program")], folder)).rejects.toThrow("ENOENT");
  });
});
