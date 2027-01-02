// What the runner's log of a full test run names as failed, read from the lines the runner writes.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { failuresIn } from "../../../payload/ts/formats/documents/test-run-log.ts";

const log = (...lines: readonly string[]): string => `${lines.join("\n")}\n`;
const BEGIN = "head=0123abc dirty=0";
const count = (failed: number): string => `Gating: 3 passed, ${String(failed)} failed`;

describe("the failures in a log of the runner's", () => {
  test("are the files below its count, each once and without what is said of it", () => {
    expect(failuresIn(log(BEGIN, "a.test.sh", "  FAIL: one", count(2), "Failed:", "    - a.test.sh", "    - b.test.sh (never run)", "    - a.test.sh", "", "    - no-name-of-the-list"))).toEqual({ counted: 2, names: ["a.test.sh", "b.test.sh"] });
  });
  test("are none where nothing failed, and not counted where the run was cut off", () => {
    expect(failuresIn(log(BEGIN, count(0)))).toEqual({ counted: 0, names: [] });
    expect(failuresIn(log(BEGIN, "a.test.sh", "Failed:", "    - a.test.sh"))).toEqual({ counted: null, names: [] });
    expect(failuresIn("")).toEqual({ counted: null, names: [] });
  });
  test("are those of the last run of two in one log, also where that one was cut off", () => {
    const first = [BEGIN, count(1), "Failed:", "    - a.test.sh"];
    expect(failuresIn(log(...first, BEGIN, count(1), "Failed:", "    - b.test.sh"))).toEqual({ counted: 1, names: ["b.test.sh"] });
    expect(failuresIn(log(...first, "head=none dirty=none", "a.test.sh"))).toEqual({ counted: null, names: [] });
  });
  test("are those of the last count where a test ran the runner itself", () => {
    expect(failuresIn(log(BEGIN, count(1), "Failed:", "    - of-the-test.test.sh", "ok", count(1), "Failed:", "    - b.test.sh"))).toEqual({ counted: 1, names: ["b.test.sh"] });
  });
});
