// The kit's text and patterns, held to the programs they stand for: each case is given to the real bash, tr, cut, sort, sed or
// grep of this Mac and to the kit, in three locales, and the bytes that come back are compared. Cases are written out where
// an edge is known, and made by a fixed sequence of chance where only many of them would find one.
import "./preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { thisShell } from "../payload/ts/kit/out.ts";
import {
  awkEre, bre, dropEnd, dropEndLongest, dropStart, dropStartLongest, ere, type Expression, fixed, glob, grepLines, grepOnly, gsub, match, quoteEre, quoteGlob, replaceGlob, sub,
  test as fits,
} from "../payload/ts/kit/pattern.ts";
import { fmtFixed, fmtGeneral, fmtInt, padEnd, padStart, quoteForShell } from "../payload/ts/kit/printf.ts";
import {
  afterFirst, afterLast, arith, bashLocale, beforeFirst, beforeLast, bytes, C, chars, cksum, compare, compareBytes, countLines, cutChars, cutFields, decode, drop, echo, encode, firstBytes, firstLines,
  fromByte, fromLine, int, joinWith, keepOnly, lastBytes, lastLines, lines, type Locale, mapLines, readArray, readFields, readLines, replaceAll, replaceFirst, sha256, sliceChars, sortLines,
  splitIfs, splitNul, splitWords, squeeze, stripPrefix, stripSuffix, toolLocale, translate, trim, trimEnd, trimStart, withLocale,
} from "../payload/ts/kit/text.ts";
import type { BashVersion, LocaleName, Shell } from "../payload/ts/shapes.ts";

setDefaultTimeout(180_000);
const LOCALES = ["C", "C.UTF-8", "en_US.UTF-8"] as const;
const BASHES: readonly (readonly [string, string, BashVersion])[] = [
  ["3.2", "/bin/bash", { major: 3, minor: 2 }],
  ["5.3", "/opt/homebrew/bin/bash", { major: 5, minor: 3 }],
];
const tools = (name: string, nocase = false): Locale => ({ ctype: name, collate: name, nocase });

/**
 * Runs `body` in one bash for every case, its fields in $1, $2 and on, and gives what each printed. The cases come by standard
 * input with a NUL behind each field, since an argument could not hold a byte that is no character.
 */
function real(cases: readonly (readonly string[])[], body: string, options: { readonly locale: string; readonly bash?: string; readonly setup?: string }): readonly string[] {
  const size = cases[0]?.length ?? 0;
  const names = Array.from({ length: size }, (_, i) => `f${i}`);
  const script = `${options.setup ?? ""}
while ${names.map((name) => `IFS= read -r -d '' ${name}`).join(" && ")}; do set -- ${names.map((name) => `"$${name}"`).join(" ")}
( ${body}
) </dev/null 2>/dev/null; printf '\\0\\001'; done`;
  const run = spawnSync(options.bash ?? "/bin/bash", ["-c", script], {
    input: encode(cases.flat().map((one) => `${one}\0`).join("")), env: { PATH: "/usr/bin:/bin", LC_ALL: options.locale, TMPDIR: tmpdir() }, maxBuffer: 1 << 28,
    // bash 3.2 makes the file behind a `<<<` in the folder it stands in.
    cwd: tmpdir(),
  });
  const answers = run.stdout.toString("latin1").split("\0\x01").slice(0, -1).map((one) => decode(Buffer.from(one, "latin1")));
  if (answers.length !== cases.length) throw new Error(`bash answered ${answers.length} of ${cases.length} cases: ${run.stderr.toString()}`);
  return answers;
}
/** Holds the kit to those answers: what differs is shown case by case. A list of answers that are all alike proves nothing. */
function held(cases: readonly (readonly string[])[], answers: readonly string[], kit: (...fields: string[]) => string, where = ""): void {
  const wrong = cases.flatMap((fields, i) => {
    const mine = kit(...fields);
    return mine === answers[i] ? [] : [{ where, fields, kit: mine, real: answers[i] }];
  });
  expect(wrong.slice(0, 12)).toEqual([]);
  expect(new Set(answers).size).toBeGreaterThan(1);
}
/** The same in each locale, and for bash in both of its versions. */
function eachTool(cases: readonly (readonly string[])[], body: string, kit: (loc: Locale, ...fields: string[]) => string): void {
  for (const locale of LOCALES) held(cases, real(cases, body, { locale }), (...fields) => kit(tools(locale), ...fields), locale);
}
function eachBash(cases: readonly (readonly string[])[], body: string, kit: (loc: Locale, ...fields: string[]) => string, options: { readonly nocase?: boolean; readonly setup?: string } = {}): void {
  for (const locale of LOCALES) {
    for (const [version, bash, asked] of BASHES) {
      const setup = `${options.setup ?? ""}${options.nocase === true ? "\nshopt -s nocasematch" : ""}`;
      held(cases, real(cases, body, { locale, bash, setup }), (...fields) => kit({ ...tools(locale, options.nocase === true), bash: asked }, ...fields), `${locale} bash ${version}`);
    }
  }
}

/** Chance that is the same on every run. */
function chance(seed: number): (below: number) => number {
  let state = seed;
  return (below) => {
    state = (Math.imul(state, 1103515245) + 12345) >>> 0;
    return (state >>> 8) % below;
  };
}
function some(seed: number, count: number, make: (pick: <T>(from: readonly T[]) => T, below: (n: number) => number) => readonly string[]): readonly (readonly string[])[] {
  const below = chance(seed);
  const pick = <T,>(from: readonly T[]): T => {
    const one = from[below(from.length)];
    if (one === undefined) throw new Error("nothing to pick from");
    return one;
  };
  return Array.from({ length: count }, () => make(pick, below));
}
const crossed = (...lists: readonly (readonly string[])[]): readonly (readonly string[])[] =>
  lists.reduce<readonly (readonly string[])[]>((all, list) => all.flatMap((one) => list.map((next) => [...one, next])), [[]]);

