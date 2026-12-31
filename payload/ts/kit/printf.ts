// The conversions of `printf` that a template text cannot say. `%s`, `\n` and `\t` are a template; `%.12s` is `firstBytes`.
import type { Locale } from "./text.ts";
import { unwritten } from "./unwritten.ts";

/** `%d`, `%02d`, `%05d`, `%03o`, `%08x`: a fraction is cut off towards 0. The value is a number: `int(v) ?? 0` in bash, `awkNumber(v)` in awk. */
export function fmtInt(n: number, options?: { readonly width?: number; readonly zero?: boolean; readonly base?: 8 | 10 | 16 }): string {
  return unwritten("fmtInt");
}
/** `%.<places>f`: 0.25 to one place is 0.2, where JavaScript gives 0.3. */
export function fmtFixed(n: number, places: number): string {
  return unwritten("fmtFixed");
}
/** `%.<digits>g`; `%g` is 6. */
export function fmtGeneral(n: number, digits: number): string {
  return unwritten("fmtGeneral");
}
/** `%-<width>s`: blanks at the end, the text counted in bytes. A longer text is not cut. */
export function padEnd(v: string, width: number): string {
  return unwritten("padEnd");
}
/** `%<width>s`, `%*s`: blanks in front, the text counted in bytes. */
export function padStart(v: string, width: number): string {
  return unwritten("padStart");
}
/** `%q`: the text as a word that a shell reads back. Such a word is run later, so it is the shell's byte for byte: bash 3.2 leaves `~a` as it is, and in a UTF-8 locale a byte that is no character; 5.3 gives `\~a` and `$'\377'`. */
export function quoteForShell(loc: Locale, v: string): string {
  return unwritten("quoteForShell");
}
