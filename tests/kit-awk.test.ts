// The kit's awk, held to the awk of this Mac: the same line goes through both, in three locales, and the bytes are compared.
import "./preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import {
  awkBy, awkChar, awkEqual, awkIndex, awkLess, awkLower, AwkMap, awkMatch, awkNumber, awkSplit, awkSubstr, awkText, awkUpper, awkVar, fields, setField, SUBSEP,
} from "../payload/ts/kit/awk.ts";
import { asTool } from "../payload/ts/kit/codes.ts";
import { awkEre, gsub, sub, test as fits } from "../payload/ts/kit/pattern.ts";
import { bytes, C, compare, lines as linesOf, type Locale } from "../payload/ts/kit/text.ts";
import { BAD, type Cases, crossed, eachTool, real, some, stopping, TEXTS } from "./real.ts";

setDefaultTimeout(180_000);

/** A text of the environment reaches awk as it stands, which one given with -v does not. */
const awk = (program: string, options = ""): string => `a="$1" b="$2" c="$3" awk ${options} 'BEGIN { a = ENVIRON["a"]; b = ENVIRON["b"]; c = ENVIRON["c"]; ${program} }'`;
/** Holds the kit to awk, its status too, where awk may stop: at a byte that is no character in a UTF-8 locale, and at an expression it refuses. */
function eachAwk(cases: Cases, body: string, kit: (loc: Locale, ...fields: string[]) => string): void {
  eachTool(cases, `${body}; printf ' %s' $?`, (loc, ...fields) => {
    const { out, rc } = asTool((print) => { print(kit(loc, ...fields)); });
    return `${out} ${rc}`;
  });
}

describe("FIELDS", () => {
  const lines: Cases = [
    ...some(3, 120, (pick, below) => [Array.from({ length: below(12) }, () => pick(["a", "bc", "é", " ", " ", "\t", "|", "|", ":", "::", ", ", ",", "x", "1", "€"])).join("")]),
    [""], [" "], ["  a  b  "], ["|a|b|"], ["||"], ["a"], ["::a::"], ["xax"], [`a|${BAD} b`], [`${BAD}`], [`xx${BAD}:é::`],
  ];
  const shown = (cells: { readonly n: number; get(i: number): string }): string => `${cells.n}${Array.from({ length: cells.n + 1 }, (_, i) => `<${cells.get(i + 1)}>`).join("")}`;
  const show = "printf \"%d\", NF; for (i = 1; i <= NF + 1; i++) printf \"<%s>\", $i";
  test("$1 to $NF, for each kind of separator", () => {
    eachTool(lines, `printf '%s\\n' "$1" | awk '{ ${show} }'`, (_, line) => shown(fields(line ?? "")));
    for (const sep of ["|", ":", ",", "x", "\t"]) eachTool(lines, `printf '%s\\n' "$1" | awk -F'${sep}' '{ ${show} }'`, (_, line) => shown(fields(line ?? "", sep)));
    for (const sep of ["::", ", ", "é", "[|:]", " *\\| *", "x+", "[ \\t]+", "x*", "(a|:)", "\\|", "\\\\|", "a\\\\|", "[^a]"]) {
      const read = awkVar(sep);
      eachAwk(lines, `printf '%s\\n' "$1" | awk -F'${sep}' '{ ${show} }'`, (loc, line) => shown(fields(line ?? "", bytes(read) === 1 ? read : awkEre(loc, read))));
    }
    for (const sep of ["::", "é"]) expect(() => fields("a", sep)).toThrow("was given as a text");
  });
  test("split, of a text with newlines too", () => {
    const texts: Cases = [...lines, ["a\nb c\n"], ["\n"], ["a|b\n|c"]];
    const body = (sep: string): string => awk(`n = split(a, l, ${sep}); printf "%d", n; for (i = 1; i <= n + 1; i++) printf "<%s>", l[i]`);
    eachTool(texts, body('" "'), (_, text) => shown(awkSplit(text ?? "")));
    eachTool(texts, body('"|"'), (_, text) => shown(awkSplit(text ?? "", "|")));
    eachTool(texts, body('""'), (_, text) => shown(awkSplit(text ?? "", "")));
    eachAwk(texts, body("/[|:]+/"), (loc, text) => shown(awkSplit(text ?? "", awkEre(loc, "[|:]+"))));
  });
  test("a field set anew", () => {
    eachTool(crossed(["a b c", "  a   b ", "", "é|b", "a\tb"], ["1", "2", "3", "5"], ["Z", "", "é&"]), `printf '%s\\n' "$1" | i=$2 v=$3 awk '{ $(ENVIRON["i"] + 0) = ENVIRON["v"]; printf "%s", $0 }'`, (_, line, i, v) => setField(fields(line), Number(i), v));
    eachTool(crossed(["a|b|c", "|", ""], ["1", "3", "4"], ["Z"]), `printf '%s\\n' "$1" | i=$2 v=$3 awk -F'|' -v OFS='|' '{ $(ENVIRON["i"] + 0) = ENVIRON["v"]; printf "%s", $0 }'`, (_, line, i, v) => setField(fields(line, "|"), Number(i), v, "|"));
  });
});

