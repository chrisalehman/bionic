// awk's own ways: fields, bytes, numbers that are text, and its array. A main loop is `for (const line of lines(text))`,
// and `print` ends with a newline whatever the input did.
import { awkEre, type Expression, gsub, match } from "./pattern.ts";
import { fmtGeneral } from "./printf.ts";
import { bytes, byteText, C, compare, decode, encode, fromByteText, isWide, type Locale, lowerOf, upperOf } from "./text.ts";

// ---- fields

/** Pieces counted from 1. One that is not there is an empty text. */
export interface Cells {
  /** `NF`, or what `split` gives. */
  readonly n: number;
  get(i: number): string;
}
function cells(list: readonly string[]): Cells {
  return { n: list.length, get: (i) => list[i - 1] ?? "" };
}
/**
 * `$1 … $NF` of a line. A `sep` of one blank, as with no `-F`, is any run of blanks, the ends trimmed; any other single
 * character is itself, `|` too, and a newline beside it; an empty one parts every byte; a longer one is an expression, given as
 * `awkEre(…)` where the locale counts in it. `-F` reads its escapes first, so `-F'\\|'` is `awkVar("\\\\|")`. An empty line has no field.
 */
export function fields(line: string, sep: string | Expression = " "): Cells {
  if (line === "") return cells([]);
  if (sep === " ") return cells(line.split(/[ \t\n]+/).filter((one) => one !== ""));
  if (typeof sep === "string" && bytes(sep) === 1) return cells(line.replaceAll("\n", () => sep).split(sep));
  if (sep === "") return cells([...byteText(line)].map(fromByteText));
  // No text of awk's holds a NUL. A match of nothing parts nothing.
  return cells(gsub(typeof sep === "string" ? awkEre(C, sep) : sep, (m) => (m.text === "" ? "" : "\0"), line).text.split("\0"));
}
/** `n = split(text, a, sep)`: the same kinds of `sep`; an empty text gives none. */
export function awkSplit(text: string, sep?: string | Expression): Cells {
  return fields(text, sep);
}
/** `$i = v; print`: the line put together again with `ofs`, empty fields added when `i` is past the end. */
export function setField(cells: Cells, i: number, v: string, ofs = " "): string {
  return Array.from({ length: Math.max(cells.n, i) }, (_, at) => (at + 1 === i ? v : cells.get(at + 1))).join(ofs);
}

// ---- places, in bytes. `length(v)` is `bytes(v)`.

/** `substr(v, m[, n])`: from 1; a start below 1 is 1 and the length stays, a fraction is cut off, and a character may be cut in two. */
export function awkSubstr(v: string, m: number, n = Infinity): string {
  const from = Math.max(Math.trunc(m), 1) - 1;
  return fromByteText(byteText(v).slice(from, from + Math.max(Math.trunc(n), 0)));
}
/** `index(v, part)`: 0 when it is not there. An empty `part` is at 1 of every text but the empty one. */
export function awkIndex(v: string, part: string): number {
  return v === "" ? 0 : byteText(v).indexOf(byteText(part)) + 1;
}
/** `match(v, e)`: 0 and -1 when it does not fit. */
export function awkMatch(v: string, e: Expression): { readonly RSTART: number; readonly RLENGTH: number } {
  const found = match(e, v);
  return found === undefined ? { RSTART: 0, RLENGTH: -1 } : { RSTART: bytes(found.before) + 1, RLENGTH: bytes(found.text) };
}
/** `tolower(v)`: beyond ASCII too in a UTF-8 locale. */
export function awkLower(loc: Locale, v: string): string {
  return inCase(loc, v, lowerOf);
}
/** `toupper(v)` */
export function awkUpper(loc: Locale, v: string): string {
  return inCase(loc, v, upperOf);
}
function inCase(loc: Locale, v: string, other: (loc: Locale, c: number) => number): string {
  const to = (text: string): string => [...text].map((char) => String.fromCodePoint(other(loc, char.codePointAt(0) ?? 0))).join("");
  return isWide(loc) ? to(v) : fromByteText(to(byteText(v)));
}
/** `sprintf("%c", n)` of a number: one byte; nothing for 256 and its multiples, though 0 is a NUL. */
export function awkChar(n: number): string {
  const byte = Math.trunc(n) & 255;
  return byte === 0 && Math.trunc(n) !== 0 ? "" : decode(Uint8Array.of(byte));
}
/** New text for `sub` and `gsub` that is a value of the program: a `&` in it is the match, `\\&` a plain one. */
export function awkBy(v: string): (m: { readonly text: string }) => string {
  // Two `\` before a `&` are one and the match, three are one and a plain `&`; before anything else a `\` is itself.
  return (m) => v.replace(/\\\\\\&|\\\\&|\\\\|\\&|&/g, (form) => ({ "\\\\\\&": "\\&", "\\\\&": `\\${m.text}`, "\\&": "&", "&": m.text })[form] ?? form);
}

// ---- values

