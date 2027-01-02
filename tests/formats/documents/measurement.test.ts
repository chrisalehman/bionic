// The record of a measurement, read as whoever measured wrote it.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { measurementIn } from "../../../payload/ts/formats/documents/measurement.ts";

test("its five lines are given in their order, one that stands twice and one that says nothing among them, and no other line is", () => {
  const text = "# What was measured\n\ncriterion:  AC-1 \nhead: abc1234\r\ntarget:at most 3 s\n measured: 2 s\nmeasured:\nresults: reached\nresult: reached\nresult: met\n";
  expect(measurementIn(text)).toEqual([
    { name: "criterion", says: "AC-1" }, { name: "head", says: "abc1234" }, { name: "target", says: "at most 3 s" }, { name: "measured", says: "" }, { name: "result", says: "reached" }, { name: "result", says: "met" },
  ]);
  expect(measurementIn("nothing of it\n")).toEqual([]);
});
