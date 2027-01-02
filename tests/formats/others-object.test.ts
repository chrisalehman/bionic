// A change in a file that others write: the one member is changed and every other letter of the file stays.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { Json } from "../../payload/ts/core/text/json.ts";
import { othersObject, withMember, withOneMore } from "../../payload/ts/formats/others-object.ts";

/** Names that are numbers, one name twice, a number no program holds whole, letters written as codes, and brackets, commas and quotes in a text. */
const ODD = `{
    "zeta": 12345678901234567890,
    "10": 1.0,
  "9": [ 1,2,   {"b": null} ],
    "env": {"B": "\\u00e9\\/", "2": "x", "1": "} ], \\" : {"},

    "__proto__": {"theirs": 1e400},
    "twice": 1,
    "twice": {"at": "last"}
}`;
/** What is taken out of the text and what comes in its place, so that a test says no more than what is another one. */
const changed = (path: readonly string[], to: Json): string | null => withMember(ODD, path, to);

describe("a member is set", () => {
  test("in its place, where it is there", () => {
    expect(changed(["env", "2"], "y")).toBe(ODD.replace('"2": "x"', '"2": "y"'));
    expect(changed(["9"], true)).toBe(ODD.replace('[ 1,2,   {"b": null} ]', "true"));
    expect(changed(["twice", "at"], "x")).toBe(ODD.replace('"last"', '"x"'));
    expect(changed(["__proto__", "theirs"], false)).toBe(ODD.replace("1e400", "false"));
  });

  test("after the last, laid out as the first is, where it is not there", () => {
    expect(changed(["new"], "n")).toBe(ODD.replace('{"at": "last"}', '{"at": "last"},\n    "new": "n"'));
    expect(changed(["env", "N"], "n")).toBe(ODD.replace('"} ], \\" : {"', '"} ], \\" : {", "N": "n"'));
    expect(changed(["new", "of", "two"], true)).toBe(ODD.replace('{"at": "last"}', '{"at": "last"},\n    "new": {\n      "of": {\n        "two": true\n      }\n    }'));
  });

  test("in an empty object, and the file reads as one that was written whole", () => {
    const first = withMember("{}\n", ["permissions", "defaultMode"], "auto");
    expect(first).toBe('{\n  "permissions": {\n    "defaultMode": "auto"\n  }\n}\n');
    expect(withMember('{\n  "env": { }\n}\n', ["env", "A"], "1")).toBe('{\n  "env": {\n    "A": "1"\n  }\n}\n');
  });
});

describe("a member is taken out", () => {
  test("with what parts it from the next, wherever it stands, and as often as it is there", () => {
    expect(changed(["zeta"], null)).toBe(ODD.replace('"zeta": 12345678901234567890,\n    ', ""));
    expect(changed(["9"], null)).toBe(ODD.replace(',\n  "9": [ 1,2,   {"b": null} ]', ""));
    expect(changed(["twice"], null)).toBe(ODD.replace(',\n    "twice": 1,\n    "twice": {"at": "last"}', ""));
    expect(changed(["twice", "at"], null)).toBe(ODD.replace('{"at": "last"}', "{}"));
  });
  test("and nothing is changed where it is not there", () => {
    for (const path of [["none"], ["none", "below"], ["env", "b"]]) expect([path, changed(path, null)]).toEqual([path, ODD]);
  });
});

test("one more comes to the end of a list, which is made where none is, and one that stands by itself stays its first", () => {
  expect(withOneMore(ODD, ["9"], "n")).toBe(ODD.replace('{"b": null} ]', '{"b": null}, "n" ]'));
  expect(withOneMore('{"a": []}', ["a"], 1)).toBe('{"a": [\n  1\n]}');
  expect(withOneMore('{\n  "a": {"b": 1.0}\n}', ["a"], { c: 2 })).toBe('{\n  "a": [{"b": 1.0}, {\n    "c": 2\n  }]\n}');
  expect(withOneMore("{}\n", ["a", "b"], 1)).toBe('{\n  "a": {\n    "b": [\n      1\n    ]\n  }\n}\n');
});

test("no place is made in what is no object, and a text that holds no object holds nothing", () => {
  for (const path of [["zeta", "a"], ["9", "a"], ["env", "B", "a"]]) expect([path, changed(path, "x"), withOneMore(ODD, path, "x")]).toEqual([path, null, null]);
  expect(othersObject(ODD)).toMatchObject({ "env": { "2": "x" }, "twice": { at: "last" } });
  for (const text of ["", "[]", "null", "7", '{"a": 1,}', '{"a": 1', "// said\n{}", "{} {}"]) expect([text, othersObject(text)]).toEqual([text, null]);
});

test("whatever is set, a reader finds it and every other member as it was", () => {
  const before = othersObject(ODD);
  for (const layout of [ODD, JSON.stringify(before), JSON.stringify(before, null, "\t"), ODD.replaceAll("\n", "\r\n")]) {
    for (const [path, to] of [[["env", "1"], "é\n\"{"], [["new", "one"], ["a", { b: 1 }]], [["10"], { a: "x" }]] as const) {
      const [was, now] = [othersObject(layout), othersObject(withMember(layout, path, to) ?? "")];
      const [top, below] = path;
      const held = below === undefined ? to : { ...(top === "env" ? { "B": "é/", "2": "x" } : {}), [below]: to };
      expect(now).toEqual({ ...was, [top]: held });
    }
  }
});