describe("PLACES", () => {
  test("substr, by byte", () => {
    eachTool(crossed(TEXTS, ["0", "1", "2", "3", "-1", "1.9", "0.4", "99"], ["0", "1", "2", "2.7", "-1", "99"]), awk('printf "%s;%s", substr(a, b + 0, c + 0), substr(a, b + 0)'), (_, v, m, n) => `${awkSubstr(v, Number(m), Number(n))};${awkSubstr(v, Number(m))}`);
  });
  test("index and length, by byte", () => {
    eachTool(crossed(TEXTS, ["a", "b", "é", "", "\udca9", BAD, "€", "x="]), awk('printf "%d;%d", index(a, b), length(a)'), (_, v, part) => `${awkIndex(v, part)};${bytes(v)}`);
  });
  test("match", () => {
    for (const source of ["b", "é", "x*", ".", "^.", "[a-z]+$", "a|ab", "[^a]", "(ab|a)(c|bcd)?", "\\*", "[\\t ]+", "[[:alpha:]]+", "\\.", "a\\/b", "\\x62", "\\142"]) {
      eachAwk([...TEXTS, "abcd", "xabcdx", "a.b"].map((v) => [v]), awk(`match(a, /${source}/); printf "%d %d", RSTART, RLENGTH`), (loc, v = "") => {
        const { RSTART, RLENGTH } = awkMatch(v, awkEre(loc, source));
        expect(fits(awkEre(loc, source), v)).toBe(RSTART > 0);
        return `${RSTART} ${RLENGTH}`;
      });
    }
  });
  test("tolower and toupper", () => {
    eachAwk([...TEXTS, "ÀÉÎ", "straße", "ΣΑς", "ǅ", "ŸÿKİı"].map((v) => [v]), awk('printf "%s;%s", tolower(a), toupper(a)'), (loc, v = "") => `${awkLower(loc, v)};${awkUpper(loc, v)}`);
  });
  test("%c of a number", () => {
    eachTool(["65", "10", "127", "128", "233", "255", "256", "300", "0", "-1", "3.7"].map((n) => [n]), awk('printf "[%c]", a + 0'), (_, n) => `[${awkChar(Number(n))}]`);
  });
});

