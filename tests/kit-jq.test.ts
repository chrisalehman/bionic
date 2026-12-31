// The kit's jq, held to the jq of this Mac: the same text goes through both, and what is printed and the status are compared.
import "./preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import {
  equal, fromJson, get, items, join, type Json, JqError, keys, kindOf, length, maybe, object, or, order, perLine, rawText, toJson, truthy, tsv, values,
} from "../payload/ts/kit/jq.ts";
import { lines } from "../payload/ts/kit/text.ts";
import { BAD, type Cases, crossed, held, real, some, TEXTS } from "./real.ts";

setDefaultTimeout(180_000);

/** What jq prints for each text, then its status, beside the same filter over the kit. */
function eachJq(texts: readonly string[], words: string, kit: (v: Json, print: (text: string) => void) => void): void {
  const cases = texts.map((text) => [text]);
  held(cases, real(cases, `printf '%s' "$1" | jq ${words}; printf ';%s' $?`, { locale: "en_US.UTF-8" }), (text = "") => {
    let out = "";
    let rc = 0;
    try {
      for (const v of values(text)) {
        // A fault of the filter ends the work on one value; a fault of the text ends the whole.
        try {
          kit(v, (text) => { out += `${text}\n`; });
        } catch (error) {
          if (!(error instanceof JqError)) throw error;
          rc = 5;
        }
      }
    } catch (error) {
      if (!(error instanceof JqError)) throw error;
      rc = 5;
    }
    return `${out};${rc}`;
  });
}
const compact = (v: Json, print: (text: string) => void): void => { print(toJson(v)); };
/** The answer of a filter that is one value, or none. */
const one = (filter: (v: Json) => Json | undefined) => (v: Json, print: (text: string) => void): void => { const found = filter(v); if (found !== undefined) print(toJson(found)); };

const NUMBERS = [
  "0", "1", "-1", "1.0", "1.10", "1e2", "1E+2", "1e+02", "12e3", "1.5e3", "15e-1", "100000000000000000000000", "1.0e-5", "1e-5", "1e-7", "0.00001", "0.000001", "0.0000001", "0.00000012", "-0", "-0.0", "0.0", "0e5", "0e-3", "0.10", "3.14159265358979323846",
  "1e1000", "-1e1000", "1e-400", "00", "01", "-01.50", ".5", "1.", "+1", "nan", "NaN", "-nan", "Infinity", "-Infinity", "inf", "1e15", "1e16", "1e17", "1e18", "123456789012345678", "12345678901234567890", "1700000000", "1700000000.123", "9007199254740993", "0.1", "1e", "1e+", ".", "-", "+", "--1", "1.2.3", "0x1f", "1_0", "1e1.5", "infinit",
];
const VALUES = [
  "null", "true", "false", "0", "1", "-5.5", "1.0", "2", "10", '""', '"a"', '"b"', '"ab"', '"é"', '"😀"', '"￿"', '"Z"', '"_"', "[]", "{}", "[1]", "[1,2]", "[null]", "[[]]", '["a",1]', '{"a":1}', '{"a":2}', '{"b":1}', '{"b":1,"a":2}', '{"a":2,"b":1}', '{"a":null}', '{"a":false,"B":0}', '{"a":{"b":[1,{"c":"d"}]}}', "nan",
];

