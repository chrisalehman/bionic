// The evidence of test runs, held to what a pass may rest on: the tool call that joins its two entries, a state of the worktree that
// was read, and a report that says one thing. What holds for every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { ToolCallId } from "../../../payload/ts/core/ids.ts";
import { type TestRunEntry, testRuns } from "../../../payload/ts/formats/records/test-runs.ts";
import { lostAt, sampleOf, withHead, withMember } from "./changed.ts";

const { entries, without } = sampleOf(testRuns);
const indexed = entries.map((whole, index) => ({ whole, index, entry: whole.entry }));
const reported = indexed.flatMap(({ whole, index, entry }) => (entry.kind === "test-run-reported" ? [{ whole, index, entry }] : []));
const intended = indexed.flatMap(({ whole, index, entry }) => (entry.kind === "test-run-intended" ? [{ whole, index, entry }] : []));

describe("TEST-RUN", () => {
  test("every entry says which tool call it is of, because nothing else joins a report to its intent", () => {
    expectTypeOf<TestRunEntry["call"]>().toEqualTypeOf<ToolCallId>();
    expect(reported.map(({ whole, index }) => intended.filter((one) => one.whole.call === whole.call && one.index < index).length)).toEqual([1, 1]);
    for (const { whole, index } of indexed) {
      for (const none of [undefined, null, ""]) expect(without(index, withHead("call", none))).toEqual(lostAt(index, whole, "call"));
      expect(without(index, withHead("call", "toolu_2")).damaged).toEqual([]);
    }
  });

  test("a run that was intended and not reported stands alone, and reads as no pass", () => {
    expect(intended.filter(({ whole }) => !reported.some((one) => one.whole.call === whole.call)).map(({ whole }) => String(whole.call))).toEqual(["toolu_01Sample0052"]);
  });

  test("a report is that the run passed, or that it failed with its exit line, and no mixture of the two", () => {
    expect(reported.map(({ entry }) => entry.report)).toEqual([{ as: "passed" }, { as: "failed", exitLine: "Exit code 1" }]);
    for (const { whole, index } of reported) {
      const at = (report: unknown): unknown => without(index, withMember("report", report));
      expect(at({ as: "passed", exitLine: "Exit code 1" })).toEqual(lostAt(index, whole, "entry.report.?"));
      expect(at({ as: "passed", exitLine: null })).toEqual(lostAt(index, whole, "entry.report.?"));
      for (const none of [undefined, null]) expect(at({ as: "failed", exitLine: none })).toEqual(lostAt(index, whole, "entry.report.exitLine"));
      for (const none of [undefined, null, "", "unknown"]) expect(at({ as: none })).toEqual(lostAt(index, whole, "entry.report.as"));
      expect(at({ as: "failed", exitLine: "Exit code 2" })).toMatchObject({ damaged: [] });
    }
  });
});

describe("WORKTREE-STATE", () => {
  /** Whether an entry says the worktree held no uncommitted change. */
  const saysClean = ({ entry }: TestRunEntry): boolean => entry.state?.clean === true;

  test("the samples hold a state that was read and one that was not, before a run and after one, and the unread one is never clean", () => {
    expect([intended, reported].map((some) => some.map(({ entry }) => entry.state?.clean ?? null))).toEqual([[true, false, null], [true, null]]);
    expect(entries.filter(saysClean).map(({ entry }) => entry.state?.commit.length)).toEqual([40, 40]);
    // The compiler lets nobody take an unread state for a state.
    expectTypeOf<null>().toExtend<TestRunEntry["entry"]["state"]>();
  });

  test("a state that is half said is a damaged line: neither clean nor a commit is ever filled in", () => {
    for (const { whole, index, entry } of indexed) {
      const commit = "e5".repeat(20);
      const at = (state: unknown): unknown => without(index, withMember("state", state));
      expect(at(undefined)).toEqual(lostAt(index, whole, "entry.state"));
      for (const none of [undefined, null, "", 1]) expect(at({ commit, clean: none })).toEqual(lostAt(index, whole, "entry.state.clean"));
      for (const none of [undefined, null, ""]) expect(at({ commit: none, clean: true })).toEqual(lostAt(index, whole, "entry.state.commit"));
      expect(at({ commit, clean: entry.state?.clean !== true })).toMatchObject({ damaged: [] });
    }
  });
});
