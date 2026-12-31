// Text as the shell holds it. A string is UTF-8 text; a byte that is not UTF-8 is held as one lone surrogate,
// U+DC80 to U+DCFF, so what is read and written back keeps its bytes. bash counts characters and orders by a locale;
// most tools count bytes. Each name says which.
import { Buffer, isUtf8 } from "node:buffer";
import type { BashVersion, LocaleName, Shell } from "../shapes.ts";
import { unwritten } from "./unwritten.ts";

// ---- the locale

/** What decides characters, classes, ranges, case and order. Each function that depends on one takes it first. */
export interface Locale {
  /** LC_CTYPE as it stands in force: what a character is, `[[:alpha:]]`, upper and lower case. */
  readonly ctype: string;
  /** LC_COLLATE as it stands in force: order. An expression's `[a-z]` does not follow it: it is a to z in each locale. */
  readonly collate: string;
  /** Upper and lower case are the same: `nocasematch`, `grep -i`. */
  readonly nocase: boolean;
  /**
   * The bash that asks; not there for a tool. Under 3.2 a shell pattern's `[a-z]` follows `collate`, so `B` and `é` are in it
   * in en_US.UTF-8, `[[ a < b ]]` goes by byte, and new text put in by `${v/…}` is taken as it stands. Under 5.3 the
   * range is a to z, `[[ a < b ]]` follows `collate`, and an `&` in the new text is what was replaced.
   */
  readonly bash?: BashVersion;
}
/** `LC_ALL=C` */
export const C: Locale = { ctype: "C", collate: "C", nocase: false };
/** What bash itself obeys now: the script's own names as well as the exported ones, `nocasematch`, and its version. */
export function bashLocale(st: Shell): Locale {
  return unwritten("bashLocale");
}
/** What a program started now would obey, awk, sed, grep, tr and sort among them: exported names only. */
export function toolLocale(st: Shell): Locale {
  return unwritten("toolLocale");
}
/** `local LC_ALL=C` and its kind, for as long as `run` runs. A name already exported stays exported, so the tools obey it too. */
export function withLocale<T>(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => Promise<T>): Promise<T>;
export function withLocale<T>(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => T): T;
export function withLocale<T>(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => T): T {
  return unwritten("withLocale");
}

// ---- bytes

export function decode(bytes: Uint8Array): string {
  const all = Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (isUtf8(all)) return all.toString("utf8");
  let text = "";
  let at = 0;
  while (at < all.length) {
    const size = sequence(all, at);
    text += size === 0 ? String.fromCharCode(0xdc00 + (all[at] ?? 0)) : all.toString("utf8", at, at + size);
    at += Math.max(size, 1);
  }
  return text;
}
/** The length of the character that starts here, 0 when none does. */
function sequence(bytes: Buffer, at: number): number {
  const lead = bytes[at] ?? 0;
  const size = lead < 0x80 ? 1 : lead < 0xc2 ? 0 : lead < 0xe0 ? 2 : lead < 0xf0 ? 3 : lead < 0xf5 ? 4 : 0;
  return size > 0 && at + size <= bytes.length && isUtf8(bytes.subarray(at, at + size)) ? size : 0;
}

export function encode(text: string): Uint8Array {
  if (text.isWellFormed()) return Buffer.from(text, "utf8");
  const parts: Uint8Array[] = [];
  for (const char of text) {
    const code = char.codePointAt(0) ?? 0;
    parts.push(code >= 0xdc80 && code <= 0xdcff ? Uint8Array.of(code - 0xdc00) : Buffer.from(char, "utf8"));
  }
  return Buffer.concat(parts);
}

/** `wc -c`, awk's `length`. */
export function bytes(v: string): number {
  return unwritten("bytes");
}
/** `head -c <n>`, `printf '%.<n>s'`: a character cut in two leaves its first bytes. */
export function firstBytes(v: string, n: number): string {
  return unwritten("firstBytes");
}
/** `tail -c <n>` */
export function lastBytes(v: string, n: number): string {
  return unwritten("lastBytes");
}
/** `tail -c +<n>`: from byte `n` on, the first being 1. */
export function fromByte(v: string, n: number): string {
  return unwritten("fromByte");
}
/** `cksum`: the POSIX sum of the text's bytes, as `<sum> <size>`. It is not the sum zip uses. */
export function cksum(text: string): string {
  return unwritten("cksum");
}
/** `shasum -a 256`, the 64 digits alone. */
export function sha256(text: string): string {
  return unwritten("sha256");
}

