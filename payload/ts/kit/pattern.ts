// Patterns, in the shell's own text. A pattern is copied from the shell as it stands and means here what it meant there:
// the longest match at the first place, classes by the locale, and a shell pattern's ranges by the locale and the bash. None is written over as a JavaScript one.
import type { Answer } from "../shapes.ts";
import type { Locale } from "./text.ts";
import { unwritten } from "./unwritten.ts";

// ---- shell patterns: `*`, `?`, `[…]` and `\`

/** `case <v> in <pattern>|<pattern>)`, `[[ <v> == <pattern> ]]`: the whole text fits one. `*` and `?` take a newline and a `/`. */
export function glob(loc: Locale, v: string, ...patterns: readonly string[]): boolean {
  return unwritten("glob");
}
/** A quoted value inside a pattern: `*"$x"*` is `"*" + quoteGlob(x) + "*"`. */
export function quoteGlob(v: string): string {
  return unwritten("quoteGlob");
}
/** `${v#<pattern>}` */
export function dropStart(loc: Locale, v: string, pattern: string): string {
  return unwritten("dropStart");
}
/** `${v##<pattern>}` */
export function dropStartLongest(loc: Locale, v: string, pattern: string): string {
  return unwritten("dropStartLongest");
}
/** `${v%<pattern>}` */
export function dropEnd(loc: Locale, v: string, pattern: string): string {
  return unwritten("dropEnd");
}
/** `${v%%<pattern>}` */
export function dropEndLongest(loc: Locale, v: string, pattern: string): string {
  return unwritten("dropEndLongest");
}
/** `${v//<pattern>/<by>}`; `first` is `${v/…}`. `by` is read as in `replaceFirst`. */
export function replaceGlob(loc: Locale, v: string, pattern: string, by: string, options?: { readonly first?: boolean }): string {
  return unwritten("replaceGlob");
}

// ---- expressions

/** A POSIX expression made ready. It is made once for each text and locale, so it may be asked for inside a loop. */
export interface Expression {
  readonly source: string;
  readonly kind: "ere" | "bre";
  readonly loc: Locale;
}
/** An extended one: awk, `grep -E`, `sed -E`, `[[ =~ ]]`. `^` and `$` are the ends of the text given. */
export function ere(loc: Locale, source: string): Expression {
  return unwritten("ere");
}
/** A basic one: `grep` and `sed` with no `-E`. `\(`, `\)`, `\{` and `\}` are the special ones; `+`, `?` and `|` are themselves. */
export function bre(loc: Locale, source: string): Expression {
  return unwritten("bre");
}
/** A value inside an expression, taken as it stands. */
export function quoteEre(v: string): string {
  return unwritten("quoteEre");
}

/** One place an expression fits. `groups[0]` is `text`; a group that took no part is empty. `BASH_REMATCH` is `groups`. */
export interface Match {
  readonly before: string;
  readonly text: string;
  readonly after: string;
  readonly groups: readonly string[];
}
/** `[[ v =~ e ]]`, awk's `v ~ /e/` */
export function test(e: Expression, v: string): boolean {
  return unwritten("test");
}
/** The first place it fits, or undefined. Where a program goes on by RSTART and RLENGTH, use `awkMatch`. */
export function match(e: Expression, v: string): Match | undefined {
  return unwritten("match");
}
/** The text after a replacement and how many were made. `sed -n 's/…/…/p'` prints the line only when `n` is above 0. */
export interface Replaced {
  readonly text: string;
  readonly n: number;
}
/** `s/<e>/<by>/`, awk's `sub`. A text is put in as it stands; `&` and `\1` are a function's work: `(m) => m.groups[1] ?? ""`. */
export function sub(e: Expression, by: string | ((m: Match) => string), v: string): Replaced {
  return unwritten("sub");
}
/** `s/<e>/<by>/g`, awk's `gsub`. */
export function gsub(e: Expression, by: string | ((m: Match) => string), v: string): Replaced {
  return unwritten("gsub");
}

// ---- grep

/** The lines that pass, each with its newline, and grep's status: 0 when there is one, 1 when there is none. `most` is `-m`, `not` is `-v`. */
export function grepLines(text: string, passes: (line: string) => boolean, options?: { readonly not?: boolean; readonly most?: number }): Answer<0 | 1> {
  return unwritten("grepLines");
}
/** `grep -o`: each match on a line of its own. */
export function grepOnly(text: string, e: Expression): Answer<0 | 1> {
  return unwritten("grepOnly");
}
/** `grep -F <patterns>` as the test of one line: a newline in `patterns` parts them, an empty one is in every line. `whole` is `-x`. */
export function fixed(loc: Locale, patterns: string, options?: { readonly whole?: boolean }): (line: string) => boolean {
  return unwritten("fixed");
}