const BAD = "\udcff";
/** Values as they come: empty, blanks, several bytes to a character, a byte that is none, and half of one. */
const TEXTS: readonly string[] = [
  "", "a", "abc", "é", "aéb", "€uro ça", "😀x😀", BAD, `a${BAD}é c`, "\udcc3", "a\udce2\udc82", "\udce2\udc82b", "  two  words  ", "\ta\t b\t", "a\nb\nc", "\n", "a\n\n", "ABC Éà", "x=y=z", "a/b//c/", "*", "a*b?[c]\\d",
  "-n", "0123456789", "~a", "ÿ\u00a0\u3000İıß", "a\r\n",
];

// ---- text.ts

describe("LOCALE", () => {
  const shell = (env: Readonly<Record<string, string>>, own: Readonly<Partial<Record<LocaleName, string>>> = {}, bash: BashVersion = { major: 3, minor: 2 }): Shell => ({ ...thisShell(), env, ownLocale: own, bash });

  test("the names in force are the ones a tool obeys: by order, an empty one passed over, an unknown one ending in C", () => {
    const envs: readonly Readonly<Record<string, string>>[] = [
      {}, { LC_ALL: "" }, { LC_ALL: "C" }, { LC_ALL: "en_US.UTF-8" }, { LANG: "en_US.UTF-8" }, { LC_ALL: "", LANG: "en_US.UTF-8" }, { LC_CTYPE: "en_US.UTF-8" }, { LC_COLLATE: "en_US.UTF-8" },
      { LC_ALL: "C.UTF-8" }, { LC_ALL: "POSIX", LANG: "en_US.UTF-8" }, { LC_ALL: "xx_XX.UTF-8" }, { LC_ALL: "xx", LANG: "en_US.UTF-8" }, { LC_CTYPE: "xx", LANG: "en_US.UTF-8" }, { LANG: "xx", LC_CTYPE: "en_US.UTF-8" },
      { LANG: "xx", LC_ALL: "en_US.UTF-8" }, { LC_ALL: "en_US" }, { LC_ALL: "UTF-8" }, { LC_CTYPE: "UTF-8" }, { LC_ALL: "en_US.utf-8" }, { LC_ALL: "en_US.utf8" }, { LC_COLLATE: "C", LANG: "en_US.UTF-8" }, { LC_ALL: "../locale/en_US.UTF-8" },
    ];
    const answers = envs.map((env) => {
      const tr = spawnSync("/usr/bin/tr", ["[:upper:]", "[:lower:]"], { input: "É", env });
      const sort = spawnSync("/usr/bin/sort", [], { input: "B\na\n", env });
      return { env, tr: tr.stdout.toString(), sort: sort.stdout.toString() };
    });
    expect(envs.map((env) => {
      const loc = toolLocale(shell(env));
      return { env, tr: translate(loc, "É", "[:upper:]", "[:lower:]"), sort: sortLines(loc, "B\na\n") };
    })).toEqual(answers);
    expect(new Set(answers.map((one) => one.tr + one.sort)).size).toBe(4);
  });

  test("bash obeys a name it was not told to export, and the tools do not", () => {
    const st = shell({ LANG: "en_US.UTF-8" }, { LC_ALL: "C" });
    expect([chars(bashLocale(st), "é"), chars(toolLocale(st), "é")]).toEqual([2, 1]);
    const said = spawnSync("/bin/bash", ["-c", "LC_ALL=C; v=é; echo ${#v}; printf É | tr '[:upper:]' '[:lower:]'"], { env: { PATH: "/usr/bin:/bin", LANG: "en_US.UTF-8" } });
    expect(said.stdout.toString()).toBe(`2\n${translate(toolLocale(st), "É", "[:upper:]", "[:lower:]")}`);
    expect(bashLocale({ ...st, options: { ...st.options, nocasematch: true } })).toEqual({ ctype: "C", collate: "C", nocase: true, bash: { major: 3, minor: 2 } });
  });

  test("with no name set, bash 5.3 takes the language of the Mac and 3.2 takes C", () => {
    for (const [, path, version] of BASHES) {
      const said = spawnSync(path, ["-c", "v=é; echo ${#v}; [[ a < B ]] && echo before"], { env: { PATH: "/usr/bin:/bin" } }).stdout.toString();
      const loc = bashLocale(shell({}, {}, version));
      expect(`${chars(loc, "é")}\n${compare(loc, "a", "B") < 0 ? "before\n" : ""}`).toBe(said);
    }
  });

  test("a locale set for a while is put back however the work ends, and what else the work exported stays", async () => {
    const st = shell({ LC_ALL: "en_US.UTF-8", KEEP: "1" });
    const inside = (): string => {
      st.env = { ...st.env, MADE: "2" };
      return `${bashLocale(st).ctype} ${toolLocale(st).ctype} ${bashLocale(st).collate} ${toolLocale(st).collate}`;
    };
    expect(withLocale(st, { LC_ALL: "C" }, inside)).toBe("C C C C");
    expect({ env: st.env, own: st.ownLocale }).toEqual({ env: { LC_ALL: "en_US.UTF-8", KEEP: "1", MADE: "2" }, own: {} });
    const bare = shell({ LANG: "en_US.UTF-8" });
    expect(withLocale(bare, { LC_ALL: "C" }, () => `${bashLocale(bare).ctype} ${toolLocale(bare).ctype}`)).toBe("C en_US.UTF-8");
    expect(bare.ownLocale).toEqual({});
    expect(() => withLocale(bare, { LC_ALL: "C" }, () => { throw new Error("broken"); })).toThrow("broken");
    expect(bare.ownLocale).toEqual({});
    let seen = "";
    const later = withLocale(bare, { LC_ALL: "C" }, async () => { await Promise.resolve(); seen = bashLocale(bare).ctype; });
    expect(bashLocale(bare).ctype).toBe("C");
    await later;
    expect([seen, bashLocale(bare).ctype]).toEqual(["C", "en_US.UTF-8"]);
  });
});

