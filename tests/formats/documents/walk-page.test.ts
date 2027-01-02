// The record of a walk, read as whoever walked wrote it.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { walkIn } from "../../../payload/ts/formats/documents/walk-page.ts";

const SHA = "1".repeat(40);
const PAGE = ["# A walk", "", `head: ${SHA} the third`, "", "| AC | seen | verdict |", "| --- | --- | --- |", "| AC-1 | filled | CONFIRMED |", "| AC-2 | leaks | REFUTED — at the rim |", "", "verdict:  CONFIRMED — one leak ", ""].join("\n");

describe("WALK-PAGE", () => {
  test("it gives the commit, each row with what it says, and the line of the whole walk", () => {
    expect(walkIn(PAGE)).toEqual({
      commit: SHA, tables: 1, rows: [{ criterion: "AC-1", result: "CONFIRMED" }, { criterion: "AC-2", result: "REFUTED — at the rim" }], wholes: ["CONFIRMED — one leak"],
    });
  });
  test("of a walk done again the last table has the rows, and every line of a whole walk is given", () => {
    const again = `${PAGE}\nhead: abc1234\n| verdict | AC |\n| --- | --- |\n| waived | AC-2 |\nverdict: refuted\n`;
    expect(walkIn(again)).toEqual({ commit: "abc1234", tables: 2, rows: [{ criterion: "AC-2", result: "waived" }], wholes: ["CONFIRMED — one leak", "refuted"] });
  });
  test("a row without its criterion or its result stays, and so does a criterion that stands twice", () => {
    expect(walkIn("| AC | verdict |\n| --- | --- |\n| | confirmed |\n| AC-1 | |\n| AC-1 | confirmed |\n").rows).toEqual([
      { criterion: "", result: "" }, { criterion: "AC-1", result: "" }, { criterion: "AC-1", result: "confirmed" },
    ]);
  });
  test("a table without one of the two columns is none, and what stands in a block of code is not said", () => {
    expect(walkIn("| AC | says |\n| --- | --- |\n| AC-1 | confirmed |\n")).toEqual({ commit: null, tables: 0, rows: [], wholes: [] });
    expect(walkIn(`\`\`\`\n${PAGE}\n\`\`\`\n`)).toEqual({ commit: null, tables: 0, rows: [], wholes: [] });
    expect(walkIn(" verdict: confirmed\nhead:abc1234\nverdict:\n")).toEqual({ commit: null, tables: 0, rows: [], wholes: [""] });
  });
});