describe("NEW TEXT", () => {
  test("sub and gsub with a value for the new text", () => {
    const by = ["&", "<&>", "\\&", "\\\\&", "\\\\\\&", "\\n", "\\\\n", "\\\\", "é", "", "$1", "\\", "&&\\&&"];
    for (const source of ["a", "[ab]+", "x*", "^x*", "x*$", "é", "b$", "^a", "."]) {
      // Behind a match of nothing gsub goes on by one byte, and so stops inside a character of several in a UTF-8 locale.
      const cases = crossed(["abcab", "", "a\\b", "xax", "é a é", "xéx", "ab😀", `a${BAD}b`], by);
      for (const [name, change] of [["sub", sub], ["gsub", gsub]] as const) {
        eachAwk(cases, awk(`n = ${name}(/${source}/, b, a); printf "%s;%d", a, n`), (loc, v, by) => {
          const made = change(awkEre(loc, source), awkBy(by), v);
          return `${made.text};${made.n}`;
        });
      }
    }
  });
  test("expressions made by chance", () => {
    const pieces = ["a", "b", "ab", "é", ".", "[a-z]", "[^a]", "[[:alpha:]]", "[0-9]", "a*", "b+", "a?", ".*", "(a|ab)", "(ab|a)", "(a|b)*", "([a-z]+)", "(a|ab)(c|bcd)?", "$", "^", "(^a|b$)", "[]a]", "\\.", "(é|a)+", "c", "-", " ", "\\t", "[\\t ]", "[\\]a]", "\\\"", "a**", "\\/", "a{2}", "[a\\-z]", "()", "(a", "[b", "+"];
    const cases = some(17, 1400, (pick, below) => [
      Array.from({ length: below(9) }, () => pick(["a", "a", "b", "b", "ab", "c", "é", "É", " ", "-", ".", "1", "bcd", "\t", "{2}", "aa", "]"])).join("") + (below(8) === 0 ? BAD + pick(["", "a", "b", "é"]) : ""),
      Array.from({ length: 1 + below(4) }, () => pick(pieces)).join(""),
    ]);
    // A `$` of awk's takes the end of the text with it, so one behind another never fits. The kit refuses such an expression.
    const beyond = (source: string): boolean => {
      try {
        return stopping(() => awkEre(C, source).source) === "";
      } catch (error) {
        expect(String(error)).toContain("the kit does not hold a $ behind another");
        expect(source).toMatch(/\$.*\$/);
        return true;
      }
    };
    const [refused, asked] = [cases.filter(([, source = ""]) => beyond(source)), cases.filter(([, source = ""]) => !beyond(source))];
    expect(refused.length).toBeGreaterThan(5);
    expect(asked.length).toBeGreaterThan(1300);
    eachAwk(asked, awk('printf "%d", a ~ b'), (loc, v, source) => (fits(awkEre(loc, source), v) ? "1" : "0"));
    eachAwk(asked, awk('match(a, b); printf "%d %d", RSTART, RLENGTH'), (loc, v, source) => { const { RSTART, RLENGTH } = awkMatch(v, awkEre(loc, source)); return `${RSTART} ${RLENGTH}`; });
    eachAwk(asked, awk('gsub(b, "<&>", a); printf "%s", a'), (loc, v, source) => gsub(awkEre(loc, source), (m) => `<${m.text}>`, v).text);
  });
  test("an expression awk refuses ends the kit, and one the kit does not hold is refused by name", () => {
    eachAwk(crossed(["ab", "a{2", ""], ["(a", "[a", "*a", "+a", "a|", "|a", "a{2", "a{3,2}", "a^b", BAD, `[${BAD}]`, "a)", "()", "a{", "b$", "[z-ab]", "[^z-a]", ""]), awk('printf "%d", a ~ b'), (loc, v, source) => (fits(awkEre(loc, source), v) ? "1" : "0"));
    for (const source of ["a$$", "(a$|b)$", "(a|b$){2}", "b$x*$", "a\\", "[[:nope:]]", "[z-a]"]) expect(() => awkEre(C, source)).toThrow("the kit does not hold");
    for (const source of ["(^a|b$)", "a$|b$", "(a$)?", "(a|b$)+", "[$]$", "\\$$"]) expect(awkEre(C, source).source).toBe(source);
    eachAwk(crossed(["ab", "b", "ba", "abb", ""], ["(a|b$)+", "(b$)*", "$*", "(a|$)+", "(b$)?"]), awk('gsub(b, "<&>", a); printf "%s", a'), (loc, v, source) => gsub(awkEre(loc, source), (m) => `<${m.text}>`, v).text);
  });
});

