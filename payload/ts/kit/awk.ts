// awk's own ways: fields, bytes, numbers that are text, and its array. A main loop is `for (const line of lines(text))`,
// and `print` ends with a newline whatever the input did.
import type { Expression } from "./pattern.ts";
import type { Locale } from "./text.ts";
import { unwritten } from "./unwritten.ts";

// ---- fields

/** Pieces counted from 1. One that is not there is an empty text. */
export interface Cells {
  /** `NF`, or what `split` gives. */
  readonly n: number;
  get(i: number): string;
}
/**
 * `$1 … $NF` of a line. A `sep` of one blank, as with no `-F`, is any run of blanks, the ends trimmed; any other single
 * character is itself, `|` too; a longer one is an expression, given as `ere(…)`. An empty line has no field.
 */
export function fields(line: string, sep?: string | Expression): Cells {
  return unwritten("fields");
}
/** `n = split(text, a, sep)`: the same three kinds of `sep`; an empty text gives none. */
export function awkSplit(text: string, sep?: string | Expression): Cells {
  return unwritten("awkSplit");
}
/** `$i = v; print`: the line put together again with `ofs`, empty fields added when `i` is past the end. */
export function setField(cells: Cells, i: number, v: string, ofs?: string): string {
  return unwritten("setField");
}

// ---- places, in bytes. `length(v)` is `bytes(v)`.

/** `substr(v, m[, n])`: from 1; a start below 1 uses up the length, a fraction is cut off, and a character may be cut in two. */
export function awkSubstr(v: string, m: number, n?: number): string {
  return unwritten("awkSubstr");
}
/** `index(v, part)`: 0 when it is not there. */
export function awkIndex(v: string, part: string): number {
  return unwritten("awkIndex");
}
/** `match(v, e)`: 0 and -1 when it does not fit. */
export function awkMatch(v: string, e: Expression): { readonly RSTART: number; readonly RLENGTH: number } {
  return unwritten("awkMatch");
}
/** `tolower(v)`: beyond ASCII too in a UTF-8 locale. */
export function awkLower(loc: Locale, v: string): string {
  return unwritten("awkLower");
}
/** `toupper(v)` */
export function awkUpper(loc: Locale, v: string): string {
  return unwritten("awkUpper");
}
/** `sprintf("%c", n)` of a number: one byte. */
export function awkChar(n: number): string {
  return unwritten("awkChar");
}
/** New text for `sub` and `gsub` that is a value of the program: a `&` in it is the match, `\\&` a plain one. */
export function awkBy(v: string): (m: { readonly text: string }) => string {
  return unwritten("awkBy");
}

// ---- values

/** `-v x="$v"`: `\t`, `\n`, `\\` and octal codes in it become characters. A value from ENVIRON does not go through this. */
export function awkVar(v: string): string {
  return unwritten("awkVar");
}
/** `v + 0`: the number it starts with, 0 when there is none. `0x1f` is 31, and a word that starts with `nan` or `inf` is that. */
export function awkNumber(v: string): number {
  return unwritten("awkNumber");
}
/** A number joined to text or printed: whole ones in full, others `%.6g`. */
export function awkText(n: number): string {
  return unwritten("awkText");
}
/** `a == b` where both came from input: as numbers when both look like one, so `1` equals `01`. Where one side is a text of the program, `===`. */
export function awkEqual(a: string, b: string): boolean {
  return unwritten("awkEqual");
}
/** `a < b` where both came from input: as numbers when both look like one, else in the locale's order. */
export function awkLess(loc: Locale, a: string, b: string): boolean {
  return unwritten("awkLess");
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
  constructor(missing: V) {
    this.missing = missing;
  }
  /** `a[k]` */
  get(key: string): V {
    return unwritten("AwkMap.get");
  }
  /** `a[k] = v` */
  set(key: string, value: V): void {
    return unwritten("AwkMap.set");
  }
  /** `k in a`: makes nothing. */
  has(key: string): boolean {
    return unwritten("AwkMap.has");
  }
  /** `delete a[k]` */
  delete(key: string): void {
    return unwritten("AwkMap.delete");
  }
  /** `split("", a)`, `delete a` */
  clear(): void {
    return unwritten("AwkMap.clear");
  }
  /** `for (k in a)`: the keys as they stood when the loop began. */
  keys(): readonly string[] {
    return unwritten("AwkMap.keys");
  }
}
