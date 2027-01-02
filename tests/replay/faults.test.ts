// A known fault of 2.16.0 in what it decides is kept, so that no decision changes unseen. Each recorded call that shows one is listed in
// known-faults.tsv with the decision it got, and has to get that decision still.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { join } from "node:path";
import { rowsOf } from "../../tools/ts/record.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { instead, planted } from "../start/planted.ts";
import { command, recordingOf } from "./made.ts";
import { isRecorded, NOT_RUN, type Outcome, recorded, replay } from "./run.ts";

const FAULTS = rowsOf(join(ROOT, "tests/replay/known-faults.tsv"));
/** The listed calls that do not get their faulty decision, or get it in place of another one of the shell's. */
const mended = (outcomes: readonly Outcome[], rows: readonly (readonly string[])[]): readonly string[] => rows.flatMap(([test = "", n = "", , fault = "", decision = ""]) => {
  const found = outcomes.find((one) => one.test === test && String(one.n) === n);
  if (found === undefined || found.is === "not-carried") return [`${test} ${n}: is not replayed: ${fault}`];
  return found.is === "same" && found.before.decision === decision ? [] : [`${test} ${n}: ${found.now.decision} and not ${decision}: ${fault}`];
});

describe("FAULTS", () => {
  test("a known fault that is repaired in the program fails the call that shows it", async () => {
    // The lines a shell is given from a file are not looked into, whatever they do.
    const made = recordingOf([[command("bash < deploy.sh"), "nothing"]]);
    const line = (decision: string): readonly (readonly string[])[] => [["made.test.sh", "1", "", "the lines of a file are not read", decision]];
    expect(mended(await replay({ recordings: made }), line("none"))).toEqual([]);
    expect(mended(await replay({ recordings: made }), line("refused"))).toEqual(["made.test.sh 1: none and not refused: the lines of a file are not read"]);
    const repaired = planted({ "ts/domain/permissions/actions.ts": instead("return readsAFile && ", "return !readsAFile && ") });
    expect(mended(await replay({ recordings: made, plugin: repaired }), line("none"))).toEqual(["made.test.sh 1: refused and not none: the lines of a file are not read"]);
    expect(mended([], line("none"))).toEqual(["made.test.sh 1: is not replayed: the lines of a file are not read"]);
  }, 120_000);

  test("each listed call is listed once, with the record that keeps its fault, its fault and its decision", () => {
    expect(FAULTS.length).toBeGreaterThan(0);
    expect(new Set(FAULTS.map(([file, n]) => `${String(file)} ${String(n)}`)).size).toBe(FAULTS.length);
    expect(FAULTS.filter((row) => row.length !== 5 || row.some((cell) => cell === "") || !/^\d+$/.test(row[1] ?? "") || !["none", "asked", "refused"].includes(row[4] ?? ""))).toEqual([]);
  });

  test.skipIf(!isRecorded)(`every recorded call that shows a known fault gets the faulty decision${NOT_RUN}`, async () => {
    expect(mended(await recorded(), FAULTS)).toEqual([]);
  }, 1_800_000);
});
