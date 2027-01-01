// The record of differences: each place 3.0.0 is meant to differ from 2.16.0, why, and who approved it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** A record that is missing ends the test, and never reads as an empty one. */
const textOf = (path: string): string => readFileSync(join(ROOT, path), "utf8");

const RECORD = "rules/differences.md";

/** The rows of the record's table, without the line of column names and the line of dashes. */
function table(record: string): readonly (readonly string[])[] {
  const lines = record.split("\n").filter((line) => line.startsWith("|"));
  if (!/^\|[-|]+\|$/.test(lines[1] ?? "")) throw new Error("the record has no table");
  return lines.slice(2).map((line) => line.slice(1, -1).split(/(?<!\\)\|/).map((cell) => cell.trim()));
}

/** The criteria and requirements that may ask for a difference, by the requirements' own list. */
const MAY_ASK = /^(AC-4\.[12]|AC-5\.1|AC-15\.3|REQ-(14|20|22|23)|AC-(14|20|22|23)\.\d+)$/;

/** What is wrong with a reason: it is one of three, and the one that rests on the requirements names what asks. */
function reasonFault(reason: string): string | undefined {
  if (reason.startsWith("The new form forces it") || reason.startsWith("The principal approved it by name")) return undefined;
  const asks = /^This page asks for it \(([^)]+)\)/.exec(reason)?.[1]?.split(", ");
  if (asks === undefined) return "its reason is none of the three";
  return asks.some((one) => MAY_ASK.test(one)) ? undefined : "its reason names nothing that may ask for a difference";
}

describe("DIFFERENCES", () => {
  /** What is wrong with the record. */
  function recordFaults(record: string): readonly string[] {
    const found: string[] = [];
    const rows = table(record);
    if (!new RegExp(`^Differences: ${rows.length}$`, "m").test(record)) found.push(`it does not state Differences: ${rows.length}`);
    for (const [at, cells] of rows.entries()) {
      const [number = "", before = "", now = "", reason = "", approved = ""] = cells;
      if (number !== String(at + 1)) found.push(`${number}: stands where ${at + 1} belongs`);
      if (cells.length !== 5) found.push(`${number}: has ${cells.length} cells`);
      if (before === "") found.push(`${number}: says not what 2.16.0 does`);
      if (now === "") found.push(`${number}: says not what 3.0.0 does`);
      const fault = reasonFault(reason);
      if (fault !== undefined) found.push(`${number}: ${fault}`);
      if (!/^The principal, \S/.test(approved)) found.push(`${number}: says not who approved it`);
      if (reason.startsWith("The principal approved it by name") && !approved.includes("by name")) found.push(`${number}: its approval is not by name`);
    }
    return found;
  }

  test("the record states its count, and gives each difference a number, both behaviours, a reason it may have and an approval", () => {
    expect(table(textOf(RECORD)).length).toBeGreaterThan(0);
    expect(recordFaults(textOf(RECORD))).toEqual([]);
  });

  test("it finds each way an entry can be wrong", () => {
    const row = (...cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
    const record = (...rows: readonly string[]): string =>
      ["Differences: 2", "", "| # | 2.16.0 | 3.0.0 | Reason | Approved |", "|---|---|---|---|---|", ...rows, ""].join("\n");
    const first = row("1", "It asks.", "It refuses.", "This page asks for it (REQ-14, AC-16.3).", "The principal, with the design.");
    const faults = (...second: readonly string[]): readonly string[] => recordFaults(record(first, row(...second)));
    const forced = "The new form forces it.";
    const withDesign = "The principal, with the design.";

    expect(faults("2", "It waits.", "It goes on.", forced, withDesign)).toEqual([]);
    expect(faults("2", "It waits \\| it ends.", "It goes on.", "The principal approved it by name.", "The principal, by name.")).toEqual([]);

    expect(recordFaults(record(first))).toEqual(["it does not state Differences: 1"]);
    expect(faults("3", "It waits.", "It goes on.", forced, withDesign)).toEqual(["3: stands where 2 belongs"]);
    expect(faults("1", "It waits.", "It goes on.", forced, withDesign)).toEqual(["1: stands where 2 belongs"]);
    expect(faults("2", "", "It goes on.", forced, withDesign)).toEqual(["2: says not what 2.16.0 does"]);
    expect(faults("2", "It waits.", "", forced, withDesign)).toEqual(["2: says not what 3.0.0 does"]);
    expect(faults("2", "It waits.", "It goes on.", "It reads better.", withDesign)).toEqual(["2: its reason is none of the three"]);
    expect(faults("2", "It waits.", "It goes on.", "This page asks for it.", withDesign)).toEqual(["2: its reason is none of the three"]);
    expect(faults("2", "It waits.", "It goes on.", "This page asks for it (AC-16.3).", withDesign)).toEqual(["2: its reason names nothing that may ask for a difference"]);
    expect(faults("2", "It waits.", "It goes on.", forced, "")).toEqual(["2: says not who approved it"]);
    expect(faults("2", "It waits.", "It goes on.", "The principal approved it by name.", withDesign)).toEqual(["2: its approval is not by name"]);
    expect(faults("2", "It waits | it ends.", "It goes on.", forced, withDesign)).toContain("2: has 6 cells");
  });

  test("a record that is not there, or holds no table, fails the section and is not read as empty", () => {
    expect(() => textOf("rules/another-record.md")).toThrow("ENOENT");
    expect(() => table("Differences: 0\n")).toThrow("the record has no table");
  });
});