describe("READING", () => {
  test("numbers as they stand", () => {
    eachJq(NUMBERS, "-c .", compact);
    eachJq(NUMBERS, "-c '[.,{a:.}]'", (v, print) => { print(toJson([v, object([["a", v]])])); });
    eachJq(NUMBERS, "-r .", (v, print) => { print(rawText(v)); });
  });
  test("numbers a filter made", () => {
    const number = (v: Json): number => (typeof v === "number" ? v : typeof v === "object" && v !== null && "value" in v ? Number(v.value) : NaN);
    eachJq(NUMBERS, "-c '. * 3 / 4, -. , . + 0'", (v, print) => { for (const n of [number(v) * 3 / 4, -number(v), number(v) + 0]) print(toJson(n)); });
  });
  test("strings: escapes, halves of a pair, control characters, and bytes that are no character", () => {
    const inside = [
      ...TEXTS, "\\ud83d", "\\ude00", "\\ud83d\\ude00", "\\ud83dx", "\\ud83d\\u0041", "\\uD83D\\uDE00!", "\\u0000a", "\\u001f\\u007f\\u0080\\u2028é</>\\/\\b\\f\\n\\r\\t\\\"\\\\", "\\x", "\\u12", "\\uzzzz", "\\", "\\'", "\x7f", "\x80", "a\tb", "&'",
      "\udce2\udc82", "\udce2\udc82x", "\udce2x", "\udce2xy", "\udcf0\udc9f\udc98", "\udcf0\udc9f\udc98abcd", "\udce0\udc80\udc80", "\udced\udca0\udc80", "\udcc3é", "\udcf5\udc80", "\udcc0\udc80", `é${BAD}é`, "\udcf4\udc90\udc80\udc80", "\udcc3\\n",
    ];
    eachJq(inside.map((v) => `"${v}"`), "-c .", compact);
    eachJq(inside.map((v) => `"${v}"`), "-r .", (v, print) => { print(rawText(v)); });
    eachJq(inside.map((v) => `{"${v}":["${v}"]}`), "-c .", compact);
  });
  test("one value behind another, and faults in the text", () => {
    eachJq([
      "", " ", "\n", "1 2", "1,2", "[1,]", "[,1]", '{"a":1,}', "{a:1}", '{"a"}', '{"a":}', '{"a" 1}', "{1:2}", '{"a":1 "b":2}', "[1 2]", "true false null", "tru", "truex", "nul", "nulls", "fals", '[1]{"a":1}"x"3', "1 x", '{"a":1} {"b"', "// c", "[1]]", "]", "}", "[}", "{]", '{"a":1]', "[1}", "# c", '"a"1', '1"a"', "nulltrue",
      "1true", "1-2", "1[2]", "1{}", "[1[2]]", "[1][2]", '"a"[1]', "1]", "1:2", ":", ",", '"a":1', "'a'", '"abc', '"a" "b', "[", "[1", '{"a":1', "\ufeff1", "\ufeff[1]", " [ 1 , 2 ] ", '{ "a" : [ ] }', '{"a":1,"a":2,"b":3,"a":4}', "\r\n1\t", "[[[[[[1]]]]]]", "1\n\n2\n", BAD, `1 ${BAD}`, "\v1", "\f", "\u00a01", '{"a":1}}', '{"a":1}\n{"a":2}\n{"a":', "[1],[2]", '{"a":"b","c"}', '{"a":{"b":1},"c":[{}]}',
    ], "-c .", compact);
  });
  test("JSON made by chance, whole and with one mark taken out", () => {
    const make = (pick: <T>(from: readonly T[]) => T, below: (n: number) => number, depth: number): string => {
      const kind = below(depth > 3 ? 4 : 8);
      const blank = pick(["", "", " ", "\n "]);
      if (kind < 4) return blank + pick(["null", "true", "1", "2.50", '"x"', '"é\\n"', '"\\u00e9"', "-3", '""', "1e3"]) + blank;
      const many = Array.from({ length: below(4) }, () => make(pick, below, depth + 1));
      return kind < 6 ? `[${many.join(",")}]` : `{${many.map((v) => `${pick(['"a"', '"b"', '"é"', '"c d"'])}${blank}:${v}`).join(",")}}`;
    };
    const texts = some(5, 500, (pick, below) => { const text = make(pick, below, 0); const at = below(text.length); return [below(3) === 0 ? text.slice(0, at) + text.slice(at + 1) : text]; }).flat();
    eachJq(texts, "-c .", compact);
    eachJq(texts, ".", (v, print) => { print(toJson(v, { indent: true })); });
    eachJq(texts, "-S .", (v, print) => { print(toJson(v, { indent: true, sorted: true })); });
    eachJq(texts, "-cS .", (v, print) => { print(toJson(v, { sorted: true })); });
  });
  test("fromjson takes one value", () => {
    const texts = ["1 2", "", " ", "[1", "nan", "1.0", '{"a":1}x', '"\\ud83d"', "01", "null", '{"a":[1,2]}', " 3 ", "a", '"b"', "[1,2]"];
    eachJq(texts.map((v) => JSON.stringify(v)), "-c fromjson", one((v) => fromJson(rawText(v))));
  });
  test("a filter over each line that is JSON", () => {
    const cases: Cases = [
      ['{"type":"user","n":1}\nnot json\n{"type":"user","n":[1,2]}\n\n5\n{"type":"x","n":3}\n{"type":"user","n":1.0}'], [""], ["\n\n"], ['"half'], [`{"type":"user","n":"${BAD}"}\n{"type":"user"}`], ['{"type":"user","n":1} {"type":"user","n":2}\n{"type":"user","n":"a\\nb"}'],
    ];
    held(cases, real(cases, `printf '%s' "$1" | jq -crR 'fromjson? | select(.type == "user") | "row", .n'`, { locale: "en_US.UTF-8" }), (text = "") => perLine(lines(text), (v, print) => {
      if (get(v, "type") !== "user") return;
      print("row");
      print(rawText(get(v, "n")));
    }));
    expect(() => perLine(["1"], () => { throw new TypeError("a fault of the program"); })).toThrow("a fault of the program");
  });
});

