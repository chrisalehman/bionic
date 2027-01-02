// The record of cut tests and the logs it names, read as whoever cut them wrote it.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { type CutWords, cutTestsIn, failsUnder } from "../../../payload/ts/formats/documents/cut-tests.ts";

const NONE: Omit<CutWords, "line" | "is"> = { test: null, planted: null, caughtBy: null, goneWith: null, log: null };
const only = (line: string): CutWords | undefined => cutTestsIn(line)[0];
const [ONE, TWO] = [{ file: "tests/a.test.sh", title: "ONE" }, { file: "b.test.ts", title: "TWO of them" }];

describe("CUT-TESTS", () => {
  test("a cut names its test, what was planted, the test that fails on it now and the log of that", () => {
    expect(only("cut: tests/a.test.sh § ONE · fault: the lock is gone · caught-by: b.test.ts § §TWO of them · red: record/w/red.log")).toEqual(
      { ...NONE, line: 1, is: "cut", test: ONE, planted: "the lock is gone", caughtBy: TWO, log: "record/w/red.log" });
  });
  test("or the code it went with, and of the two the one that stands first says which", () => {
    expect(only("cut: tests/a.test.sh § ONE · gone-with: lib/a.sh:lock")).toEqual({ ...NONE, line: 1, is: "cut", test: ONE, goneWith: "lib/a.sh:lock" });
    expect(only("cut: tests/a.test.sh § ONE · gone-with: lib/a.sh · fault: none")).toEqual({ ...NONE, line: 1, is: "cut", test: ONE, goneWith: "lib/a.sh · fault: none" });
    expect(only("cut: tests/a.test.sh § ONE · fault: a · gone-with: b")).toEqual({ ...NONE, line: 1, is: "cut", test: ONE, planted: "a · gone-with: b" });
  });
  test("one written anew names its own test alone", () => {
    expect(only("rewrite:\ttests/a.test.sh § ONE · fault: a · caught-by: b · red: r.log ")).toEqual({ ...NONE, line: 1, is: "rewrite", test: ONE, planted: "a · caught-by: b", log: "r.log" });
  });
  test("a part that is not there is null, and a line that names a test file and says nothing of it is given with its place", () => {
    expect(cutTestsIn("# Cut\n\nSome prose.\ncut: all of it\nrewrite: a § b\nsee tests/a.test.sh\n")).toEqual([
      { ...NONE, line: 4, is: "cut" }, { ...NONE, line: 5, is: "rewrite", test: { file: "a", title: "b" } }, { ...NONE, line: 6, is: "other" },
    ]);
  });
});

describe("FAILS-UNDER", () => {
  const LOG = "── ONE\nPASS: a\n── §TWO (setup)\nFAIL: b\n── THREE\n FAIL: no\n";
  test("a failure counts under the title it stands below, and under no other", () => {
    expect(["ONE", "TWO", "§TWO", "THREE", "TWO (setup)", "FOUR"].map((title) => failsUnder(title, LOG))).toEqual([false, true, true, false, false, false]);
  });
});
