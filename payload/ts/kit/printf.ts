// The conversions of `printf` that a template text cannot say. `%s`, `\n` and `\t` are a template; `%.12s` is `firstBytes`.
import { atLeast } from "./codes.ts";
import type { Locale } from "./text.ts";
import { badByte, bytes, byteText, classOf, fromByteText, isWide } from "./text.ts";

/**
 * `%d`, `%02d`, `%05d`, `%03o`, `%08x`: a fraction is cut off towards 0. The value is a number: `int(v) ?? 0` in bash,
 * `awkNumber(v)` in awk. One too large for 64 bits is the largest there is, and one that is no number is 0.
 */
export function fmtInt(n: number, options?: { readonly width?: number; readonly zero?: boolean; readonly base?: 8 | 10 | 16 }): string {
  const { width = 0, zero = false, base = 10 } = options ?? {};
  const most = 2n ** 63n - 1n;
  const whole = Number.isNaN(n) ? 0n : n >= 2 ** 63 ? most : n < -(2 ** 63) ? -most - 1n : BigInt(Math.trunc(n));
  const minus = whole < 0n && base === 10;
  const digits = (minus ? -whole : BigInt.asUintN(64, whole)).toString(base);
  const sign = minus ? "-" : "";
  return zero ? sign + digits.padStart(width - sign.length, "0") : (sign + digits).padStart(width);
}

/** A number as whole tenths, hundredths and so on, `10^-places` each. Half a one goes to the even side, on the exact value the number holds. */
function rounded(n: number, places: number): bigint {
  const view = new DataView(new ArrayBuffer(8));
  view.setFloat64(0, n);
  const bits = view.getBigUint64(0);
  const power = Number((bits >> 52n) & 0x7ffn);
  const part = bits & (2n ** 52n - 1n);
  // The number is `top / 2^down`.
  let top = power === 0 ? part : part + 2n ** 52n;
  let down = 1n;
  const twos = Math.max(power, 1) - 1075;
  if (twos >= 0) top <<= BigInt(twos);
  else down <<= BigInt(-twos);
  if (places >= 0) top *= 10n ** BigInt(places);
  else down *= 10n ** BigInt(-places);
  const whole = top / down;
  const twice = 2n * (top % down);
  return twice > down || (twice === down && whole % 2n === 1n) ? whole + 1n : whole;
}
const isMinus = (n: number): boolean => n < 0 || Object.is(n, -0);
/** The texts of what is no number to write out. */
const odd = (n: number): string | undefined => (Number.isNaN(n) ? "nan" : Number.isFinite(n) ? undefined : n > 0 ? "inf" : "-inf");

/** `%.<places>f`: 0.25 to one place is 0.2, where JavaScript gives 0.3. */
export function fmtFixed(n: number, places: number): string {
  const digits = rounded(Math.abs(n), places).toString().padStart(places + 1, "0");
  const at = digits.length - places;
  return odd(n) ?? `${isMinus(n) ? "-" : ""}${digits.slice(0, at)}${places > 0 ? `.${digits.slice(at)}` : ""}`;
}
/** `%.<digits>g`; `%g` is 6. */
export function fmtGeneral(n: number, digits: number): string {
  const size = Math.max(digits, 1);
  const text = odd(n);
  if (text !== undefined) return text;
  const sign = isMinus(n) ? "-" : "";
  if (n === 0) return `${sign}0`;
  // The power of ten the number starts at: one more where rounding makes a digit more, one less where JavaScript's short form rounded up.
  let power = Number(n.toExponential().split("e")[1]);
  let all = rounded(Math.abs(n), size - 1 - power).toString();
  if (all.length < size) all = rounded(Math.abs(n), size - 1 - --power).toString();
  if (all.length > size) {
    power += 1;
    all = all.slice(0, size);
  }
  const short = (text: string): string => (text.includes(".") ? text.replace(/\.?0*$/, "") : text);
  if (power < -4 || power >= size) return `${sign}${short(`${all.slice(0, 1)}.${all.slice(1)}`)}e${power < 0 ? "-" : "+"}${String(Math.abs(power)).padStart(2, "0")}`;
  return sign + short(power < 0 ? `0.${"0".repeat(-power - 1)}${all}` : `${all.slice(0, power + 1)}.${all.slice(power + 1)}`);
}
/** `%-<width>s`: blanks at the end, the text counted in bytes. A longer text is not cut. */
export function padEnd(v: string, width: number): string {
  return v + " ".repeat(Math.max(width - bytes(v), 0));
}
/** `%<width>s`, `%*s`: blanks in front, the text counted in bytes. */
export function padStart(v: string, width: number): string {
  return " ".repeat(Math.max(width - bytes(v), 0)) + v;
}

const NAMED: ReadonlyMap<string, string> = new Map([
  ["\x1b", "\\E"], ["\x07", "\\a"], ["\v", "\\v"], ["\b", "\\b"], ["\f", "\\f"], ["\n", "\\n"], ["\r", "\\r"], ["\t", "\\t"], ["\\", "\\\\"], ["'", "\\'"],
]);
/** `%q`: the text as a word that a shell reads back. Such a word is run later, so it is the shell's byte for byte: bash 3.2 leaves `~a` as it is, and in a UTF-8 locale a byte that is no character; 5.3 gives `\~a` and `$'\377'`. */
export function quoteForShell(loc: Locale, v: string): string {
  const later = loc.bash === undefined || atLeast(loc.bash, 5, 0);
  if (v === "") return "''";
  // bash 3.2 asks about each byte by itself, as if it were the character of that number.
  const byBytes = !later || !isWide(loc);
  const list = [...(byBytes ? byteText(v) : v)];
  const print = classOf(loc, "print") ?? [];
  const isPrinted = (char: string): boolean => {
    const c = char.codePointAt(0) ?? 0;
    return badByte(char) === -1 && print.some(([first, last]) => c >= first && c <= last);
  };
  const back = (text: string): string => (byBytes ? fromByteText(text) : text);
  if (!list.every(isPrinted)) {
    const octal = (char: string): string => [...byteText(char)].map((byte) => `\\${byte.charCodeAt(0).toString(8).padStart(3, "0")}`).join("");
    return back(`$'${list.map((char) => NAMED.get(char) ?? (isPrinted(char) ? char : byBytes ? `\\${char.charCodeAt(0).toString(8).padStart(3, "0")}` : octal(char))).join("")}'`);
  }
  const quoted = list.map((char, i) => {
    const before = list[i - 1];
    const special = " !\"$&'()*,;<>?[\\]^`{|}".includes(char) || (char === "#" && i === 0) || (char === "~" && later && (before === undefined || before === ":" || before === "="));
    return special ? `\\${char}` : char;
  });
  return back(quoted.join(""));
}
