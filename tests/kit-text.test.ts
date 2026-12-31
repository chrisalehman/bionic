// The kit's text and patterns, held to the programs they stand for: each case is given to the real bash, tr, cut, sort, sed or
// grep of this Mac and to the kit, in three locales, and the bytes that come back are compared. Cases are written out where
// an edge is known, and made by a fixed sequence of chance where only many of them would find one.
import "./preload.ts";
import { describe, expect, setDefaultTimeout, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { asTool, CRASH, exit, Exit, pipeStatus } from "../payload/ts/kit/codes.ts";
import { thisShell } from "../payload/ts/kit/out.ts";
import {
  awkEre, bre, dropEnd, dropEndLongest, dropStart, dropStartLongest, ere, type Expression, fixed, glob, grepLines, grepOnly, gsub, match, quoteEre, quoteGlob, replaceGlob, sedBre, sedEre, sub,
  test as fits,
} from "../payload/ts/kit/pattern.ts";
import { fmtFixed, fmtGeneral, fmtInt, padEnd, padStart, quoteForShell } from "../payload/ts/kit/printf.ts";
import {
  afterFirst, afterLast, arith, bashLocale, beforeFirst, beforeLast, bytes, C, chars, cksum, compare, compareBytes, countLines, cutChars, cutFields, drop, echo, firstBytes, firstLines,
  fromByte, fromLine, int, joinWith, keepOnly, lastBytes, lastLines, lines, type Locale, mapLines, readArray, readFields, readLines, replaceAll, replaceFirst, sha256, sliceChars, sortLines,
  splitIfs, splitNul, splitWords, squeeze, stopStatus, stripPrefix, stripSuffix, toolLocale, translate, trim, trimEnd, trimStart, withLocale,
} from "../payload/ts/kit/text.ts";
import { enter } from "../payload/ts/main.ts";
import type { BashVersion, LocaleName, Shell } from "../payload/ts/shapes.ts";
import { BAD, BASHES, crossed, eachBash, eachTool, orStops, real, some, stopping, TEXTS } from "./real.ts";

setDefaultTimeout(180_000);

// ---- text.ts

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

  test("with no name set, bash 5.3 takes the language of the Mac, and 3.2 and every tool take C", () => {
    for (const { path, version } of BASHES) {
      const sort = spawnSync(path, ["-c", "printf 'B\\na\\n' | sort"], { env: { PATH: "/usr/bin:/bin" } }).stdout.toString();
      expect(sortLines(toolLocale(shell({}, {}, version)), "B\na\n")).toBe(sort);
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
    eachBash(crossed(["-e", "-E", "-eE", "-Ee", "-eEe", "-n", "-nE", "x"], ["-e", "-E", "-n", "-z", ""]), `echo "$1" "$2" 'a\\tb'`, (_, a, b) => echo(a ?? "", b ?? "", "a\\tb"));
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
        read -r -a l <<< "$1"; for w in "\${l[@]}"; do printf '<%s>' "$w"; done; printf '%s' "\${#l[@]}"`, (_, v) => {
        const list = readArray(v ?? "", ifs);
        return [`${readFields(v ?? "", ifs, 1)[0]}.`, readFields(v ?? "", ifs, 2).join(";"), readFields(v ?? "", ifs, 4).join(";"), `${list.map((one) => `<${one}>`).join("")}${list.length}`].join("\n");
      });
    }
  });
  test("an unquoted value", () => {
    for (const [written, ifs] of separators) {
      eachBash(rows, `set -f; IFS=$'${written}'; for w in $1; do printf '<%s>' "$w"; done; set -- $1; printf '%s' "$#"`, (_, v) => {
        const list = ifs === " \t\n" ? splitWords(v ?? "") : ifs.trim() === ifs ? splitIfs(v ?? "", ifs) : splitWords(v ?? "", ifs);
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
      const cuts: Readonly<Record<string, (sep: string) => unknown>> = {
        "IFS": (sep) => readFields("a b", sep, 2), "IFS of a list": (sep) => readArray("a b", sep), "IFS of a value": (sep) => splitIfs("a b", sep), "IFS of words": (sep) => splitWords("", sep),
        "cut": (sep) => cutFields(C, "a b\n", "1", sep), "sort": (sep) => sortLines(C, "a b\n", { sep, keys: ["1,1"] }), "paste": (sep) => joinWith(["a", "b"], sep),
      };
      for (const [name, cut] of Object.entries(cuts)) {
        expect(() => cut(mark), name).toThrow(`the kit does not hold a separator outside ASCII: ${mark}`);
        expect(() => cut("|"), name).not.toThrow();
      }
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
      if (!shell.startsWith("[:")) continue;
      const lines = cases.filter(([v]) => v?.includes("\n") === false);
      for (const [script, cut] of [[`s/^[${shell}]*//`, trimStart], [`s/[${shell}]*$//`, trimEnd]] as const) {
        eachTool(lines, orStops(`printf '%s' "$1" | sed '${script}'`), (loc, v) => stopping(() => cut(loc, v ?? "", set)));
      }
    }
  });
});

