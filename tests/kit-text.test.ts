// The kit's text and patterns, held to what they stand for: each case is given to the real bash or tool of this Mac and to the
// kit, in three locales, and the bytes that come back are compared. Cases are written out where an edge is known, and made by a
// fixed sequence of chance where only many of them would find one.
import "./preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { thisShell } from "../payload/ts/kit/out.ts";
import { glob } from "../payload/ts/kit/pattern.ts";
import { bashLocale, beforeFirst, bytes, C, compare, compareBytes, isWide, type Locale, lowerOf, readFields, splitWords, toolLocale } from "../payload/ts/kit/text.ts";
import type { BashVersion, LocaleName, Shell } from "../payload/ts/shapes.ts";
import { BAD, BASHES, crossed, eachBash, eachTool, real, some, TEXTS } from "./real.ts";

setDefaultTimeout(180_000);

// ---- text.ts

/** How many characters `é` is here, and what `É` is in lower case. */
const counted = (loc: Locale): number => (isWide(loc) ? 1 : 2);
const lowered = (loc: Locale): string => (isWide(loc) ? String.fromCodePoint(lowerOf(loc, 0xc9)) : "É");
const sorted = (loc: Locale): string => ["B", "a"].sort((a, b) => compare(loc, a, b)).map((one) => `${one}\n`).join("");

describe("LOCALE", () => {
  const shell = (env: Readonly<Record<string, string>>, own: Readonly<Partial<Record<LocaleName, string>>> = {}, bash: BashVersion = { major: 3, minor: 2 }): Shell => ({ ...thisShell(), env, ownLocale: own, bash });

  test("the names in force are the ones a tool obeys: by order, an empty one passed over, an unknown one ending in C", () => {
    const envs: readonly Readonly<Record<string, string>>[] = [
      {}, { LC_ALL: "" }, { LC_ALL: "C" }, { LC_ALL: "en_US.UTF-8" }, { LANG: "en_US.UTF-8" }, { LC_ALL: "", LANG: "en_US.UTF-8" }, { LC_CTYPE: "en_US.UTF-8" }, { LC_COLLATE: "en_US.UTF-8" },
      { LC_ALL: "C.UTF-8" }, { LC_ALL: "POSIX", LANG: "en_US.UTF-8" }, { LC_ALL: "xx_XX.UTF-8" }, { LC_ALL: "xx", LANG: "en_US.UTF-8" }, { LC_CTYPE: "xx", LANG: "en_US.UTF-8" }, { LANG: "xx", LC_CTYPE: "en_US.UTF-8" },
      { LANG: "xx", LC_ALL: "en_US.UTF-8" }, { LC_ALL: "en_US" }, { LC_ALL: "UTF-8" }, { LC_CTYPE: "UTF-8" }, { LC_ALL: "en_US.utf-8" }, { LC_ALL: "en_US.utf8" }, { LC_COLLATE: "C", LANG: "en_US.UTF-8" }, { LC_ALL: "../locale/en_US.UTF-8" },
      { LC_ALL: "C", LC_CTYPE: "en_US.UTF-8", LC_COLLATE: "en_US.UTF-8" }, { LC_ALL: "en_US.UTF-8", LC_CTYPE: "C", LC_COLLATE: "C" },
    ];
    const answers = envs.map((env) => {
      const tr = spawnSync("/usr/bin/tr", ["[:upper:]", "[:lower:]"], { input: "É", env });
      const sort = spawnSync("/usr/bin/sort", [], { input: "B\na\n", env });
      return { env, tr: tr.stdout.toString(), sort: sort.stdout.toString() };
    });
    expect(envs.map((env) => {
      const loc = toolLocale(shell(env));
      return { env, tr: lowered(loc), sort: sorted(loc) };
    })).toEqual(answers);
    expect(new Set(answers.map((one) => one.tr + one.sort)).size).toBe(4);
  });

  test("bash obeys a name it was not told to export, and the tools do not", () => {
    const st = shell({ LANG: "en_US.UTF-8" }, { LC_ALL: "C" });
    expect([counted(bashLocale(st)), counted(toolLocale(st))]).toEqual([2, 1]);
    const said = spawnSync("/bin/bash", ["-c", "LC_ALL=C; v=é; echo ${#v}; printf É | tr '[:upper:]' '[:lower:]'"], { env: { PATH: "/usr/bin:/bin", LANG: "en_US.UTF-8" } });
    expect(said.stdout.toString()).toBe(`2\n${lowered(toolLocale(st))}`);
    expect(bashLocale({ ...st, options: { ...st.options, nocasematch: true } })).toEqual({ ctype: "C", collate: "C", nocase: true, bash: { major: 3, minor: 2 } });
  });

  test("with no name set, bash 5.3 takes the language of the Mac, and 3.2 and every tool take C", () => {
    for (const { path, version } of BASHES) {
      const sort = spawnSync(path, ["-c", "printf 'B\\na\\n' | sort"], { env: { PATH: "/usr/bin:/bin" } }).stdout.toString();
      expect(sorted(toolLocale(shell({}, {}, version)))).toBe(sort);
      const said = spawnSync(path, ["-c", "v=é; echo ${#v}; [[ a < B ]] && echo before"], { env: { PATH: "/usr/bin:/bin" } }).stdout.toString();
      const loc = bashLocale(shell({}, {}, version));
      expect(`${counted(loc)}\n${compare(loc, "a", "B") < 0 ? "before\n" : ""}`).toBe(said);
    }
  });
});