/** `-v x="$v"`: `\t`, `\n`, `\\` and octal codes in it become characters, and any other `\` goes. A value from ENVIRON does not go through this. */
export function awkVar(v: string): string {
  if (!v.includes("\\")) return v;
  const letters: Readonly<Record<string, string>> = { a: "\x07", b: "\b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\v" };
  return fromByteText(byteText(v).replace(/\\(?:([0-7]{1,3})|([^]))/g, (_, octal: string | undefined, letter: string) =>
    octal === undefined ? letters[letter] ?? letter : String.fromCharCode(Number.parseInt(octal, 8) & 255)));
}
/** What a text starts with as a number, and what stands behind it. */
function leading(v: string): readonly [number, string] | undefined {
  const [all, minus, hex, part = "", power = "0", plain, word] =
    /^[ \t\n\v\f\r]*(?:(-)|\+)?(?:0[xX]([0-9a-fA-F]+)(?:\.([0-9a-fA-F]*))?(?:[pP]([-+]?[0-9]+))?|((?:[0-9]+\.?[0-9]*|\.[0-9]+)(?:[eE][-+]?[0-9]+)?)|(nan(?:\([0-9A-Za-z_]*\))?|inf(?:inity)?))/i.exec(v) ?? [];
  if (all === undefined) return undefined;
  const size = hex !== undefined ? (Number(`0x${hex}`) + (part === "" ? 0 : Number(`0x${part}`) / 16 ** part.length)) * 2 ** Number(power) : plain !== undefined ? Number(plain) : /^n/i.test(word ?? "") ? NaN : Infinity;
  return [minus === undefined ? size : -size, v.slice(all.length)];
}
/** `v + 0`: the number it starts with, 0 when there is none. `0x1f` is 31, and a word that starts with `nan` or `inf` is that. */
export function awkNumber(v: string): number {
  return leading(v)?.[0] ?? 0;
}
/** A number joined to text or printed: whole ones in full, others `%.6g`. */
export function awkText(n: number): string {
  return n === 0 ? "0" : fmtGeneral(n, Number.isInteger(n) ? 30 : 6);
}
/** The number a text of the input is, when nothing but blanks stands behind it. One too large or too small to hold is a text, and so is `inf`; `-inf` and `nan` are numbers. */
function asNumber(v: string): number | undefined {
  const [n, rest = ""] = leading(v) ?? [];
  if (n === undefined || n === Infinity || !/^[ \t\n\r]*$/.test(rest)) return undefined;
  const isLost = (n === 0 && /^[^eExX]*[1-9]/.test(v)) || (n === -Infinity && !/inf/i.test(v));
  return isLost ? undefined : n;
}
/**
 * `a == b` where both came from input: as numbers when both look like one, so `1` equals `01`, else in the locale's order, where two
 * characters the locale has no place for are equal, as `✓` and `✗` in en_US.UTF-8. Where one side is a text of the program, `compare(loc, a, "x") === 0`.
 */
export function awkEqual(loc: Locale, a: string, b: string): boolean {
  return awkOrder(loc, a, b) === 0;
}
/** `a < b` where both came from input: as numbers when both look like one, else in the locale's order. */
export function awkLess(loc: Locale, a: string, b: string): boolean {
  return awkOrder(loc, a, b) < 0;
}
function awkOrder(loc: Locale, a: string, b: string): number {
  const [x, y] = [asNumber(a), asNumber(b)];
  if (x === undefined || y === undefined) return compare(loc, a, b);
  // `nan` is neither before nor behind a number, and so equal to each.
  return x < y ? -1 : x > y ? 1 : 0;
}

// ---- arrays

/** What joins `a[i, j]`. */
export const SUBSEP = "\x1c";
/**
 * awk's array. Reading an element that is not there makes it, with the value given for all such: a later `has` is true.
 * `keys` is the order of `for (k in a)` in the awk of this Mac, which the output of the shell shows.
 */
export class AwkMap<V> {
  readonly missing: V;
  readonly #values = new Map<string, V>();
  /** awk's lists of keys: a key stands in the list its hash names, the newest first; here the newest is the last. */
  #lists: string[][] = emptyLists(50);
  constructor(missing: V) {
    this.missing = missing;
  }
  /** `a[k]` */
  get(key: string): V {
    const had = this.#values.get(key);
    if (had !== undefined || this.#values.has(key)) return had ?? this.missing;
    this.set(key, this.missing);
    return this.missing;
  }
  /** `a[k] = v` */
  set(key: string, value: V): void {
    const isNew = !this.#values.has(key);
    this.#values.set(key, value);
    if (!isNew) return;
    if (this.#values.size > 2 * this.#lists.length) {
      const all = this.#lists.flatMap((list) => list.toReversed());
      this.#lists = emptyLists(4 * this.#lists.length);
      for (const one of all) this.#listOf(one).push(one);
    }
    this.#listOf(key).push(key);
  }
  /** `k in a`: makes nothing. */
  has(key: string): boolean {
    return this.#values.has(key);
  }
  /** `delete a[k]` */
  delete(key: string): void {
    if (!this.#values.delete(key)) return;
    const list = this.#listOf(key);
    list.splice(list.indexOf(key), 1);
  }
  /** `split("", a)`, `delete a` */
  clear(): void {
    this.#values.clear();
    this.#lists = emptyLists(50);
  }
  /** `for (k in a)`: the keys as they stood when the loop began. */
  keys(): readonly string[] {
    return this.#lists.flatMap((list) => list.toReversed());
  }
  #listOf(key: string): string[] {
    let hash = 0;
    for (const byte of encode(key)) hash = (Math.imul(hash, 31) + (byte > 127 ? byte - 256 : byte)) >>> 0;
    const list = this.#lists[hash % this.#lists.length];
    if (list === undefined) throw new Error("a hash names a list that is not there");
    return list;
  }
}
function emptyLists(size: number): string[][] {
  return Array.from({ length: size }, () => []);
}