describe("TR", () => {
  const texts = [...TEXTS, "Hello World\n", "aabbcc  dd", "ÀÉ éà ß Σς", "a-b_c.d:9", "x\ny\n\nz\n", "()\"'`", "\x01\x02\x03\x04a"];
  test("one character for another, and what is not in the set", () => {
    for (const [from, to] of [
      ["[:upper:]", "[:lower:]"], ["[:lower:]", "[:upper:]"], ["\\n", " "], [",", "\\n"], ["\\t\\n", "  "], ["A-Z", "a-z"], ["\\n\\r\\t", "   "], ["\\t", "\\037"], ["\\r\\n", "  "], ["a-c", "xy"], ["abc", "x-z"], ["é", "e"], ["a", "é"], ["a[:upper:]", "b[:lower:]"],
      ["[:lower:]a", "[:upper:]b"], ["[a-c]", "<x-z>"], ["\\141", "Q"], ["a-", "xy"], ["-a", "xy"], ["\\\\", "/"], ["[:space:]", "_"],
    ] as const) eachTool(texts.map((v) => [v]), `printf '%s' "$1" | tr -- '${from}' '${to}'`, (loc, v) => translate(loc, v ?? "", from, to));
    for (const [from, to] of [["0-9\\n", "-"], ["b-y", "1234"], ["[:alnum:]\\n", "\\t+"], ["a-z0-9", "-"], ["A-Za-z0-9._-", ":"], [" -~", "?"], ["[:alnum:]", "_"], ["[:alpha:]\\n", " "]] as const) {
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
    const said = BASHES.map(({ path: bash }) => real([[""], ["7\n"]], `v=$1; printf '%s;' "$((10#$v))"; [ "$1" -eq 7 ] && printf seven`, { locale: "C", bash }));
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
  sedEre: ["a", "b", "é", ".", "[^a]", "a*", "b+", "(a|ab)", "(a|b)*", "$", "^", "\\t", "[\\t]", "\\x41", "\\s", "\\w", "\\b", "\\<", "\\d", "\\.", "a**", "a+?", "(b", "[a", "[[:nope:]]"],
  sedBre: ["a", "b", "é", ".", "[^a]", "a*", "\\(a\\)", "\\(ab*\\)*", "$", "^", "\\t", "\\s", "\\|", "\\+", "\\?", "a\\+", "a\\{2\\}", "\\{", "+", "|", "*", "\\.", "\\(b"],
  bre: ["a", "b", "é", ".", "[a-z]", "[^a]", "[[:alpha:]]", "a*", ".*", "\\(a\\)", "\\([a-z]*\\)", "\\(a*\\)\\(b*\\)", "a\\{2\\}", "b\\{1,2\\}", "+", "?", "|", "(", ")", "{", "*", "$", "^", "\\.", "\\(ab*\\)*", "c", "[]a]", "-", " "],
};
const expressions = (seed: number, count: number, kind: string): readonly (readonly string[])[] => some(seed, count, (pick, below) => [
  Array.from({ length: below(9) }, () => pick(["a", "a", "b", "b", "ab", "c", "é", "É", " ", "-", ".", "1", "bcd", "+", "*", "|", "😀"])).join(""),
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
    const cases = [...expressions(53, 900, "ere"), ...expressions(54, 500, "sedEre"), ...withBad].filter(([v, e]) => !/\//.test(`${v}${e}`));
    // A back reference to a group that is not there is a fault to sed, so each expression begins with one of its own.
    const body = `printf '%s\\n' "$1" | sed -E "s/($2)/<\\1&>/" && printf '%s\\n' "$1" | sed -E "s/($2)/<\\1>/g"`;
    eachTool(cases, orStops(body), (loc, v, source) => stopping(() => {
      const e = sedEre(loc, `(${source})`);
      if (source.startsWith("^") && source.length === 1) return `${sub(e, "<>", v).text}\n${gsub(e, "<>", v).text}\n`;
      return `${sub(e, (m) => `<${m.groups[1]}${m.text}>`, v).text}\n${gsub(e, (m) => `<${m.groups[1]}>`, v).text}\n`;
    }));
    eachTool([["a\nb"], ["a\nc"], ["ab\nd"]], `printf '%s\\n' "$1" | sed -E 'N;s/a\\nb|b\\n/X/'`, (loc, v) => `${sub(sedEre(loc, "a\\nb|b\\n"), "X", v ?? "").text}\n`);
  });
  const withBad = crossed(["a", `a${BAD}`, BAD, "\ta", "sA"], ["a", ".", BAD, "x"]);
  test("sed with a basic expression", () => {
    const cases = [...expressions(57, 900, "bre"), ...expressions(58, 500, "sedBre"), ...withBad].filter(([v, e]) => !/\//.test(`${v}${e}`));
    eachTool(cases, orStops(`printf '%s\\n' "$1" | sed "s/$2/<&>/" && printf '%s\\n' "$1" | sed "s/$2/<&>/g"`), (loc, v, source) => stopping(() => {
      const e = sedBre(loc, source);
      return `${sub(e, (m) => `<${m.text}>`, v).text}\n${gsub(e, (m) => `<${m.text}>`, v).text}\n`;
    }));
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
    eachTool([...crossed(texts, patterns), ...expressions(59, 500, "ere")].filter(([, e]) => !/^\^?\$?$/.test(e ?? "")), `printf '%s' "$1" | grep -oE -- "$2"; printf '%s' $?`, (loc, v, source) => stopping(() => {
      const answer = grepOnly(v, ere(loc, source));
      return answer.out + String(answer.rc);
    }, "2"));
    const basic = ["a\\|b", "ab\\+", "fo\\?", "^b", "*", "a*b", "\\(foo\\) b", "[[:upper:]]", "a.", "o\\{2\\}", "[a", "\\(a", "a**", "o\\{2", BAD];
    eachTool(crossed(texts, basic), `printf '%s' "$1" | grep -- "$2"; printf '%s' $?`, (loc, v, source) => stopping(() => { const e = bre(loc, source); const answer = grepLines(v, (line) => fits(e, line)); return answer.out + String(answer.rc); }, "2"));
  });
  test("grep -F: whole lines, several patterns, an empty one, -i", () => {
    const cases = crossed(["ab\nb\nAB\n", "a.b\nacb\n", "", "\n\nx\n", `é\nÉ\n${BAD}b\n`, "aéb"], ["b", "ab", "a.b", "", "x\nb", "b\n", "É", "ab\nAB", "\n", BAD]);
    for (const [options, whole, nocase] of [["", false, false], ["-x ", true, false], ["-i ", false, true], ["-ix ", true, true]] as const) {
      eachTool(cases, `printf '%s' "$1" | grep ${options}-F -- "$2"; printf '%s' $?`, (loc, v, patterns) => stopping(() => { const answer = grepLines(v, fixed({ ...loc, nocase }, patterns, { whole })); return answer.out + String(answer.rc); }, "2"));
    }
  });
  test("a value taken as it stands", () => {
    for (const v of ["a.b", "a*b", "[x]", "(a|b)", "a\\b", "$1^", "{2}", "é+?"]) {
      for (const e of [ere(C, `^x${quoteEre(v)}y$`), ere({ ...C, bash: { major: 3, minor: 2 } }, `^x${quoteEre(v)}y$`), sedEre(C, `^x${quoteEre(v)}y$`), awkEre(C, `^x${quoteEre(v)}y$`)]) expect([fits(e, `x${v}y`), fits(e, `x${v}zy`)]).toEqual([true, false]);
    }
  });
  test("what grep and sed have and the kit does not is said, not guessed", () => {
    for (const source of ["(a)\\1", "a+?", "(?:a)"]) expect(() => ere(C, source)).toThrow("the kit does not hold");
    for (const source of ["(a)\\1", "\\x4", ""]) expect(() => sedEre(C, source)).toThrow("the kit does not hold");
    expect(() => sedBre(C, "\\(a\\)\\1")).toThrow("the kit does not hold");
  });
  test("a long text costs a time that grows with its length alone", () => {
    const long = `${"a b ".repeat(50_000)}end`;
    const start = performance.now();
    expect(gsub(sedEre(C, "(a|a b) "), "", long).text).toBe("end");
    expect(shown(ere(C, "[a ]+(b|b end)"), long).length).toBe(long.length + 2);
    expect(match(ere(C, "(.*) (e|en)(nd|d)"), long)?.groups.slice(2)).toEqual(["en", "d"]);
    expect(performance.now() - start).toBeLessThan(20_000);
  });
});

// ---- where a tool stops

describe("STOPS", () => {
  const texts = ["", "a", "ab\nb\nc\n", "ab\nb", `ab\na${BAD}\nb\n`, `${BAD}\nab\n`, `b\nab\n${BAD}`, "é\nb\n"];
  test("sed gives the lines before the bad one and 1; with an expression it refuses, nothing and 1, with no line to read too", () => {
    const cases = crossed(texts, ["b", "(b", "[b", "é"]);
    const program = (change: (e: Expression<"sedEre">, line: string, n: number) => string | undefined) => (loc: Locale, v: string, source: string): string => {
      const { out, rc } = asTool((print) => {
        const e = sedEre(loc, source);
        print(mapLines(v, (line, n) => change(e, line, n)));
      });
      return out + String(rc);
    };
    eachTool(cases, `printf '%s' "$1" | sed -E "s/$2/<&>/"; printf '%s' $?`, program((e, line) => sub(e, (m) => `<${m.text}>`, line).text));
    eachTool(cases, `printf '%s' "$1" | sed -E "/$2/d"; printf '%s' $?`, program((e, line) => (fits(e, line) ? undefined : line)));
    eachTool(cases, `printf '%s' "$1" | sed -E "2,\\$s/$2/<&>/"; printf '%s' $?`, program((e, line, n) => (n < 2 ? line : sub(e, (m) => `<${m.text}>`, line).text)));
  });
  test("grep refuses an expression with 2 and prints nothing, and its own 0 and 1 come through", () => {
    eachTool(crossed(texts, ["b", "(b", "[b", "é", "q", BAD]), `printf '%s' "$1" | grep -E -- "$2"; printf '%s' $?`, (loc, v, source) => {
      const { out, rc } = asTool((print) => {
        const e = ere(loc, source);
        const found = grepLines(v, (line) => fits(e, line));
        print(found.out);
        return found.rc;
      });
      return out + String(rc);
    });
  });
  test("the status of sort, cut and tr", () => {
    const each = texts.map((v) => [v]);
    eachTool(each, `printf '%s' "$1" | sort; printf '%s' $?`, (loc, v = "") => sortLines(loc, v) + String(stopStatus(loc, v, "sort")));
    eachTool(each, `printf '%s' "$1" | cut -c1; printf '%s' $?`, (loc, v = "") => cutChars(loc, v, "1") + String(stopStatus(loc, v, "cut")));
    eachTool(each, `printf '%s' "$1" | cut -da -f2; printf '%s' $?`, (loc, v = "") => cutFields(loc, v, "2", "a") + String(stopStatus(loc, v, "cut")));
    eachTool(each, `printf '%s' "$1" | tr a x; printf '%s' $?`, (loc, v = "") => translate(loc, v, "a", "x") + String(stopStatus(loc, v, "tr")));
  });
  test("a pipe reads each part's status by the option, and goes on with what a part had printed", () => {
    for (const pipefail of [false, true]) {
      const st: Shell = { ...thisShell(), options: { ...thisShell().options, pipefail } };
      eachTool(crossed(texts, ["b", "(b"]), `${pipefail ? "set -o pipefail; " : ""}printf '%s' "$1" | sed -E "s/$2/<&>/" | cut -c1-2 | tr a x; printf '%s' $?`, (loc, v, source) => {
        const changed = asTool((print) => { const e = sedEre(loc, source); print(mapLines(v, (line) => sub(e, (m) => `<${m.text}>`, line).text)); });
        const short = cutChars(loc, changed.out, "1-2");
        return translate(loc, short, "a", "x") + String(pipeStatus(st, 0, changed.rc, stopStatus(loc, changed.out, "cut"), stopStatus(loc, short, "tr")));
      });
    }
  });
  test("what is no stop goes through: a refusal of the kit, the end of the script, and a fault", () => {
    expect(() => asTool(() => { sedEre(C, "(a)\\1"); })).toThrow("the kit does not hold");
    expect(() => asTool(() => exit(4))).toThrow(Exit);
    expect(() => asTool(() => { throw new Error("broken"); })).toThrow("broken");
  });
  test("a stop that nothing takes ends the program with 99, and says which tool stopped", async () => {
    const heard = { out: "", err: "" };
    const st = { ...thisShell(), out: (text: string) => { heard.out += text; }, err: (text: string) => { heard.err += text; } };
    const door = (st: Shell & { out(text: string): void }): string => {
      st.out("before\n");
      return mapLines("ok\n", (line) => sub(sedEre(C, "(a"), "", line).text);
    };
    const rc = await enter(new Map([["a", door]]), ["a", "a", "3.2", "7"], st);
    expect({ rc, out: heard.out, err: heard.err.split("\n")[0] }).toEqual({ rc: CRASH, out: "before\n", err: "bionic: sed stops at the expression '(a', which it refuses, and the kit with it: the program is not run by asTool" });
    expect(CRASH).toBe(99);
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