describe("BYTES", () => {
  test("wc -c", () => eachTool(TEXTS.map((v) => [v]), `printf '%s' "$1" | wc -c | tr -d ' '`, (_, v) => `${bytes(v)}\n`));
});

describe("ORDER", () => {
  const words = ["a", "B", "b", "A", "ab", "a b", "a-b", "_x", "é", "e", "E", "É", "f", "z", "Z", "10", "9", "1", "01", "-3", "2.5", "2.50", " 7", "", "zé", "ze", "ß", "ss", "€", "日本", "😀", "a\tb", "x 2", "x 10", "a日", "日a", "a日本", "日b", "Æ", "ae", "œ", "co-op", "coop", "a.b", "0", "-0", "+5", ".5", "abc12", "１", "½"];
  test("[[ a < b ]] and [ a \\< b ]", () => {
    const pairs = [...some(11, 300, (pick) => [pick(words), pick(words)]), ["", "日本"], ["😀", ""], ["", ""], [BAD, "a"], ["a", BAD], ["é", BAD], [`${BAD}a`, `${BAD}b`], ["\ue000", "😀"], ["same", "same"]];
    const said = (n: number): string => (n < 0 ? "<" : n > 0 ? ">" : "=");
    eachBash(pairs, `if [[ $1 < $2 ]]; then printf '<'; elif [[ $1 > $2 ]]; then printf '>'; else printf '='; fi`, (loc, a, b) => said(compare(loc, a, b)));
    eachBash(pairs, `if [ "$1" \\< "$2" ]; then printf '<'; elif [ "$1" \\> "$2" ]; then printf '>'; else printf '='; fi`, (_, a, b) => said(compareBytes(a, b)));
  });
});

describe("SPLITTING", () => {
  const rows = [
    ...some(21, 160, (pick, below) => [Array.from({ length: below(9) }, () => pick(["a", "bc", "é", "\t", "\t", "|", "|", " ", " ", ",", ":", BAD])).join("")]),
    [""], ["|"], ["||"], ["a|"], ["a|b|"], ["a|b||"], ["a||b"], [" a | b "], ["\t\t"], ["a\tb\t\t"], ["a|b|c|d|"], ["|a"],
  ];
  const separators: readonly (readonly [string, string])[] = [["\\t", "\t"], ["|", "|"], [",", ","], [" \\t\\n", " \t\n"], ["| ", "| "], ["", ""], [": |", ": |"], ["\\037", "\x1f"]];
  test("read into names", () => {
    for (const [written, ifs] of separators) {
      const set = `IFS=$'${written}'`;
      eachBash(rows, `${set}
        read -r a <<< "$1"; printf '%s\\n' "$a."; read -r a b <<< "$1"; printf '%s\\n' "$a;$b"; read -r a b c d <<< "$1"; printf '%s\\n' "$a;$b;$c;$d"
        `, (_, v) => [`${readFields(v ?? "", ifs, 1)[0]}.`, readFields(v ?? "", ifs, 2).join(";"), `${readFields(v ?? "", ifs, 4).join(";")}\n`].join("\n"));
    }
  });
  test("an unquoted value", () => {
    for (const [written, ifs] of separators) {
      eachBash(rows, `set -f; IFS=$'${written}'; for w in $1; do printf '<%s>' "$w"; done; set -- $1; printf '%s' "$#"`, (_, v) => {
        const list = splitWords(v ?? "", ifs);
        return `${list.map((one) => `<${one}>`).join("")}${list.length}`;
      });
    }
  });
  test("a separator outside ASCII is refused by name, since the shell takes each of its bytes for one in the C locale", () => {
    for (const { path: bash } of BASHES) {
      const words = (locale: string): readonly string[] => real([["aÃb"], ["aéb"]], `set -f; IFS=é; set -- $1; printf '%s' "$#"`, { locale, bash });
      expect([words("C"), words("en_US.UTF-8")]).toEqual([["2", "3"], ["1", "2"]]);
    }
    for (const mark of ["é", "|é", "é ", "€", BAD, "\udcc3"]) {
      const cuts: Readonly<Record<string, (sep: string) => unknown>> = { "IFS": (sep) => readFields("a b", sep, 2), "IFS of words": (sep) => splitWords("", sep) };
      for (const [name, cut] of Object.entries(cuts)) {
        expect(() => cut(mark), name).toThrow(`the kit does not hold a separator outside ASCII: ${mark}`);
        expect(() => cut("|"), name).not.toThrow();
      }
    }
  });
});