describe("BYTES", () => {
  const one = TEXTS.map((v) => [v]);
  const counts = crossed(TEXTS, ["0", "1", "2", "3", "5", "40"]);
  test("wc -c", () => eachTool(one, `printf '%s' "$1" | wc -c | tr -d ' '`, (_, v) => `${bytes(v)}\n`));
  test("head -c", () => eachTool(counts.filter(([, n]) => n !== "0"), `printf '%s' "$1" | head -c "$2"`, (_, v, n) => firstBytes(v, Number(n))));
  test("printf %.<n>s", () => eachBash(counts, `printf "%.$2s" "$1"`, (_, v, n) => firstBytes(v, Number(n))));
  test("tail -c", () => eachTool(counts, `printf '%s' "$1" | tail -c "$2"`, (_, v, n) => lastBytes(v, Number(n))));
  test("tail -c +", () => eachTool(counts, `printf '%s' "$1" | tail -c "+$2"`, (_, v, n) => fromByte(v, Number(n))));
  test("cksum", () => eachTool([...one, ["x".repeat(300)], ["é".repeat(70000)]], `printf '%s' "$1" | cksum`, (_, v) => `${cksum(v)}\n`));
  test("shasum -a 256", () => eachTool(one, `printf '%s' "$1" | shasum -a 256`, (_, v) => `${sha256(v)}  -\n`));
});

describe("CHARACTERS", () => {
  test("${#v}", () => eachBash(TEXTS.map((v) => [v]), `printf '%s' "\${#1}"`, (loc, v) => String(chars(loc, v))));
  test("${v:from:count}", () => {
    eachBash(crossed(TEXTS, ["0", "1", "3", "-1", "-2", "-9", "30"], ["0", "1", "2", "60"]), `printf '%s' "\${1: $2:$3}"`, (loc, v, from, count) => sliceChars(loc, v, Number(from), Number(count)));
  });
  test("${v:from}", () => eachBash(crossed(TEXTS, ["0", "1", "3", "-1", "-2", "-9", "30"]), `printf '%s' "\${1: $2}"`, (loc, v, from) => sliceChars(loc, v, Number(from))));
  test("cut -c", () => {
    eachTool(crossed([...TEXTS, "ab\ncdé\nf", `ab${BAD}cd`, `ok\na${BAD}\nno`, "one two three\n"], ["1-3", "2", "2-", "-2", "1,3", "4-9"]), `printf '%s' "$1" | cut -c"$2"`, (loc, v, list) => cutChars(loc, v, list));
  });
});

describe("LINES", () => {
  const texts = [...TEXTS, "one\ntwo\nthree\n", "one\ntwo\nthree", "\n\nb\n\n", "é\n€"];
  const counts = crossed(texts, ["1", "2", "3", "9"]);
  test("echo", () => {
    const words = [...TEXTS, "-e", "-E", "-ne", "-nx", "-en", "-", "--", "a\\tb", "\\x41\\0101\\101\\c no", "a\\\\nb", "\\e[1m\\a\\b\\f\\v\\r\\z", "\\x", "\\0", "a\\", "\\xe9\\0303\\0251"];
    eachBash(crossed(words, ["", "-e", "x\\ny", "é"]), `echo "$1" "$2"`, (_, a, b) => echo(a ?? "", b ?? ""));
    eachBash(words.map((word) => [word]), `echo "$1"`, (_, a) => echo(a ?? ""));
    expect(echo()).toBe("\n");
  });
  test("the lines awk and sort see, and the lines a plain read sees", () => {
    const each = texts.map((v) => [v]);
    eachTool(each.filter(([v]) => v !== "" && !/[\udc80-\udcff]/.test(v ?? "")), `printf '%s' "$1" | awk '{ printf "<%s>", $0 }'`, (_, v) => lines(v ?? "").map((one) => `<${one}>`).join(""));
    eachBash(each, `printf '%s' "$1" | while IFS= read -r l; do printf '<%s>' "$l"; done`, (_, v) => readLines(v ?? "").map((one) => `<${one}>`).join(""));
    expect([lines(""), readLines(""), lines("\n"), lines("a")]).toEqual([[], [], [""], ["a"]]);
  });
  test("sed over each line, and one that drops lines", () => {
    const good = texts.filter((v) => !/[\udc80-\udcff]/.test(v)).map((v) => [v]);
    eachTool(good, `printf '%s' "$1" | sed 's/^/> /'`, (_, v) => mapLines(v ?? "", (line) => `> ${line}`));
    eachTool(good, `printf '%s' "$1" | sed 2d`, (_, v) => mapLines(v ?? "", (line, n) => (n === 2 ? undefined : line)));
    eachTool(good, `printf '%s' "$1" | sed '$d'`, (_, v) => { const last = lines(v ?? "").length; return mapLines(v ?? "", (line, n) => (n === last ? undefined : line)); });
  });
  test("head -n", () => eachTool(counts, `printf '%s' "$1" | head -n "$2"`, (_, v, n) => firstLines(v, Number(n))));
  test("tail -n", () => eachTool(crossed(texts, ["0", "1", "2", "3", "9"]), `printf '%s' "$1" | tail -n "$2"`, (_, v, n) => lastLines(v, Number(n))));
  test("tail -n +", () => eachTool(crossed(texts, ["0", "1", "2", "3", "9"]), `printf '%s' "$1" | tail -n "+$2"`, (_, v, n) => fromLine(v, Number(n))));
  test("wc -l", () => eachTool(texts.map((v) => [v]), `printf '%s' "$1" | wc -l`, (_, v) => `${String(countLines(v ?? "")).padStart(8)}\n`));
  test("paste -s", () => {
    eachTool(crossed(texts.filter((v) => !/[\udc80-\udcff]/.test(v) && (v === "" || v.endsWith("\n"))), [",", " ", ", ", "|"]), `printf '%s' "$1" | paste -sd"$2" -`, (_, v, sep) => joinWith(lines(v), sep));
  });
});

