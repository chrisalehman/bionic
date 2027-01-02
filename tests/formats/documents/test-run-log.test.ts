// What the runner's log of a full test run names as failed, read from the lines the runner writes.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { type FailuresInALog, failuresIn } from "../../../payload/ts/formats/documents/test-run-log.ts";

const log = (...lines: readonly string[]): string => `${lines.join("\n")}\n`;
const BEGIN = "head=0123abc dirty=0";
/** What a log gives whose last run began on a clean worktree at that commit. */
const atBegin = (found: Pick<FailuresInALog, "counted" | "names">): FailuresInALog => ({ commit: "0123abc", uncommitted: false, ...found });
const count = (failed: number): string => `Gating: 3 passed, ${String(failed)} failed`;

describe("the failures in a log of the runner's", () => {
  test("are the files below its count, each once and without what is said of it", () => {
    expect(failuresIn(log(BEGIN, "a.test.sh", "  FAIL: one", count(2), "Failed:", "    - a.test.sh", "    - b.test.sh (never run)", "    - a.test.sh", "", "    - no-name-of-the-list"))).toEqual(atBegin({ counted: 2, names: ["a.test.sh", "b.test.sh"] }));
  });
  test("are none where nothing failed, and not counted where the run was cut off", () => {
    expect(failuresIn(log(BEGIN, count(0)))).toEqual(atBegin({ counted: 0, names: [] }));
    expect(failuresIn(log(BEGIN, "a.test.sh", "Failed:", "    - a.test.sh"))).toEqual(atBegin({ counted: null, names: [] }));
    expect(failuresIn("")).toEqual({ commit: null, uncommitted: false, counted: null, names: [] });
  });
  test("are those of the last run of two in one log, also where that one was cut off", () => {
    const first = [BEGIN, count(1), "Failed:", "    - a.test.sh"];
    expect(failuresIn(log(...first, BEGIN, count(1), "Failed:", "    - b.test.sh"))).toEqual(atBegin({ counted: 1, names: ["b.test.sh"] }));
    expect(failuresIn(log(...first, "head=none dirty=none", "a.test.sh"))).toEqual({ commit: null, uncommitted: false, counted: null, names: [] });
  });
  test("are those of the last count where a test ran the runner itself", () => {
    expect(failuresIn(log(BEGIN, count(1), "Failed:", "    - of-the-test.test.sh", "ok", count(1), "Failed:", "    - b.test.sh"))).toEqual(atBegin({ counted: 1, names: ["b.test.sh"] }));
  });
  test("come with the commit and the state of the worktree its last run began at", () => {
    expect(failuresIn(log(BEGIN, count(0), "head=4567def dirty=2", count(0)))).toEqual({ commit: "4567def", uncommitted: true, counted: 0, names: [] });
    expect(failuresIn(log(count(0), "a line that says head=4567def dirty=2"))).toEqual({ commit: null, uncommitted: false, counted: 0, names: [] });
  });
});