// ---- characters

/** `${#v}`: characters, or bytes in the C locale. */
export function chars(loc: Locale, v: string): number {
  return unwritten("chars");
}
/** `${v:<from>:<count>}`: a `from` below 0 counts from the end, `${v: -3}`; with no `count`, to the end. */
export function sliceChars(loc: Locale, v: string, from: number, count?: number): string {
  return unwritten("sliceChars");
}

// ---- printing

/** `echo <word> …`: a first word such as `-n` or `-e` is an option, not text. */
export function echo(...words: readonly string[]): string {
  return unwritten("echo");
}

// ---- lines

/** The lines awk, sed, grep, sort and `for` over a file see: a last line with no newline counts, an empty text has none. */
export function lines(text: string): readonly string[] {
  return unwritten("lines");
}
/** The lines a plain `while IFS= read -r l` sees: a last line with no newline is lost. With `|| [ -n "$l" ]` it is `lines`. */
export function readLines(text: string): readonly string[] {
  return unwritten("readLines");
}
/** sed over a text: each line changed, and dropped where `change` gives undefined. A missing last newline stays missing; awk adds one. */
export function mapLines(text: string, change: (line: string, n: number) => string | undefined): string {
  return unwritten("mapLines");
}
/** `head -n <n>` */
export function firstLines(text: string, n: number): string {
  return unwritten("firstLines");
}
/** `tail -n <n>` */
export function lastLines(text: string, n: number): string {
  return unwritten("lastLines");
}
/** `tail -n +<n>` */
export function fromLine(text: string, n: number): string {
  return unwritten("fromLine");
}
/** `wc -l`: the newlines. The program pads its number to 8 places: where the shell keeps the blanks, `String(n).padStart(8)`. */
export function countLines(text: string): number {
  return unwritten("countLines");
}
/** `paste -sd<sep>`: these lines as one, with its newline; no lines give nothing at all. `"$*"` is `list.join(" ")`. */
export function joinWith(list: readonly string[], sep: string): string {
  return unwritten("joinWith");
}
/** `sort`: `keys` are the words after each `-k`, as `2,2n`, and `sep` the one after `-t`. Every line is given a newline. */
export function sortLines(loc: Locale, text: string, options?: {
  readonly unique?: boolean; readonly numeric?: boolean; readonly stable?: boolean; readonly keys?: readonly string[]; readonly sep?: string;
}): string {
  return unwritten("sortLines");
}

// ---- splitting. `read`, an unquoted value, awk and `cut` cut one line in different places: use the one the shell used.

/** So many names, so many texts. */
export type Names<N extends number, Have extends readonly string[] = readonly []> = Have["length"] extends N ? Have : Names<N, readonly [...Have, string]>;

/**
 * `IFS=<ifs> read -r a b c` on one line: a text for each name, empty when there is nothing left. Blanks, tabs and
 * newlines in `ifs` merge and are trimmed, so an empty middle field is lost; any other mark does not merge. The last
 * name takes the rest of the line. An empty `ifs` cuts nothing.
 */
export function readFields<N extends number>(line: string, ifs: string, count: N): Names<N> {
  return unwritten("readFields");
}
/** `IFS=<ifs> read -ra list` */
export function readArray(line: string, ifs: string): readonly string[] {
  return unwritten("readArray");
}
/** An unquoted `$v` under `set -f`, with a mark that is no blank: `IFS=','; set -- $v`. A last empty piece is dropped, the others stay. */
export function splitIfs(v: string, sep: string): readonly string[] {
  return unwritten("splitIfs");
}
/** An unquoted `$v` under `set -f`: `for w in $v`. Without `set -f` file names are expanded too: that is `expandWords`. */
export function splitWords(v: string, ifs?: string): readonly string[] {
  return unwritten("splitWords");
}
/** `read -r -d ''` in a loop, `find -print0`, `git … -z`: the pieces that end at a NUL. A last piece with none is lost, as `readLines` loses one. */
export function splitNul(text: string): readonly string[] {
  return unwritten("splitNul");
}
/** `cut -d<sep> -f<list>` over every line: a line with no `sep` comes back whole. */
export function cutFields(text: string, list: string, sep?: string): string {
  return unwritten("cutFields");
}
/** `cut -c<list>` over every line. */
export function cutChars(loc: Locale, text: string, list: string): string {
  return unwritten("cutChars");
}