describe("SORT", () => {
  const words = ["a", "B", "b", "A", "ab", "a b", "a-b", "_x", "é", "e", "E", "É", "f", "z", "Z", "10", "9", "1", "01", "-3", "2.5", "2.50", " 7", "", "zé", "ze", "ß", "ss", "€", "日本", "😀", "a\tb", "x 2", "x 10", "a日", "日a", "a日本", "日b", "Æ", "ae", "œ", "co-op", "coop", "a.b", "0", "-0", "+5", ".5", "abc12", "１", "½"];
  const texts = [...some(7, 160, (pick, below) => [Array.from({ length: 2 + below(9) }, () => pick(words)).join("\n") + pick(["", "\n"])]), [`a\n${BAD}\nb`], [""], ["\n"]];
  test("sort", () => eachTool(texts, `printf '%s' "$1" | sort`, (loc, v) => sortLines(loc, v ?? "")));
  test("sort -u", () => eachTool(texts, `printf '%s' "$1" | sort -u`, (loc, v) => sortLines(loc, v ?? "", { unique: true })));
  test("sort -n", () => eachTool(texts, `printf '%s' "$1" | sort -n`, (loc, v) => sortLines(loc, v ?? "", { numeric: true })));
  test("sort -n -u", () => eachTool(texts, `printf '%s' "$1" | sort -nu`, (loc, v) => sortLines(loc, v ?? "", { numeric: true, unique: true })));
  test("sort by keys", () => {
    const cells = ["a", "b", "B", "10", "9", "2", "", "é", "x y", "-1"];
    for (const [options, kit] of [
      ["-n -k1,1", { numeric: true, keys: ["1,1"] }], ["-n -k1,1 -k2,2 -k3,3", { numeric: true, keys: ["1,1", "2,2", "3,3"] }], ["-t: -k1,1 -k2,2n -u", { sep: ":", keys: ["1,1", "2,2n"], unique: true }],
      ["-s -t: -k2,2", { stable: true, sep: ":", keys: ["2,2"] }], ["-t: -k2", { sep: ":", keys: ["2"] }], ["-k2", { keys: ["2"] }], ["-k2,2nr -k1,1", { keys: ["2,2nr", "1,1"] }], ["-t: -k3,3r", { sep: ":", keys: ["3,3r"] }],
      ["-k2b,2", { keys: ["2b,2"] }], ["-s -k1.2,1.3", { stable: true, keys: ["1.2,1.3"] }],
    ] as const) {
      const mark = options.includes("-t:") ? ":" : " ";
      const rows = some(options.length, 80, (pick, below) => [Array.from({ length: 2 + below(7) }, () => Array.from({ length: 1 + below(4) }, () => pick(cells)).join(mark)).join("\n")]);
      eachTool(rows, `printf '%s' "$1" | sort ${options}`, (loc, v) => sortLines(loc, v ?? "", kit));
    }
  });
  test("[[ a < b ]] and [ a \\< b ]", () => {
    const pairs = [...some(11, 300, (pick) => [pick(words), pick(words)]), [BAD, "a"], ["a", BAD], ["é", BAD], [`${BAD}a`, `${BAD}b`], ["\ue000", "😀"], ["same", "same"]];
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
  const separators: readonly (readonly [string, string])[] = [["\\t", "\t"], ["|", "|"], [",", ","], [" \\t\\n", " \t\n"], ["| ", "| "], ["", ""], [": |", ": |"], ["\\037", "\x1f"], ["é", "é"]];
  test("read into names", () => {
    for (const [written, ifs] of separators) {
      // A `read` with an IFS of several bytes is a thing of no script, and cuts by byte in 3.2.
      if (ifs === "é") continue;
      const set = `IFS=$'${written}'`;
      eachBash(rows, `${set}
        read -r a <<< "$1"; printf '%s\\n' "$a."; read -r a b <<< "$1"; printf '%s\\n' "$a;$b"; read -r a b c d <<< "$1"; printf '%s\\n' "$a;$b;$c;$d"
        read -r -a l <<< "$1"; for w in "\${l[@]}"; do printf '<%s>' "$w"; done; printf '%s' "\${#l[@]}"`, (_, v) => {
        const list = readArray(v ?? "", ifs);
        return [`${readFields(v ?? "", ifs, 1)[0]}.`, readFields(v ?? "", ifs, 2).join(";"), readFields(v ?? "", ifs, 4).join(";"), `${list.map((one) => `<${one}>`).join("")}${list.length}`].join("\n");
      });
    }
  });
  test("an unquoted value", () => {
    for (const [written, ifs] of separators) {
      if (ifs === "é") continue;
      eachBash(rows, `set -f; IFS=$'${written}'; for w in $1; do printf '<%s>' "$w"; done; set -- $1; printf '%s' "$#"`, (_, v) => {
        const list = ifs === " \t\n" ? splitWords(v ?? "") : ifs.trim() === ifs ? splitIfs(v ?? "", ifs) : splitWords(v ?? "", ifs);
        return `${list.map((one) => `<${one}>`).join("")}${list.length}`;
      });
    }
  });
  test("the pieces before each NUL", () => {
    for (const [printed, text] of [["", ""], ["a\\0b\\0", "a\0b\0"], ["a\\0b", "a\0b"], ["\\0\\0", "\0\0"], ["a b\\n\\0", "a b\n\0"]] as const) {
      const said = spawnSync("/bin/bash", ["-c", `printf '${printed}' | while IFS= read -r -d '' p; do printf '<%s>' "$p"; done`]).stdout.toString();
      expect(splitNul(text).map((one) => `<${one}>`).join("")).toBe(said);
    }
  });
  test("cut -f", () => {
    const texts = [...some(23, 120, (pick, below) => [Array.from({ length: below(12) }, () => pick(["a", "é", "=", "=", "\n", "b c"])).join("")]), [`a=b\n${BAD}=c\nd=e\n`], [`x=y\na=b${BAD}=c\nd=e\n`]];
    for (const list of ["1", "2", "2-", "1-3", "4-", "-2", "1,3"]) eachTool(texts, `printf '%s' "$1" | cut -d= -f${list}`, (loc, v) => cutFields(loc, v ?? "", list, "="));
    eachTool([["a\tb\tc\nd\n"], ["a\tb"]], `printf '%s' "$1" | cut -f2`, (loc, v) => cutFields(loc, v ?? "", "2"));
  });
});

describe("FIXED TEXT", () => {
  const values = [...TEXTS, "a.b.c", "/", "a/b", "::", "a::b::c", "aaa"];
  const marks = ["/", ".", "::", "a", "é", "=", "*", "[c]", "\\", "aa", "?", "", " "];
  const pairs = crossed(values, marks);
  test("the four cuts and the two ends", () => {
    eachBash(pairs, `printf '%s;%s;%s;%s;%s;%s' "\${1%%"$2"*}" "\${1%"$2"*}" "\${1#*"$2"}" "\${1##*"$2"}" "\${1#"$2"}" "\${1%"$2"}"`, (_, v, sep) =>
      [beforeFirst(v, sep), beforeLast(v, sep), afterFirst(v, sep), afterLast(v, sep), stripPrefix(v, sep), stripSuffix(v, sep)].join(";"));
  });
  test("the two replacements, with an & and a \\ in the new text, and with nocasematch", () => {
    const cases = crossed(["", "abc", "aXbXc", "a&b", "aaa", "éaé", "*a*", `a${BAD}a`, "a\\b", "ABCabc"], ["a", "X", "aa", "*", "é", "&", "\\", "b", ""], ["", "&", "\\&", "\\\\&", "<&&>", "\\n", "\\\\", "$&", "é", "x\\"]);
    for (const nocase of [false, true]) {
      eachBash(cases, `r=$3; printf '%s;%s' "\${1/"$2"/$r}" "\${1//"$2"/$r}"`, (loc, v, old, by) => `${replaceFirst(loc, v, old, by)};${replaceAll(loc, v, old, by)}`, { nocase });
    }
  });
  test("trimming", () => {
    const cases = [...TEXTS, "  a  ", " \t a b \t ", "\n\n a \n", "\u00a0a\u00a0", "\u3000a", "   ", "--a-b--", `${BAD} `, " \x0b\fa"].map((v) => [v]);
    for (const [shell, set] of [["[:space:]", "[:space:]"], [" $'\\t'", " \t"], ["\" \"", " "], ["[:blank:]-", "[:blank:]-"], ["[:cntrl:]", "[:cntrl:]"]] as const) {
      eachBash(cases, `a="\${1#"\${1%%[!${shell}]*}"}"; b="\${1%"\${1##*[!${shell}]}"}"; c="\${a%"\${a##*[!${shell}]}"}"; printf '%s;%s;%s' "$a" "$b" "$c"`, (loc, v) =>
        [trimStart(loc, v ?? "", set), trimEnd(loc, v ?? "", set), trim(loc, v ?? "", set)].join(";"));
    }
  });
});

describe("TR", () => {
  const texts = [...TEXTS, "Hello World\n", "aabbcc  dd", "ÀÉ éà ß Σς", "a-b_c.d:9", "x\ny\n\nz\n", "()\"'`"];
  test("one character for another, and what is not in the set", () => {
    for (const [from, to] of [
      ["[:upper:]", "[:lower:]"], ["[:lower:]", "[:upper:]"], ["\\n", " "], [",", "\\n"], ["\\t\\n", "  "], ["A-Z", "a-z"], ["\\n\\r\\t", "   "], ["\\t", "\\037"], ["\\r\\n", "  "], ["a-c", "xy"], ["abc", "x-z"], ["é", "e"], ["a", "é"], ["a[:upper:]", "b[:lower:]"],
      ["[:lower:]a", "[:upper:]b"], ["[a-c]", "<x-z>"], ["\\141", "Q"], ["a-", "xy"], ["-a", "xy"], ["\\\\", "/"], ["[:space:]", "_"],
    ] as const) eachTool(texts.map((v) => [v]), `printf '%s' "$1" | tr -- '${from}' '${to}'`, (loc, v) => translate(loc, v ?? "", from, to));
    for (const [from, to] of [["0-9\\n", "-"], ["a-z0-9", "-"], ["A-Za-z0-9._-", ":"], [" -~", "?"], ["[:alnum:]", "_"], ["[:alpha:]\\n", " "]] as const) {
      eachTool(texts.map((v) => [v]), `printf '%s' "$1" | tr -c '${from}' '${to}'`, (loc, v) => translate(loc, v ?? "", from, to, { others: true }));
      eachTool(texts.map((v) => [v]), `printf '%s' "$1" | tr -cs '${from}' '${to}'`, (loc, v) => translate(loc, v ?? "", from, to, { others: true, squeeze: true }));
    }
    for (const [from, to] of [["[:space:]", " "], [" ,", "\\n"], ["ab", "x"]] as const) eachTool(texts.map((v) => [v]), `printf '%s' "$1" | tr -s '${from}' '${to}'`, (loc, v) => translate(loc, v ?? "", from, to, { squeeze: true }));
  });
  test("-d, -cd and -s", () => {
    for (const set of [" ", "[:cntrl:]", "\\n", "\\r", "` ", "\\000-\\010\\013-\\037\\177", "[:space:][:cntrl:]", "'\"", "a-c", "é", "[:upper:]", " \\t()", "\\\\"]) {
      const each = texts.map((v) => [v, set]);
      eachTool(each, `printf '%s' "$1" | tr -d "$2"`, (loc, v, set) => drop(loc, v, set));
      eachTool(each, `printf '%s' "$1" | tr -cd "$2"; printf .`, (loc, v, set) => `${keepOnly(loc, v, set)}.`);
      eachTool(each, `printf '%s' "$1" | tr -s "$2"`, (loc, v, set) => squeeze(loc, v, set));
    }
  });
});

describe("NUMBERS", () => {
  const texts = ["", "0", "5", "05", "010", "08", "-3", "+3", "- 3", " 7", "7 ", " 7 ", "\t7", "\n7", "1.5", "abc", "1a", "0x1f", "9223372036854775807", "9223372036854775808", "-9223372036854775808", "99999999999999999999", "1e3", "--1", "é", "１", "3 4", "10#08", "2#101", "16#fF", "37#1", "36#Z", "64#@_", "1#0", "65#1", "1+2", "7-10", "2*3", "7/2", "-7/2", "-7%3", "1/0", "(1+2)*3", "(1", "1+", "!5", "~5", "-(3)", "08+1", "2026-12-30", "a+1", "x", "0x", "0X1F", "0xg", "2#12"];
  test("an operand of -eq", () => {
    eachBash(texts.map((v) => [v]), `if [ "$1" -eq "$1" ]; then if [ "$1" -lt 0 ]; then printf minus; elif [ "$1" -gt 6 ]; then printf more; else printf less; fi; else printf none; fi`, (_, v) => {
      const n = int(v ?? "");
      return n === undefined ? "none" : n < 0 ? "minus" : n > 6 ? "more" : "less";
    });
  });
  test("a value in $(( ))", () => {
    // Beyond 2^53 a number of JavaScript holds only the nearest one.
    const small = texts.filter((v) => !/\d{17}/.test(v));
    eachBash(small.map((v) => [v]), `v=$1; n=$((v)) && printf '%s' "$n"`, (_, v) => String(arith(v ?? "") ?? ""));
    // The two versions differ here, and a module asks which it stands for.
    const said = BASHES.map(([, bash]) => real([[""], ["7\n"]], `v=$1; printf '%s;' "$((10#$v))"; [ "$1" -eq 7 ] && printf seven`, { locale: "C", bash }));
    expect(said).toEqual([["0;", "7;"], ["", "7;seven"]]);
    expect([arith("10#"), arith("10#7\n"), int("7\n")]).toEqual([0, 7, undefined]);
    eachBash(["8", "08", "010", "x"].map((v) => [v]), `v=$1; printf '%s' "$((10#$v))"`, (_, v) => String(arith(`10#${v}`) ?? ""));
  });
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
  test("the four cuts by a pattern", () => {
    eachBash(globCases(37, 700), `printf '%s;%s;%s;%s' "\${1#$2}" "\${1##$2}" "\${1%$2}" "\${1%%$2}"`, (loc, v, pattern) =>
      [dropStart(loc, v, pattern), dropStartLongest(loc, v, pattern), dropEnd(loc, v, pattern), dropEndLongest(loc, v, pattern)].join(";"));
  });
  test("a replacement by a pattern", () => {
    for (const nocase of [false, true]) {
      eachBash(globCases(41, 700), `r='<&>'; printf '%s;%s' "\${1/$2/$r}" "\${1//$2/$r}"`, (loc, v, pattern) => `${replaceGlob(loc, v, pattern, "<&>", { first: true })};${replaceGlob(loc, v, pattern, "<&>")}`, { nocase });
    }
  });
  test("a quoted value inside a pattern", () => {
    eachBash(crossed(["a*b", "xa*by", "a?b", "[a]", "a\\b", "a-c", "!a", "é", ""], ["a*b", "[a]", "a\\b", "?", "é", "!a", "-", ""]), `case $1 in *"$2"*) printf yes;; *) printf no;; esac; case $1 in [x"$2"]*) printf yes;; *) printf no;; esac`, (loc, v, x) =>
      (glob(loc, v, `*${quoteGlob(x)}*`) ? "yes" : "no") + (glob(loc, v, `[x${quoteGlob(x)}]*`) ? "yes" : "no"));
  });
});

/** Expressions made by chance. `awk` ones leave out what awk reads in another way. */
const PIECES: Readonly<Record<string, readonly string[]>> = {
  ere: ["a", "b", "ab", "é", ".", "[a-z]", "[^a]", "[[:alpha:]]", "[[:space:]]", "[0-9]", "a*", "b+", "a?", ".*", "(a|ab)", "(ab|a)", "(a|b)*", "(a*)(b*)", "([a-z]+)", "(a|ab)(c|bcd)?", "a{2}", "b{1,2}", "a{0,1}", "$", "^", "(^a|b$)", "()", "[]a]", "\\.", "(é|a)+", "((a)|b)+", "c", "-", " "],
  bre: ["a", "b", "é", ".", "[a-z]", "[^a]", "[[:alpha:]]", "a*", ".*", "\\(a\\)", "\\([a-z]*\\)", "\\(a*\\)\\(b*\\)", "a\\{2\\}", "b\\{1,2\\}", "+", "?", "|", "(", ")", "{", "*", "$", "^", "\\.", "\\(ab*\\)*", "c", "[]a]", "-", " "],
};
const expressions = (seed: number, count: number, kind: string): readonly (readonly string[])[] => some(seed, count, (pick, below) => [
  Array.from({ length: below(9) }, () => pick(["a", "a", "b", "b", "ab", "c", "é", "É", " ", "-", ".", "1", "bcd", "+", "😀"])).join(""),
  (below(6) === 0 ? "^" : "") + Array.from({ length: 1 + below(4) }, () => pick(PIECES[kind] ?? [])).join("") + (below(6) === 0 ? "$" : ""),
]);
const shown = (e: Expression, v: string): string => { const found = match(e, v); return found === undefined ? "none" : `${found.before}<${found.text}>${found.after}`; };
describe("EXPRESSIONS", () => {
  test("[[ =~ ]] and BASH_REMATCH", () => {
    const cases = [
      ...expressions(51, 1500, "ere"), ...crossed(["a", `a${BAD}`, BAD], ["a", ".", BAD, "[^b]"]),
      ...([["ab", "a||b"], ["b*a", "*a"], ["a{1", "a{1"], ["xa{", "a{"], ["aaa", "a{,2}"], ["aaa", "a{3,2}"], ["a]b", "[a\\]b]+"], ["tn", "\\t[\\n]"], ["x1", "\\1"], ["a)", "a)"], ["(a", "(a"], ["", ""], ["b", "[z-a]"], ["b", "[[:nope:]]"], ["b", "[b"], ["a\nb", "a.b"], ["a\nb", "^b"], ["B", "^[a-z]$"], ["é", "^[a-z]$"], ["é", "\\é"], ["a\\", "\\"], ["aaa", "a{256}"], ["a", "a**"], ["a s", "\\s"], ["ab", "\\bab"]] as const),
    ];
    const inCount = "((a)|b)+";
    expect(match(ere({ ...C, bash: { major: 3, minor: 2 } }, inCount), "ab")?.groups).toEqual(["ab", "b", ""]);
    for (const nocase of [false, true]) {
      eachBash(cases, `if [[ $1 =~ $2 ]]; then printf 'yes'; [[ $2 == *'((a)|b)+'* ]] || for g in "\${BASH_REMATCH[@]}"; do printf ';%s' "$g"; done; else printf no; fi`, (loc, v, source) => {
        const e = ere(loc, source);
        const found = match(e, v);
        expect(fits(e, v)).toBe(found !== undefined);
        if (found === undefined) return "no";
        return source.includes(inCount) ? "yes" : `yes;${found.groups.join(";")}`;
      }, { nocase });
    }
  });
  test("sed -E, once and at every place, with a group and the whole match put back", () => {
    const cases = expressions(53, 900, "ere").filter(([v, e]) => !/\//.test(`${v}${e}`));
    // A back reference to a group that is not there is a fault to sed, so each expression begins with one of its own.
    const body = `printf '%s\\n' "$1" | sed -E "s/($2)/<\\1&>/"; printf '%s\\n' "$1" | sed -E "s/($2)/<\\1>/g"`;
    eachTool(cases, body, (loc, v, source) => {
      const e = ere(loc, `(${source})`);
      if (source.startsWith("^") && source.length === 1) return `${sub(e, "<>", v).text}\n${gsub(e, "<>", v).text}\n`;
      return `${sub(e, (m) => `<${m.groups[1]}${m.text}>`, v).text}\n${gsub(e, (m) => `<${m.groups[1]}>`, v).text}\n`;
    });
  });
  test("sed with a basic expression", () => {
    const cases = expressions(57, 900, "bre").filter(([v, e]) => !/\//.test(`${v}${e}`));
    eachTool(cases, `printf '%s\\n' "$1" | sed "s/$2/<&>/"; printf '%s\\n' "$1" | sed "s/$2/<&>/g"`, (loc, v, source) => {
      const e = bre(loc, source);
      const known = spawnSync("/usr/bin/sed", [`s/${source}/<&>/`], { input: "", env: { LC_ALL: loc.ctype } }).status === 0;
      return known ? `${sub(e, (m) => `<${m.text}>`, v).text}\n${gsub(e, (m) => `<${m.text}>`, v).text}\n` : "";
    });
  }, 60_000);
  test("grep, with its own letters, -i, -x by hand, -v, -o, -c and -m, and its status", () => {
    const texts = ["foo bar\nFOO\nbar_1\n", "a b\nab\n\n", `x${BAD}y\nxy\n`, "é\nÉ\nE", "", "aab\nb", "psql \nmysqlx\n"];
    const patterns = ["foo", "\\b.", "\\bfoo\\b|o", "\\<.", "a\\>|a", "^.|\\Bo", "\\B", "\\bfoo\\b", "o\\s", "\\S+", "\\w+", "\\W", "\\d", "^$", "é", "^a|b", "x*", ".", "[^a]", "\\<b", "b\\>", "(psql|mysql)\\b", "\\ty", "xy", "\\B.", ""];
    for (const [options, nocase, not] of [["", false, false], ["-i ", true, false], ["-v ", false, true]] as const) {
      const say = (loc: Locale, v: string, source: string): string => {
        const e = ere({ ...loc, nocase }, source);
        const answer = grepLines(v, (line) => fits(e, line), { not });
        const first = grepLines(v, (line) => fits(e, line), { not, most: 1 });
        return `${answer.out}${answer.rc};${countLines(answer.out)}\n;${first.out}`;
      };
      eachTool(crossed(texts, patterns), `printf '%s' "$1" | grep ${options}-E -- "$2"; printf '%s;' $?; printf '%s' "$1" | grep ${options}-c -E -- "$2"; printf ';'; printf '%s' "$1" | grep ${options}-m1 -E -- "$2"`, say);
    }
    eachTool([...crossed(texts, patterns), ...expressions(59, 500, "ere")].filter(([, e]) => !/^\^?\$?$/.test(e ?? "")), `printf '%s' "$1" | grep -oE -- "$2"; printf '%s' $?`, (loc, v, source) => {
      const answer = grepOnly(v, ere(loc, source));
      return answer.out + (answer.rc === 1 && !accepted(source) ? "2" : String(answer.rc));
    });
    const basic = ["a\\|b", "ab\\+", "fo\\?", "^b", "*", "a*b", "\\(foo\\) b", "[[:upper:]]", "a.", "o\\{2\\}"];
    eachTool(crossed(texts, basic), `printf '%s' "$1" | grep -- "$2"; printf '%s' $?`, (loc, v, source) => { const e = bre(loc, source); const answer = grepLines(v, (line) => fits(e, line)); return answer.out + String(answer.rc); });
  });
  const accepted = (source: string): boolean => spawnSync("/usr/bin/grep", ["-E", "--", source], { input: "" }).status !== 2;
  test("grep -F: whole lines, several patterns, an empty one, -i", () => {
    const cases = crossed(["ab\nb\nAB\n", "a.b\nacb\n", "", "\n\nx\n", `é\nÉ\n${BAD}b\n`, "aéb"], ["b", "ab", "a.b", "", "x\nb", "b\n", "É", "ab\nAB", "\n"]);
    for (const [options, whole, nocase] of [["", false, false], ["-x ", true, false], ["-i ", false, true], ["-ix ", true, true]] as const) {
      eachTool(cases, `printf '%s' "$1" | grep ${options}-F -- "$2"; printf '%s' $?`, (loc, v, patterns) => { const answer = grepLines(v, fixed({ ...loc, nocase }, patterns, { whole })); return answer.out + String(answer.rc); });
    }
  });
  test("a value taken as it stands", () => {
    for (const v of ["a.b", "a*b", "[x]", "(a|b)", "a\\b", "$1^", "{2}", "é+?"]) {
      for (const e of [ere(C, `^x${quoteEre(v)}y$`), ere({ ...C, bash: { major: 3, minor: 2 } }, `^x${quoteEre(v)}y$`), awkEre(C, `^x${quoteEre(v)}y$`)]) expect([fits(e, `x${v}y`), fits(e, `x${v}zy`)]).toEqual([true, false]);
    }
  });
  test("what grep has and the kit does not is said, not guessed", () => {
    for (const source of ["(a)\\1", "a+?", "(?:a)"]) expect(() => ere(C, source)).toThrow("the kit does not hold");
  });
  test("a long text costs a time that grows with its length alone", () => {
    const long = `${"a b ".repeat(50_000)}end`;
    const start = performance.now();
    expect(gsub(ere(C, "(a|a b) "), "", long).text).toBe("end");
    expect(shown(ere(C, "[a ]+(b|b end)"), long).length).toBe(long.length + 2);
    expect(match(ere(C, "(.*) (e|en)(nd|d)"), long)?.groups.slice(2)).toEqual(["en", "d"]);
    expect(performance.now() - start).toBeLessThan(20_000);
  });
});

// ---- printf.ts

describe("PRINTF", () => {
  test("%d and its kin", () => {
    const numbers = ["0", "3", "-3", "42", "12345", "255", "-1", "1735600000", "9007199254740991"];
    eachBash(numbers.map((n) => [n]), `printf '%d;%02d;%05d;%3d;%03o;%08x;%04x;%o' "$1" "$1" "$1" "$1" "$1" "$1" "$1" "$1"`, (_, v) => {
      const n = Number(v);
      return [fmtInt(n), fmtInt(n, { width: 2, zero: true }), fmtInt(n, { width: 5, zero: true }), fmtInt(n, { width: 3 }), fmtInt(n, { width: 3, zero: true, base: 8 }), fmtInt(n, { width: 8, zero: true, base: 16 }), fmtInt(n, { width: 4, zero: true, base: 16 }), fmtInt(n, { base: 8 })].join(";");
    });
  });
  const reals = ["0", "0.25", "0.35", "0.5", "1.5", "2.5", "-0.25", "1.005", "123.456", "99.95", "999999.5", "1e10", "1e21", "1e-5", "0.0001", "0.00001234", "123456789", "1e100", "1e23", "5e-324", "1.7976931348623157e308", "0.1", "-7.05", "1048576", "3.14159265358979", "100000", "1000000", "0.000099999995", "inf", "-inf", "nan", "-0.0001", "9.5", "0.045"];
  const number = (v: string): number => Number(v.replace("inf", "Infinity").replace("nan", "NaN"));
  test("%f", () => {
    eachBash(reals.map((n) => [n]), `printf '%.0f;%.1f;%.2f;%.3f;%.10f' "$1" "$1" "$1" "$1" "$1"`, (_, v) => [0, 1, 2, 3, 10].map((places) => fmtFixed(number(v ?? ""), places)).join(";"));
  });
  test("%g", () => {
    eachBash([...reals, ...some(61, 300, (_, below) => [`${below(100000)}${below(100000)}e${below(40) - 25}`]).flat()].map((n) => [n]), `printf '%g;%.3g;%.10g;%.1g;%.17g;%.0g' "$1" "$1" "$1" "$1" "$1" "$1"`, (_, v) =>
      [6, 3, 10, 1, 17, 0].map((digits) => fmtGeneral(number(v ?? ""), digits)).join(";"));
  });
  test("%s with a width", () => {
    eachBash(crossed(TEXTS, ["0", "1", "4", "12"]), `printf "%-$2s|%$2s|%*s" "$1" "$1" "$2" "$1"`, (_, v, width) => [padEnd(v, Number(width)), padStart(v, Number(width)), padStart(v, Number(width))].join("|"));
  });
  test("%q", () => {
    const single = Array.from({ length: 127 }, (_, i) => String.fromCharCode(i + 1));
    const cases = [...TEXTS, ...single, ...single.map((c) => `a${c}b`), "~", "a~b", "#a", "a#b", "a b'c", "it's", "a\nb'c\\d", "a\x01\x1b'\"é", "é\n", `a${BAD}b`, `é${BAD}`, "\u0085", "\u200b", "€ x", "{a,b}", "a=b", "a:~b", "=~", "=~a"].map((v) => [v]);
    eachBash(cases, `printf '%q' "$1"`, (loc, v) => quoteForShell(loc, v ?? ""));
  });
});