describe("STOPS", () => {
  const texts = ["", "a\n", "a\nb\nc\n", `a\n${BAD}\nb\n`, `b\na${BAD}`, `a${BAD}\nb\n`];
  const said = ({ out, rc }: { readonly out: string; readonly rc: number }): string => out + String(rc);
  const rows = (loc: Locale, v: string, source: string, code: string): { readonly out: string; readonly rc: number } => asTool((print) => {
    let [NR, rc] = [0, 0];
    for (const line of linesOf(v)) {
      print(`row ${NR += 1}\n`);
      if (!fits(awkEre(loc, source), line)) continue;
      print("fits\n");
      if (code === "") continue;
      rc = Number(code);
      break;
    }
    print(`end ${NR}\n`);
    return rc;
  });
  test("what was printed before a stop and 2, with no END; an exit of the program's own runs END and gives its status", () => {
    const program = '{ print "row " NR; if ($0 ~ ENVIRON["e"]) { print "fits"; if (ENVIRON["x"] != "") exit ENVIRON["x"] + 0 } } END { print "end " NR }';
    eachTool(crossed(texts, ["b", "a", "q", "(a", "[b"], ["", "0", "3"]), `printf '%s' "$1" | e="$2" x="$3" awk '${program}'; printf '%s' $?`, (loc, v, source, code) => said(rows(loc, v, source, code)));
    const wide: Locale = { ...C, ctype: "en_US.UTF-8" };
    expect(rows(wide, `a\n${BAD}\nb\n`, "q", "")).toEqual({ out: "row 1\nrow 2\n", rc: 2 });
    expect(rows(wide, "a\nb\n", "a", "3")).toEqual({ out: "row 1\nfits\nend 1\n", rc: 3 });
  });
  test("a stop inside END", () => {
    eachTool([...texts, "aq\n"].map((v) => [v]), `printf '%s' "$1" | awk '{ l = $0 } END { print "end"; if (l ~ /q/) print "yes"; print "after" }'; printf '%s' $?`, (loc, v = "") => said(asTool((print) => {
      const e = awkEre(loc, "q");
      const l = linesOf(v).at(-1) ?? "";
      print("end\n");
      if (fits(e, l)) print("yes\n");
      print("after\n");
    })));
  });
  test("an expression written in the program is refused before BEGIN prints, and with no line to read", () => {
    eachTool(crossed(texts, ["a", "(a", "[b"]), `printf '%s' "$1" | awk 'BEGIN { print "begin" } /'"$2"'/ { print "fits" } END { print "end" }'; printf '%s' $?`, (loc, v, source) => said(asTool((print) => {
      const e = awkEre(loc, source);
      print("begin\n");
      for (const line of linesOf(v)) if (fits(e, line)) print("fits\n");
      print("end\n");
    })));
  });
  test("a separator that is one byte of several is refused by name, since awk cuts inside a character there", () => {
    expect(real([["aéb"]], `printf '%s\\n' "$1" | awk -F"$(printf '\\303')" '{ printf "%d", NF }'`, { locale: "C" })).toEqual(["2"]);
    for (const sep of ["\udcc3", BAD]) for (const cut of [fields, awkSplit]) expect(() => cut("aéb", sep)).toThrow(`the kit does not hold a separator outside ASCII: ${sep}`);
  });
});

const NUMBERS = [
  "", "0", "1", "01", "1.0", "-0", "+5", ".5", ".5.", "5.", "1e2", "1e", "1e+", "1E3x", "0x1f", "-0x1f", "0x", "0xg", "0x1.8", "0x1p3", "nan", "-nan", "+nan", "nancy", "inf", "-inf", "infinity", "info", "i", "n", "a", "1_0", "\t3", "\v4", " 7", "7 ", "7\t \n", "7\r", "7x", "--1", "- 1",
  "0b1", "1e400", "-1e400", "1e-400", "+inf", "7\v", "nan(1)", "123456789012345678901234567890", "0.1", "1/3", "é", "１", "1,5", "010", "100", "-3", "abc", "ABC", "b", "✓", "✗", "✓a", "—", "-", "3.14159265",
];
describe("VALUES", () => {
  test("-v x=", () => {
    const texts = [...TEXTS, "a\\tb\\nc", "\\\\d", "\\\"q\\\"", "\\/", "\\101\\7\\1234", "\\x41", "\\e\\q", "end\\", "\\303\\251", "\\é", "\\\\\\t", "\\a\\b\\f\\r\\v", "\\0a"].filter((v) => !v.includes("\n"));
    eachTool(texts.map((v) => [v]), `awk -v x="$1" 'BEGIN { printf "%s", x }'`, (_, v) => awkVar(v ?? "").replace(/\0.*$/, ""));
  });
  test("a text as a number, and a number as text", () => {
    eachTool(NUMBERS.map((v) => [v]), awk('n = a + 0; print n; print n ""; print n * 2.5; print -n; print int(n)'), (_, v) => {
      const n = awkNumber(v ?? "");
      return `${[n, n, n * 2.5, -n, Math.trunc(n)].map(awkText).join("\n")}\n`;
    });
    eachTool(["1/3", "2^53", "2^63", "2^64", "-2^63", "1e15+0.5", "1234567.5", "1e-5", "100000*10", "0.1+0.2", "1e30", "-0.00001234", "1e6", "999999.9"].map((v) => [v]), `awk "BEGIN { print $1 }"`, (_, v = "") => {
      const [a = "", sign = "", b = ""] = /^(-?\d[\d.]*(?:e-?\d+)?)([-+*/^]?)(.*)$/.exec(v)?.slice(1) ?? [];
      const [x, y] = [Number(a), Number(b)];
      return `${awkText(sign === "/" ? x / y : sign === "^" ? Math.sign(x) * Math.abs(x) ** y : sign === "*" ? x * y : sign === "+" ? x + y : x)}\n`;
    });
  });
  test("== and < between fields, and with a text of the program", () => {
    const pairs = crossed(NUMBERS, NUMBERS).filter((fields) => fields.every((one) => !one.includes("\n") && !one.includes("|")));
    eachTool(pairs, `printf '%s|%s\\n' "$1" "$2" | awk -F'|' '{ printf "%d%d%d", ($1 == $2), ($1 < $2), ($1 == "✓") }'`, (loc, a, b) => `${awkEqual(loc, a, b) ? 1 : 0}${awkLess(loc, a, b) ? 1 : 0}${compare(loc, a, "✓") === 0 ? 1 : 0}`);
  });
});