describe("FIXED TEXT", () => {
  const values = [...TEXTS, "a.b.c", "/", "a/b", "::", "a::b::c", "aaa"];
  const marks = ["/", ".", "::", "a", "é", "=", "*", "[c]", "\\", "aa", "?", "", " "];
  const pairs = crossed(values, marks);
  test("what stands before the first of a text", () => eachBash(pairs, `printf '%s' "\${1%%"$2"*}"`, (_, v, sep) => beforeFirst(v, sep)));
});

// ---- pattern.ts

/** Patterns of a shell made by chance, from the pieces the shell files use. */
const globCases = (seed: number, count: number): readonly (readonly string[])[] => [
  ...some(seed, count, (pick, below) => [
    Array.from({ length: below(7) }, () => pick(["a", "b", "B", "é", "É", "-", "1", " ", "\n", "/", "]", "z", "€"])).join(""),
    Array.from({ length: 1 + below(4) }, () => pick(["*", "*", "?", "a", "b", "é", "[a-z]", "[!a-z]", "[A-Z]", "[[:alpha:]]", "[![:space:]]", "[0-9]", "[]a]", "[!]]", "[a-]", "[é-ü]", "[^b]", "\\*", "\\a", "/", "[[:upper:]b]", "[", "]", "[[:punct:]]", "-", "[a\\]b]", "[[:nope:]a]", "[a[:nope:]b]", "[!a[:nope:]b]", "[[:nope:]", "[a-B]", "[Z-b]", "[^]]", "[z-a]", "[z-ab]", "[\\!a]"])).join(""),
  ]),
  ...crossed([BAD, `a${BAD}`, `é${BAD}`, `${BAD}b é`], ["?", "??", "???", "*", "[!a]", "a*", "é*", "[[:alpha:]]*", "*[[:space:]]*", "[a-z]*", `*${BAD}*`, `[${BAD}]*`, "*é"]),
  ["a\\", "a\\"], ["", ""], ["", "*"], ["a", ""], ["[", "["], ["[a", "[a"], ["ab", "[a"], ["\\", "\\\\"], ["]", "[]]"], ["!", "[a!]"], ["^", "[a^]"],
];
describe("SHELL PATTERNS", () => {
  test("case", () => {
    for (const nocase of [false, true]) eachBash(globCases(31, 900), `case $1 in $2) printf yes;; *) printf no;; esac`, (loc, v, pattern) => (glob(loc, v, pattern) ? "yes" : "no"), { nocase });
    expect([glob(C, "b", "a", "b"), glob(C, "c", "a", "b"), glob(C, "c")]).toEqual([true, false, false]);
  });
  test("every ASCII character and each of a wider set against the common ranges and classes", () => {
    const every = [...Array.from({ length: 126 }, (_, i) => String.fromCharCode(i + 1)), ..."éÉÿÀßøðþ€中Ωωя½²ªº\u00a0\u0085\u2028\u3000İı😀ǅⅧ٣"];
    const lists = ["[Z-b]", "[[:upper:]-]", "[a-z]", "[A-Z]", "[0-9]", "[a-f]", "[!a-z]", "[ -~]", "[é-ü]", ...["alpha", "digit", "alnum", "upper", "lower", "space", "blank", "punct", "print", "graph", "cntrl", "xdigit"].map((name) => `[[:${name}:]]`)];
    for (const nocase of [false, true]) eachBash(crossed(every, lists), `case $1 in $2) printf yes;; *) printf no;; esac`, (loc, v, pattern) => (glob(loc, v, pattern) ? "yes" : "no"), { nocase });
  });
});