describe("ASKING", () => {
  test("what a value holds", () => {
    eachJq(VALUES, "-c .a", one((v) => get(v, "a")));
    eachJq(VALUES, "-c '.a?'", one((v) => maybe(v, "a")));
    eachJq(VALUES, "-c '.a?.b?'", one((v) => maybe(maybe(v, "a"), "b")));
    eachJq(VALUES, "-c '.a? // \"none\"'", one((v) => or(maybe(v, "a"), "none")));
    eachJq(VALUES, "-c '. // 7'", one((v) => or(v, 7)));
    eachJq(VALUES, "-c 'if . then \"yes\" else \"no\" end'", one((v) => (truthy(v) ? "yes" : "no")));
    eachJq(VALUES, "-c 'select(.)'", one((v) => (truthy(v) ? v : undefined)));
    eachJq(VALUES, "-c type", one(kindOf));
    eachJq(VALUES, "-c '.[]'", (v, print) => { for (const each of items(v)) print(toJson(each)); });
    eachJq(VALUES, "-c length", one(length));
    eachJq([...VALUES.filter((v) => !v.startsWith("[")), '{"é":1,"z":2,"Z":3,"😀":4,"￿":5,"":6}'], "-c keys", one(keys));
    expect([truthy(undefined), or(undefined, 1), maybe(undefined, "a")]).toEqual([false, 1, undefined]);
    expect(() => keys([1])).toThrow("the kit does not hold");
  });
  test("== and the order of values", () => {
    const pairs = crossed([...VALUES, "1.00", "100000000000000000000", "100000000000000000001", "1e20", "0.1", "0.10000000000000000001", "-0"], ["[%]"]).flatMap(([a]) => [...VALUES, "1.00", "100000000000000000000", "100000000000000000001", "1e20", "0.1", "-0"].map((b) => `[${a},${b}]`));
    eachJq(pairs, "-c '[.[0] == .[1], .[0] < .[1], .[0] > .[1], .[0] <= .[1]]'", one((v) => {
      const [a = null, b = null] = items(v);
      return [equal(a, b), order(a, b) < 0, order(a, b) > 0, order(a, b) <= 0];
    }));
    eachJq([`[${VALUES.filter((v) => v !== "nan").toReversed().join(",")}]`, "[3,1,2]"], "-c sort", one((v) => [...items(v)].sort(order)));
  });
});

describe("PRINTING", () => {
  test("join", () => {
    const lists = ["[]", "[null]", '["a","b"]', '[1,null,"a",true,1.0,2.50]', '["a",[1]]', '[{"a":1}]', '["é","\\n"]', '[""]', "[false]", "[[]]", '[null,{"a":1}]'];
    eachJq(lists, "-c 'join(\", \")'", one((v) => join(items(v), ", ")));
    eachJq(lists, "-r 'join(\"\")'", (v, print) => { print(join(items(v), "")); });
  });
  test("@tsv", () => {
    eachJq(["[]", '[1.10,null,true,"a\\tb\\\\c\\nd\\re"]', "[[1]]", '[{"a":1}]', '["é","","\\u0000"]', "[1e2,1e17,false]", '["\\\\t"]'], "-r @tsv", (v, print) => { print(tsv(items(v))); });
  });
  test("a text of a program is printed as jq prints an --arg", () => {
    const cases = TEXTS.filter((v) => !v.startsWith("-")).map((v) => [v]);
    held(cases, real(cases, `jq -nc --arg v "$1" '$v, {($v): [$v]}'; jq -nr --arg v "$1" '$v'`, { locale: "en_US.UTF-8" }), (v = "") => `${toJson(v)}\n${toJson(object([[v, [v]]]))}\n${rawText(v)}\n`);
  });
});