describe("ARRAYS", () => {
  /** One array lived through: `+k` sets, `-k` deletes, `?k` reads and so makes, `!` empties; then its keys as awk walks them. */
  const program = 'n = split(a, step, ","); for (i = 1; i <= n; i++) { k = substr(step[i], 2); s = substr(step[i], 1, 1); if (s == "+") l[k] = i; else if (s == "-") delete l[k]; else if (s == "?") x = l[k]; else split("", l) } for (k in l) printf "%s=%s;", k, l[k]';
  const lived = (steps: string): string => {
    const map = new AwkMap("");
    steps.split(",").forEach((step, i) => {
      const key = step.slice(1);
      if (step.startsWith("+")) map.set(key, String(i + 1));
      else if (step.startsWith("-")) map.delete(key);
      else if (step.startsWith("?")) map.get(key);
      else map.clear();
    });
    return map.keys().map((key) => `${key}=${map.get(key)};`).join("");
  };
  test("the order of for (k in a), through growth, deletion and an emptying", () => {
    const keys = ["a", "b", "ab", "T1", "T2", "T10", "é", "日本", "1", "2", "10", "100", "x y", `s${SUBSEP}t`, "wave-02", "/a/b"];
    const cases = [
      ...some(71, 150, (pick, below) => [Array.from({ length: 1 + below(30) }, () => pick(["+", "+", "+", "-", "?"]) + pick(keys)).join(",")]),
      ...[99, 100, 101, 102, 150, 399, 400, 401, 402, 900].map((n) => [Array.from({ length: n }, (_, i) => `+k${i}`).join(",")]),
      ...[101, 410].map((n) => [`${Array.from({ length: n }, (_, i) => `+é${i}`).join(",")},${Array.from({ length: n - 5 }, (_, i) => `-é${i}`).join(",")},+new,?read`]),
      [`${Array.from({ length: 120 }, (_, i) => `+k${i}`).join(",")},!,+a,+b,+k1,+k2`],
    ];
    eachTool(cases, awk(program), (_, steps) => lived(steps ?? ""));
  });
  test("reading makes an element and asking does not", () => {
    const map = new AwkMap(0);
    expect([map.has("k"), map.get("k"), map.has("k"), map.keys()]).toEqual([false, 0, true, ["k"]]);
    map.delete("none");
    map.set("k", 2);
    map.set("k", 3);
    expect([map.get("k"), map.keys()]).toEqual([3, ["k"]]);
    const maybe = new AwkMap<string | undefined>("given");
    maybe.set("k", undefined);
    expect(maybe.has("k")).toBe(true);
  });
  test("texts with a byte that is no character are taken by byte", () => {
    eachTool([["a", "b"], [`${BAD}a`, `a${BAD}`]], awk('printf "%s%s", substr(a, 1, 1), index(b, substr(b, 2))'), (_, a, b) => `${awkSubstr(a, 1, 1)}${awkIndex(b, awkSubstr(b, 2))}`);
  });
});