// ---- cutting at a fixed text. A text without it comes back whole. A pattern goes to `dropStart` and its sisters.

/** `${v%%<sep>*}` */
export function beforeFirst(v: string, sep: string): string {
  return unwritten("beforeFirst");
}
/** `${v%<sep>*}` */
export function beforeLast(v: string, sep: string): string {
  return unwritten("beforeLast");
}
/** `${v#*<sep>}` */
export function afterFirst(v: string, sep: string): string {
  return unwritten("afterFirst");
}
/** `${v##*<sep>}` */
export function afterLast(v: string, sep: string): string {
  return unwritten("afterLast");
}
/** `${v#<start>}` */
export function stripPrefix(v: string, start: string): string {
  return unwritten("stripPrefix");
}
/** `${v%<end>}` */
export function stripSuffix(v: string, end: string): string {
  return unwritten("stripSuffix");
}
/**
 * `${v/<old>/<by>}`, `old` a fixed text. `by` is a value or a text with no quotes: from bash 5.2 on, an `&` in it is what was
 * replaced and `\&` a plain one. `nocasematch` counts under 5.3 and not under 3.2.
 */
export function replaceFirst(loc: Locale, v: string, old: string, by: string): string {
  return unwritten("replaceFirst");
}
/** `${v//<old>/<by>}`: the same, at every place. */
export function replaceAll(loc: Locale, v: string, old: string, by: string): string {
  return unwritten("replaceAll");
}
/** `${v#"${v%%[!<set>]*}"}`, `sed 's/^[<set>]*//'`. `set` is what stands in the brackets: `[:space:]`, ` \t`, or ` `. */
export function trimStart(loc: Locale, v: string, set: string): string {
  return unwritten("trimStart");
}
/** `${v%"${v##*[!<set>]}"}`, `sed 's/[<set>]*$//'` */
export function trimEnd(loc: Locale, v: string, set: string): string {
  return unwritten("trimEnd");
}
/** Both. */
export function trim(loc: Locale, v: string, set: string): string {
  return unwritten("trim");
}

// ---- tr, over the whole text, newlines included. The sets are tr's own text: `[:upper:]`, `a-z`, `\n`.
// In a UTF-8 locale tr stops at a byte that is no character and gives what it had: so do these.

/** `tr <from> <to>`; `-c` is `others`: every character that is not in `from`. */
export function translate(loc: Locale, text: string, from: string, to: string, options?: { readonly others?: boolean; readonly squeeze?: boolean }): string {
  return unwritten("translate");
}
/** `tr -d <set>` */
export function drop(loc: Locale, text: string, set: string): string {
  return unwritten("drop");
}
/** `tr -cd <set>` */
export function keepOnly(loc: Locale, text: string, set: string): string {
  return unwritten("keepOnly");
}
/** `tr -s <set>` */
export function squeeze(loc: Locale, text: string, set: string): string {
  return unwritten("squeeze");
}

// ---- comparing

/** Below 0, 0 or above 0: by byte, as `[ a \> b ]` always does, and `sort` under `LC_ALL=C`. */
export function compareBytes(a: string, b: string): number {
  return unwritten("compareBytes");
}
/** `[[ a < b ]]`, sort, `ls` and awk: in the locale's own order, but by byte for bash 3.2. `[ a \> b ]` is `compareBytes`, in every bash. */
export function compare(loc: Locale, a: string, b: string): number {
  return unwritten("compare");
}
/** An operand of `-eq`, `-gt` and their sisters: undefined when it is no whole number, and the test then fails whichever way it asks. */
export function int(v: string): number | undefined {
  return unwritten("int");
}
/** The value of a variable's text in `$(( ))`: an empty text is 0, `010` is eight, `10#$v` is `arith("10#" + v)`; undefined where the shell reports a fault. */
export function arith(text: string): number | undefined {
  return unwritten("arith");
}
