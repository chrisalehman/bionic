// What a person writes by hand in a line: the label it begins with, a place of a form nobody filled in, and words that are one path.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { withoutMark } from "../../../payload/ts/core/text/marks.ts";
import { isPath, isPlaceholder, labelledLine } from "../../../payload/ts/formats/documents/written-words.ts";

describe("LINE", () => {
  test("a label begins its line or an item of a list, whatever marks the item", () => {
    const reuse = { label: "reuse", words: "searched 'dig' in src" };
    for (const mark of ["", "  ", "- ", "* ", "+ ", "1. ", "12) ", "\t- \t"]) expect([mark, labelledLine(`${mark}Reuse: searched 'dig' in src \t`)]).toEqual([mark, reuse]);
  });
  test("a label is of letters, blanks and dashes, in small letters, and its words may hold a colon or be none", () => {
    expect(labelledLine("Lands-By : a: b")).toEqual({ label: "lands-by", words: "a: b" });
    expect(labelledLine("Done marker:")).toEqual({ label: "done marker", words: "" });
  });
  test("a line that begins with none has none: a label in a sentence, after a second mark, or after a figure", () => {
    for (const text of ["", "It says, reuse: dig", "(reuse: dig)", "- - reuse: dig", "1.reuse: dig", "-reuse: dig", "2 reuse: dig", ": dig"]) expect([text, labelledLine(text)]).toEqual([text, null]);
  });
  test("one mark is taken from an item, and none from a line that is no item", () => {
    expect(["- a", " 3) a", "- - a", "-a", "a - b"].map(withoutMark)).toEqual(["a", "a", "- a", "-a", "a - b"]);
  });
});

describe("WORDS", () => {
  test("a place nobody filled in stands between two marks, with words or without", () => {
    expect(["<site>", "src/<name>.ts", "<>", "<two words>"].map(isPlaceholder)).toEqual([true, true, true, true]);
    expect(["src/a.ts", "a < b", "b > a", "> a <"].map(isPlaceholder)).toEqual([false, false, false, false]);
  });
  test("one path holds no blank and no such place", () => {
    expect(["src/a.ts", "README", "*.ts", "-"].map(isPath)).toEqual([true, true, true, true]);
    expect(["the page", "a\tb", "src/<name>.ts"].map(isPath)).toEqual([false, false, false]);
  });
});
