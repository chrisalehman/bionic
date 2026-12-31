// Text as the shell holds it. A string is UTF-8 text; a byte that is not UTF-8 is held as one lone surrogate,
// U+DC80 to U+DCFF, so what is read and written back keeps its bytes. bash counts characters and orders by a locale;
// most tools count bytes. Each name says which.
import { Buffer, isUtf8 } from "node:buffer";
import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import type { BashVersion, LocaleName, Shell } from "../shapes.ts";
import { atLeast, during, STOPPED, ToolStop } from "./codes.ts";
import { dropEndLongest, dropStartLongest, quoteGlob, replaceGlob } from "./pattern.ts";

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
  return { ...inForce(st, "bash"), nocase: st.options.nocasematch, bash: st.bash };
}
/** What a program started now would obey, awk, sed, grep, tr and sort among them: exported names only. */
export function toolLocale(st: Shell): Locale {
  return { ...inForce(st, "tool"), nocase: false };
}
/** The locale whose names of days a time is printed in. bash prints one itself from 4.2 on, and passes over an LC_TIME the system does not know; before that `date` does. */
export function timeLocale(st: Shell): string {
  const who = atLeast(st.bash, 4, 2) ? "bash" : "tool";
  const name = named(st, who, (one) => who === "tool" || isKnown(one, "LC_TIME"))("LC_TIME");
  return isKnown(name, "LC_TIME") ? name : "C";
}
/** `local LC_ALL=C` and its kind, for as long as `run` runs. A name already exported stays exported, so the tools obey it too. */
export function withLocale<T>(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => Promise<T>): Promise<T>;
export function withLocale<T>(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => T): T;
export function withLocale(st: Shell, names: Readonly<Partial<Record<LocaleName, string>>>, run: () => unknown): unknown {
  const { env, ownLocale } = st;
  for (const [name, value] of Object.entries(names)) {
    if (env[name] === undefined) st.ownLocale = { ...st.ownLocale, [name]: value };
    else st.env = { ...st.env, [name]: value };
  }
  // Only these names go back: whatever else `run` set stays.
  return during(run, () => {
    const mine = ([name]: readonly [string, string]): boolean => name in names;
    const restored = (now: Readonly<Record<string, string>>, was: Readonly<Record<string, string>>): Record<string, string> =>
      Object.fromEntries([...Object.entries(now).filter((one) => !mine(one)), ...Object.entries(was).filter(mine)]);
    st.env = restored(st.env, env);
    st.ownLocale = restored(st.ownLocale, ownLocale);
  });
}

/** The two names in force. A name the system does not know leaves the whole program in the C locale. */
function inForce(st: Shell, who: "bash" | "tool"): Pick<Locale, "ctype" | "collate"> {
  const of = named(st, who);
  const [ctype, collate] = [of("LC_CTYPE"), of("LC_COLLATE")];
  return isKnown(ctype, "LC_CTYPE") && isKnown(collate, "LC_COLLATE") ? { ctype, collate } : { ctype: "C", collate: "C" };
}
type Part = "LC_CTYPE" | "LC_COLLATE" | "LC_TIME";
/** The name given for a part of the locale: LC_ALL, then the part's own where it counts, then LANG. bash hears the script's own names too. */
function named(st: Shell, who: "bash" | "tool", counts: (name: string) => boolean = () => true): (part: Part) => string {
  const given = (name: LocaleName): string => (who === "bash" ? st.ownLocale[name] : undefined) ?? st.env[name] ?? "";
  // A bash 5 for the Mac carries GNU's own reader of these names, which takes the person's language when none is set.
  const none = who === "bash" && process.platform === "darwin" && atLeast(st.bash, 5, 0) ? macLanguage : (): string => "C";
  return (part) => given("LC_ALL") || (counts(given(part)) ? given(part) : "") || given("LANG") || none();
}
function isKnown(name: string, part: Part): boolean {
  if (isPlain(name) || /^C\.UTF-?8$/i.test(name)) return true;
  if (process.platform !== "darwin") return /\.UTF-?8$/i.test(name);
  return !name.includes("/") && existsSync(`${LOCALES}/${name}/${part}`);
}
function macLanguage(): string {
  const name = `${Intl.DateTimeFormat().resolvedOptions().locale.replace("-", "_")}.UTF-8`;
  return isKnown(name, "LC_COLLATE") ? name : "C";
}

// The tables of a locale are the system's own, the ones its tools read: which character is a letter, what its other case
// is, and what comes before what. A system that keeps none in this form is answered from the tables of JavaScript.
export const LOCALES = "/usr/share/locale";
const isPlain = (name: string): boolean => name === "" || name === "C" || name === "POSIX";

/** What a call gave for a name, kept: a table is read once. */
function once<T>(make: (name: string) => T): (name: string) => T {
  const kept = new Map<string, T>();
  return (name) => {
    const had = kept.get(name);
    if (had !== undefined) return had;
    const made = make(name);
    kept.set(name, made);
    return made;
  };
}
function table(name: string, part: "LC_CTYPE" | "LC_COLLATE", mark: string): DataView | undefined {
  try {
    const all = readFileSync(`${LOCALES}/${name}/${part}`);
    return all.toString("latin1", 0, mark.length) === mark ? new DataView(all.buffer, all.byteOffset, all.byteLength) : undefined;
  } catch {
    return undefined;
  }
}

/** Whether a character may be several bytes here. In any other locale each byte is one. */
export function isWide(loc: Locale): boolean {
  return wide(loc.ctype);
}
const wide = once((name) => {
  if (isPlain(name)) return false;
  if (/UTF-?8$/i.test(name)) return true;
  return table(name, "LC_CTYPE", "RuneMagBUTF-8") !== undefined;
});

/** Characters from the first to the last, both in it, by number. */
export type Range = readonly [number, number];

interface Letters {
  classes(name: string): readonly Range[] | undefined;
  readonly lower: ReadonlyMap<number, number>;
  readonly upper: ReadonlyMap<number, number>;
}
/** The classes by the marks of the Mac's own table. */
const MARKS: ReadonlyMap<string, number> = new Map([
  ["alpha", 0x100], ["cntrl", 0x200], ["digit", 0x400], ["graph", 0x800], ["lower", 0x1000], ["punct", 0x2000], ["space", 0x4000], ["upper", 0x8000],
  ["xdigit", 0x10000], ["blank", 0x20000], ["print", 0x40000], ["alnum", 0x500],
]);
/** The same classes in the C locale, as the inside of a list. */
const ASCII: ReadonlyMap<string, readonly Range[]> = new Map([
  ["alpha", [[65, 90], [97, 122]]], ["cntrl", [[0, 31], [127, 127]]], ["digit", [[48, 57]]], ["graph", [[33, 126]]], ["lower", [[97, 122]]],
  ["punct", [[33, 47], [58, 64], [91, 96], [123, 126]]], ["space", [[9, 13], [32, 32]]], ["upper", [[65, 90]]],
  ["xdigit", [[48, 57], [65, 70], [97, 102]]], ["blank", [[9, 9], [32, 32]]], ["print", [[32, 126]]], ["alnum", [[48, 57], [65, 90], [97, 122]]],
]);
const letters = once((name): Letters => {
  const view = isPlain(name) ? undefined : table(name, "LC_CTYPE", "RuneMagB") ?? table("UTF-8", "LC_CTYPE", "RuneMagB");
  if (isPlain(name) || view === undefined) return isPlain(name) ? plainLetters : guessedLetters();
  // 40 bytes of names; then 256 marks, 256 lower and 256 upper cases; five counts; and three lists of [first, last, what].
  const types: (readonly [number, number, number])[] = [];
  const lower = new Map<number, number>();
  const upper = new Map<number, number>();
  for (let c = 0; c < 256; c++) {
    types.push([c, c, view.getUint32(40 + 4 * c, true)]);
    lower.set(c, view.getInt32(1064 + 4 * c, true));
    upper.set(c, view.getInt32(2088 + 4 * c, true));
  }
  let at = 3132;
  for (const [i, count] of [view.getInt32(3112, true), view.getInt32(3116, true), view.getInt32(3120, true)].entries()) {
    for (const end = at + 12 * count; at < end; at += 12) {
      const [first, last, what] = [view.getInt32(at, true), view.getInt32(at + 4, true), view.getUint32(at + 8, true)];
      if (i === 0) types.push([first, last, what]);
      else for (let c = first; c <= last; c++) (i === 1 ? lower : upper).set(c, what + c - first);
    }
  }
  const classes = once((asked) => {
    const mark = MARKS.get(asked);
    return mark === undefined ? undefined : merged(types.filter(([, , what]) => (what & mark) !== 0).map(([first, last]) => [first, last]));
  });
  return { classes, lower, upper };
});
const plainLetters: Letters = {
  classes: (name) => ASCII.get(name),
  lower: new Map(Array.from({ length: 26 }, (_, i) => [65 + i, 97 + i])),
  upper: new Map(Array.from({ length: 26 }, (_, i) => [97 + i, 65 + i])),
};
/** The classes as Unicode has them, for a system whose own table is not one the kit reads. */
function guessedLetters(): Letters {
  const by: ReadonlyMap<string, RegExp> = new Map([
    ["alpha", /[\p{L}\p{Nl}]/u], ["cntrl", /[\p{Cc}\u2028\u2029]/u], ["digit", /[0-9]/u], ["graph", /[^\p{Z}\p{C}]/u], ["lower", /\p{Ll}/u], ["punct", /[\p{P}\p{S}]/u],
    ["space", /[\s\x85]/u], ["upper", /\p{Lu}/u], ["xdigit", /[0-9A-Fa-f]/u], ["blank", /[\t\p{Zs}]/u], ["print", /[^\p{Zl}\p{Zp}\p{C}]/u], ["alnum", /[\p{L}\p{Nl}\p{Nd}]/u],
  ]);
  const lower = new Map<number, number>();
  const upper = new Map<number, number>();
  for (let c = 0; c < 0x1f000; c++) {
    if (c >= 0xd800 && c < 0xe000) continue;
    const one = String.fromCodePoint(c);
    const [down, up] = [[...one.toLowerCase()], [...one.toUpperCase()]];
    if (down.length === 1 && down[0] !== one) lower.set(c, down[0]?.codePointAt(0) ?? c);
    if (up.length === 1 && up[0] !== one) upper.set(c, up[0]?.codePointAt(0) ?? c);
  }
  const classes = once((name) => {
    const test = by.get(name);
    if (test === undefined) return undefined;
    const found: Range[] = [];
    for (let c = 0; c < 0x32000; c++) if (!(c >= 0xd800 && c < 0xe000) && test.test(String.fromCodePoint(c))) found.push([c, c]);
    return merged(found);
  });
  return { classes, lower, upper };
}
/** The same characters in order, with those that touch made one. */
export function merged(ranges: readonly Range[]): readonly Range[] {
  const out: [number, number][] = [];
  for (const [first, last] of [...ranges].sort((a, b) => a[0] - b[0])) {
    const top = out.at(-1);
    if (top !== undefined && first <= top[1] + 1) top[1] = Math.max(top[1], last);
    else out.push([first, last]);
  }
  return out;
}

/** `[:<name>:]`: undefined when there is no such class. */
export function classOf(loc: Locale, name: string): readonly Range[] | undefined {
  return letters(isWide(loc) ? loc.ctype : "C").classes(name);
}
/** The other cases of a character: `lower` and `upper` give the character itself where it has none. */
export function lowerOf(loc: Locale, c: number): number {
  return letters(isWide(loc) ? loc.ctype : "C").lower.get(c) ?? c;
}
export function upperOf(loc: Locale, c: number): number {
  return letters(isWide(loc) ? loc.ctype : "C").upper.get(c) ?? c;
}

/** Every character whose lower case is that of `c`: more than two for some, as `I`, `i` and `İ`. */
export function casesOf(loc: Locale, c: number): readonly number[] {
  const low = lowerOf(loc, c);
  return [low, ...(sameLower(isWide(loc) ? loc.ctype : "C").get(low) ?? [])];
}
const sameLower = once((name) => {
  const all = new Map<number, number[]>();
  for (const [c, low] of letters(name).lower) if (c !== low) all.set(low, [...(all.get(low) ?? []), c]);
  return all;
});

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
/** A text as its bytes, each held as one character below 256: what is matched and cut where a byte is a character. */
export function byteText(v: string): string {
  return isAscii(v) ? v : Buffer.from(encode(v)).toString("latin1");
}
/** And back. */
export function fromByteText(v: string): string {
  return isAscii(v) ? v : decode(Buffer.from(v, "latin1"));
}
export function isAscii(v: string): boolean {
  return !/[^\x00-\x7f]/.test(v);
}
/** Where the first byte stands that is no part of a character, or -1. */
export function badByte(v: string): number {
  return v.search(/[\u{dc80}-\u{dcff}]/u);
}
/** In a UTF-8 locale awk, sed and grep stop at a byte that is no character, with a bad status and no more output. */
export function stopAtBadByte(loc: Locale, v: string, tool: "awk" | "sed" | "grep"): void {
  if (isWide(loc) && badByte(v) !== -1) throw new ToolStop(tool, "a byte that is no character");
}
/**
 * The status of `sort`, `cut -f`, `cut -c` or `tr` over this text, for a line that reads it, alone or as a part of a pipe: they too
 * stop at such a byte. `sortLines`, `cutFields`, `cutChars` and tr's operations give what they had printed, and not this.
 */
export function stopStatus(loc: Locale, v: string, tool: "sort" | "cut" | "tr"): 0 | 1 | 2 {
  return isWide(loc) && badByte(v) !== -1 ? STOPPED[tool] : 0;
}
/**
 * Refuses the marks a text is to be cut or joined at where one is outside ASCII: a tool that counts bytes takes each byte of it
 * for a mark of its own, or refuses it, and the kit cuts by character.
 */
export function asciiMarks(marks: string): void {
  if (!isAscii(marks)) throw new Error(`the kit does not hold a separator outside ASCII: ${marks}`);
}
/** The numbers of a text's characters. */
export const pointsOf = (text: string): readonly number[] => [...text].map((char) => char.codePointAt(0) ?? 0);
/** What a letter behind a `\` stands for, in echo, tr, awk and an expression: each of them reads some of these. */
export const LETTERS: Readonly<Record<string, number>> = { a: 7, b: 8, f: 12, n: 10, r: 13, t: 9, v: 11 };
/** The characters of a text here: bytes in the C locale. */
function points(loc: Locale, v: string): readonly string[] {
  return isWide(loc) ? [...v] : [...byteText(v)];
}
/** Characters of `points` as a text again. */
function unpoints(loc: Locale, list: readonly string[]): string {
  return isWide(loc) ? list.join("") : fromByteText(list.join(""));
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
  return isAscii(v) ? v.length : encode(v).length;
}
/** `head -c <n>`, `printf '%.<n>s'`: a character cut in two leaves its first bytes. */
export function firstBytes(v: string, n: number): string {
  return isAscii(v) ? v.slice(0, Math.max(n, 0)) : decode(encode(v).subarray(0, Math.max(n, 0)));
}
/** `tail -c <n>` */
export function lastBytes(v: string, n: number): string {
  return fromByte(v, bytes(v) - n + 1);
}
/** `tail -c +<n>`: from byte `n` on, the first being 1. */
export function fromByte(v: string, n: number): string {
  const from = Math.max(n - 1, 0);
  return isAscii(v) ? v.slice(from) : decode(encode(v).subarray(from));
}
const CRC: readonly number[] = Array.from({ length: 256 }, (_, i) => {
  let one = i << 24;
  for (let bit = 0; bit < 8; bit++) one = (one << 1) ^ (one < 0 ? 0x04c11db7 : 0);
  return one;
});
/** `cksum`: the POSIX sum of the text's bytes, as `<sum> <size>`. It is not the sum zip uses. */
export function cksum(text: string): string {
  const all = encode(text);
  let sum = 0;
  const add = (byte: number): void => { sum = (sum << 8) ^ (CRC[((sum >>> 24) ^ byte) & 255] ?? 0); };
  for (const byte of all) add(byte);
  for (let size = all.length; size > 0; size = Math.floor(size / 256)) add(size & 255);
  return `${~sum >>> 0} ${all.length}`;
}
/** `shasum -a 256`, the 64 digits alone. */
export function sha256(text: string): string {
  return createHash("sha256").update(encode(text)).digest("hex");
}

// ---- characters

/** `${#v}`: characters, or bytes in the C locale. */
export function chars(loc: Locale, v: string): number {
  return isWide(loc) && !isAscii(v) ? points(loc, v).length : bytes(v);
}
/** `${v:<from>:<count>}`: a `from` below 0 counts from the end, `${v: -3}`; with no `count`, to the end. */
export function sliceChars(loc: Locale, v: string, from: number, count?: number): string {
  if (isAscii(v)) return cutAt(v.length, from, count, (a, b) => v.slice(a, b));
  const all = points(loc, v);
  return cutAt(all.length, from, count, (a, b) => unpoints(loc, all.slice(a, b)));
}
function cutAt(size: number, from: number, count: number | undefined, take: (from: number, to: number) => string): string {
  const start = from < 0 ? size + from : from;
  if (start < 0 || start > size) return "";
  return take(start, count === undefined ? size : Math.max(count < 0 ? size + count : start + count, start));
}

// ---- printing

/** `echo <word> …`: a first word such as `-n` or `-e` is an option, not text. */
export function echo(...words: readonly string[]): string {
  let n = 0;
  while (/^-[neE]+$/.test(words[n] ?? "")) n += 1;
  const asked = words.slice(0, n).join("");
  const text = words.slice(n).join(" ");
  const end = asked.includes("n") ? "" : "\n";
  if (asked.lastIndexOf("e") <= asked.lastIndexOf("E")) return text + end;
  const cut = /(?<!\\)(?:\\\\)*\\c/.exec(text);
  const kept = cut === null ? text : text.slice(0, cut.index + cut[0].length - 2);
  return unescaped(kept, /\\(?:0([0-7]{0,3})|x([0-9a-fA-F]{1,2})|([abeEfnrtv\\]))/g) + (cut === null ? end : "");
}
const ESCAPES: ReadonlyMap<string, string> = new Map([
  ...Object.entries(LETTERS).map(([letter, c]) => [letter, String.fromCharCode(c)] as const), ["e", "\x1b"], ["E", "\x1b"], ["\\", "\\"],
]);
/** A text whose escapes became characters. `forms` finds one: its groups are an octal number, a hexadecimal one, and a letter. */
export function unescaped(text: string, forms: RegExp): string {
  const plain = byteText(text);
  if (!plain.includes("\\")) return text;
  return fromByteText(plain.replace(forms, (all: string, octal?: string, hex?: string, letter?: string) => {
    if (octal !== undefined) return String.fromCharCode(Number.parseInt(octal || "0", 8) & 255);
    if (hex !== undefined) return String.fromCharCode(Number.parseInt(hex, 16) & 255);
    return ESCAPES.get(letter ?? "") ?? all;
  }));
}

// ---- lines

/** The lines awk, sed, grep, sort and `for` over a file see: a last line with no newline counts, an empty text has none. */
export function lines(text: string): readonly string[] {
  const all = text.split("\n");
  if (all.at(-1) === "") all.pop();
  return all;
}
/** The lines a plain `while IFS= read -r l` sees: a last line with no newline is lost. With `|| [ -n "$l" ]` it is `lines`. */
export function readLines(text: string): readonly string[] {
  return text.split("\n").slice(0, -1);
}
/** sed over a text: each line changed, and dropped where `change` gives undefined. A missing last newline stays missing; awk adds one. Where sed stops, the lines before that one go with the stop. */
export function mapLines(text: string, change: (line: string, n: number) => string | undefined): string {
  const all = lines(text);
  let out = "";
  try {
    all.forEach((line, i) => {
      const changed = change(line, i + 1);
      if (changed !== undefined) out += i === all.length - 1 && !text.endsWith("\n") ? changed : `${changed}\n`;
    });
  } catch (error) {
    if (error instanceof ToolStop) error.printed = out;
    throw error;
  }
  return out;
}
/** The place behind the next mark, or the end. */
function behind(text: string, mark: string, from: number): number {
  const at = text.indexOf(mark, from);
  return at === -1 ? text.length : at + mark.length;
}
/** `head -n <n>` */
export function firstLines(text: string, n: number): string {
  let at = 0;
  for (let i = 0; i < n && at < text.length; i++) at = behind(text, "\n", at);
  return text.slice(0, at);
}
/** `tail -n <n>` */
export function lastLines(text: string, n: number): string {
  let at = text.length;
  for (let i = 0; i < n && at > 0; i++) at = at < 2 ? 0 : text.lastIndexOf("\n", at - 2) + 1;
  return text.slice(at);
}
/** `tail -n +<n>` */
export function fromLine(text: string, n: number): string {
  return text.slice(firstLines(text, n - 1).length);
}
/** `wc -l`: the newlines. The program pads its number to 8 places: where the shell keeps the blanks, `String(n).padStart(8)`. */
export function countLines(text: string): number {
  let n = 0;
  for (let at = text.indexOf("\n"); at !== -1; at = text.indexOf("\n", at + 1)) n += 1;
  return n;
}
/** `paste -sd<sep>`: these lines as one, with its newline; no lines give nothing at all. Several marks in `sep` take turns, each of them ASCII. `"$*"` is `list.join(" ")`. */
export function joinWith(list: readonly string[], sep: string): string {
  asciiMarks(sep);
  const marks = [...sep];
  let out = "";
  list.forEach((one, i) => { out += i === 0 || marks.length === 0 ? one : `${marks[(i - 1) % marks.length] ?? ""}${one}`; });
  return list.length === 0 ? "" : `${out}\n`;
}
/** `sort`: `keys` are the words after each `-k`, as `2,2n`, and `sep` the one after `-t`, in ASCII. Every line is given a newline. */
export function sortLines(loc: Locale, text: string, options?: {
  readonly unique?: boolean; readonly numeric?: boolean; readonly stable?: boolean; readonly keys?: readonly string[]; readonly sep?: string;
}): string {
  const { unique = false, numeric = false, stable = false, keys = [], sep } = options ?? {};
  asciiMarks(sep ?? "");
  // In a UTF-8 locale sort stops at a byte that is no character, before it prints a line.
  if (isWide(loc) && badByte(text) !== -1) return "";
  // Texts that differ only in characters the locale has no place for go by their length.
  const byLength = orderOf(loc.collate) !== undefined;
  const compareText = (a: string, b: string): number => {
    const found = compare(loc, a, b);
    return found === 0 && byLength ? chars(loc, a) - chars(loc, b) : found;
  };
  const wanted = keys.map((key) => sortKey(loc, key, numeric, sep));
  const all = lines(text).map((line) => ({ line, parts: wanted.map((key) => key.part(line)) }));
  const byKeys = (a: (typeof all)[number], b: (typeof all)[number]): number => {
    for (const [i, key] of wanted.entries()) {
      const [x = "", y = ""] = [a.parts[i], b.parts[i]];
      const found = key.numeric ? compareNumbers(x, y) : compareText(x, y);
      if (found !== 0) return key.reverse ? -found : found;
    }
    return wanted.length > 0 ? 0 : numeric ? compareNumbers(a.line, b.line) : compareText(a.line, b.line);
  };
  all.sort((a, b) => {
    const found = byKeys(a, b);
    return found === 0 && !stable && !unique ? compareText(a.line, b.line) : found;
  });
  const kept = unique ? all.filter((one, i) => { const before = all[i - 1]; return before === undefined || byKeys(before, one) !== 0; }) : all;
  return kept.map((one) => `${one.line}\n`).join("");
}
interface SortKey {
  readonly numeric: boolean;
  readonly reverse: boolean;
  part(line: string): string;
}
/** One `-k`: `<field>[.<character>][n|r|b][,<field>[.<character>][n|r|b]]`. A field with no `-t` begins with the blanks before it. */
function sortKey(loc: Locale, key: string, numeric: boolean, sep: string | undefined): SortKey {
  const [, from, fromChar, how = "", to, toChar, how2 = ""] = /^(\d+)(?:\.(\d+))?([nrb]*)(?:,(\d+)(?:\.(\d+))?([nrb]*))?$/.exec(key) ?? [];
  if (from === undefined) throw new Error(`the kit does not hold the key '${key}' of sort`);
  const said = how + how2;
  const place = (line: string, field: number, char: number, skip: boolean): number => {
    let at = 0;
    for (let i = 1; i < field; i++) {
      if (sep === undefined) at += /^[ \t]*[^ \t]*/.exec(line.slice(at))?.[0].length ?? 0;
      else at = behind(line, sep, at);
    }
    if (skip) at += /^[ \t]*/.exec(line.slice(at))?.[0].length ?? 0;
    return Math.min(char === 1 ? at : at + [...line.slice(at)].slice(0, char - 1).join("").length, line.length);
  };
  return {
    numeric: said === "" ? numeric : said.includes("n"), reverse: said.includes("r"),
    part: (whole) => {
      // A character of a key is a byte in the C locale, and what is cut out of the bytes is in their order still.
      const line = isWide(loc) ? whole : byteText(whole);
      const start = place(line, Number(from), Number(fromChar ?? 1), how.includes("b"));
      if (to === undefined) return line.slice(start);
      const last = place(line, Number(to), Number(toChar ?? 1), how2.includes("b"));
      const end = sep === undefined ? place(line, Number(to) + 1, 1, false) : line.indexOf(sep, last);
      return line.slice(start, Math.max(Number(toChar ?? 0) > 0 ? last + 1 : end === -1 ? line.length : end, start));
    },
  };
}
/** `sort -n`: a text that is no number is 0. The digits are compared as text, so no number is too long. */
function compareNumbers(a: string, b: string): number {
  const read = (v: string): { readonly minus: boolean; readonly whole: string; readonly part: string } => {
    const [, sign, whole = "", digits = ""] = /^\s*(-?)0*(\d*)(?:\.(\d*))?/.exec(v) ?? [];
    const part = digits.replace(/0+$/, "");
    return { minus: sign === "-" && whole + part !== "", whole, part };
  };
  const [x, y] = [read(a), read(b)];
  if (x.minus !== y.minus) return x.minus ? -1 : 1;
  const longer = x.whole.length - y.whole.length;
  const size = longer !== 0 ? longer : x.whole < y.whole ? -1 : x.whole > y.whole ? 1 : x.part < y.part ? -1 : x.part > y.part ? 1 : 0;
  return x.minus ? -size : size;
}

// ---- splitting. `read`, an unquoted value, awk and `cut` cut one line in different places: use the one the shell used.

/** So many names, so many texts. */
export type Names<N extends number, Have extends readonly string[] = readonly []> = Have["length"] extends N ? Have : Names<N, readonly [...Have, string]>;

/**
 * `IFS=<ifs> read -r a b c` on one line: a text for each name, empty when there is nothing left. Blanks, tabs and
 * newlines in `ifs` merge and are trimmed, so an empty middle field is lost; any other mark does not merge. The last
 * name takes the rest of the line. An empty `ifs` cuts nothing. A mark outside ASCII is refused, here and in the three below:
 * bash takes each of its bytes for a mark in the C locale.
 */
export function readFields<N extends number>(line: string, ifs: string, count: N): Names<N> {
  asciiMarks(ifs);
  const out: string[] = [];
  let rest = line.slice(blanksAt(line, 0, ifs));
  while (out.length < count - 1) {
    const [word, next] = nextWord(rest, ifs);
    out.push(word);
    rest = rest.slice(next);
  }
  // The rest of the line, but where it is one word and its mark: then the word.
  const [word, next] = nextWord(rest, ifs);
  if (count > 0) out.push(next === rest.length ? word : trimBlanks(rest, ifs));
  if (hasSize(out, count)) return out;
  throw new Error("a list has another length than it was made with");
}
function hasSize<N extends number>(list: readonly string[], count: N): list is Names<N> {
  return list.length === count;
}
/** The marks of an IFS that merge and are trimmed. */
const isBlank = (char: string | undefined, ifs: string): boolean => (char === " " || char === "\t" || char === "\n") && ifs.includes(char);
function blanksAt(text: string, from: number, ifs: string): number {
  let at = from;
  while (isBlank(text[at], ifs)) at += 1;
  return at;
}
function trimBlanks(text: string, ifs: string): string {
  let end = text.length;
  while (end > 0 && isBlank(text[end - 1], ifs)) end -= 1;
  return text.slice(0, end);
}
/** The word a text starts with, and where the next one starts: after the blanks, and one mark that is none among them. */
function nextWord(text: string, ifs: string): readonly [string, number] {
  let end = 0;
  while (end < text.length && !ifs.includes(text[end] ?? "")) end += 1;
  let next = blanksAt(text, end, ifs);
  if (next < text.length && ifs.includes(text[next] ?? "")) next = blanksAt(text, next + 1, ifs);
  return [text.slice(0, end), next];
}
/** `IFS=<ifs> read -ra list` */
export function readArray(line: string, ifs: string): readonly string[] {
  return splitWords(line, ifs);
}
/** An unquoted `$v` under `set -f`, with a mark that is no blank: `IFS=','; set -- $v`. A last empty piece is dropped, the others stay. */
export function splitIfs(v: string, sep: string): readonly string[] {
  return splitWords(v, sep);
}
/** An unquoted `$v` under `set -f`: `for w in $v`. Without `set -f` file names are expanded too: that is `expandWords`. */
export function splitWords(v: string, ifs?: string): readonly string[] {
  const out: string[] = [];
  const marks = ifs ?? " \t\n";
  asciiMarks(marks);
  let rest = v.slice(blanksAt(v, 0, marks));
  while (rest !== "") {
    const [word, next] = nextWord(rest, marks);
    out.push(word);
    rest = rest.slice(next);
  }
  return out;
}
/** `read -r -d ''` in a loop, `find -print0`, `git … -z`: the pieces that end at a NUL. A last piece with none is lost, as `readLines` loses one. */
export function splitNul(text: string): readonly string[] {
  return text.split("\0").slice(0, -1);
}
/** `cut -d<sep> -f<list>` over every line: a line with no `sep` comes back whole, and stays without a last newline; one that is cut is given it. `sep` is ASCII. In a UTF-8 locale cut stops at a line with a byte that is no character. */
export function cutFields(loc: Locale, text: string, list: string, sep = "\t"): string {
  asciiMarks(sep);
  const { has } = cutList(list);
  const good = beforeBad(loc, text);
  return cutEach(good === text ? text : text.slice(0, good.lastIndexOf("\n") + 1), (line) => {
    if (!line.includes(sep)) return { cut: line, ends: false };
    return { cut: line.split(sep).filter((_, i) => has(i + 1)).join(sep), ends: true };
  });
}
/** `ends` is whether a line at the end of the text is given the newline it lacks. */
function cutEach(text: string, cut: (line: string) => { readonly cut: string; readonly ends: boolean }): string {
  const all = lines(text).map(cut);
  return all.map((line) => line.cut).join("\n") + (text.endsWith("\n") || all.at(-1)?.ends === true ? "\n" : "");
}
/** What a tool reads of a text before it stops: in a UTF-8 locale, up to the first byte that is no character. */
function beforeBad(loc: Locale, text: string): string {
  const bad = isWide(loc) ? badByte(text) : -1;
  return bad === -1 ? text : text.slice(0, bad);
}
/** `2`, `2-`, `-3`, `1-3` and more of them with commas between. */
function cutList(list: string): { has(n: number): boolean; readonly least: number } {
  const ranges = list.split(",").map((one): Range => {
    const [, from = "", dash, to = ""] = /^(\d*)(-?)(\d*)$/.exec(one) ?? [];
    return [Number(from || 1), dash === "" ? Number(from) : Number(to || Infinity)];
  });
  // What cut reads of a line before it takes the rest as it comes.
  const open = ranges.filter(([, to]) => to === Infinity).map(([from]) => from);
  return { has: (n) => ranges.some(([from, to]) => n >= from && n <= to), least: Math.min(...open, Math.max(...ranges.map(([from, to]) => (to === Infinity ? from : to)))) };
}
/** `cut -c<list>` over every line, up to a byte that is no character. A last newline that lacks is given, but not behind a line shorter than the list. */
export function cutChars(loc: Locale, text: string, list: string): string {
  const { has, least } = cutList(list);
  return cutEach(beforeBad(loc, text), (line) => {
    const all = points(loc, line);
    return { cut: unpoints(loc, all.filter((_, i) => has(i + 1))), ends: all.length >= least };
  });
}

// ---- cutting at a fixed text. A text without it comes back whole. A pattern goes to `dropStart` and its sisters.

/** `${v%%<sep>*}` */
export function beforeFirst(v: string, sep: string): string {
  const at = v.indexOf(sep);
  return at === -1 ? v : v.slice(0, at);
}
/** `${v%<sep>*}` */
export function beforeLast(v: string, sep: string): string {
  const at = v.lastIndexOf(sep);
  return at === -1 ? v : v.slice(0, at);
}
/** `${v#*<sep>}` */
export function afterFirst(v: string, sep: string): string {
  const at = v.indexOf(sep);
  return at === -1 ? v : v.slice(at + sep.length);
}
/** `${v##*<sep>}` */
export function afterLast(v: string, sep: string): string {
  const at = v.lastIndexOf(sep);
  return at === -1 ? v : v.slice(at + sep.length);
}
/** `${v#<start>}` */
export function stripPrefix(v: string, start: string): string {
  return v.startsWith(start) ? v.slice(start.length) : v;
}
/** `${v%<end>}` */
export function stripSuffix(v: string, end: string): string {
  return v.endsWith(end) ? v.slice(0, v.length - end.length) : v;
}
/**
 * `${v/<old>/<by>}`, `old` a fixed text. `by` is a value or a text with no quotes: from bash 5.2 on, an `&` in it is what was
 * replaced and `\&` a plain one. `nocasematch` counts under 5.3 and not under 3.2.
 */
export function replaceFirst(loc: Locale, v: string, old: string, by: string): string {
  return replaceGlob(loc, v, quoteGlob(old), by, { first: true });
}
/** `${v//<old>/<by>}`: the same, at every place. */
export function replaceAll(loc: Locale, v: string, old: string, by: string): string {
  return replaceGlob(loc, v, quoteGlob(old), by);
}
/** `${v#"${v%%[!<set>]*}"}`, and `sed 's/^[<set>]*//'` where the locale is a tool's. `set` is what stands in the brackets: `[:space:]`, ` \t`, or ` `. */
export function trimStart(loc: Locale, v: string, set: string): string {
  if (loc.bash === undefined) stopAtBadByte(loc, v, "sed");
  return v.slice(dropEndLongest(loc, v, `[!${set}]*`).length);
}
/** `${v%"${v##*[!<set>]}"}`, `sed 's/[<set>]*$//'` */
export function trimEnd(loc: Locale, v: string, set: string): string {
  if (loc.bash === undefined) stopAtBadByte(loc, v, "sed");
  return v.slice(0, v.length - dropStartLongest(loc, v, `*[!${set}]`).length);
}
/** Both. */
export function trim(loc: Locale, v: string, set: string): string {
  return trimEnd(loc, trimStart(loc, v, set), set);
}

// ---- tr, over the whole text, newlines included. The sets are tr's own text: `[:upper:]`, `a-z`, `\n`.
// In a UTF-8 locale tr stops at a byte that is no character and gives what it had: so do these.

/** A set of tr's, in its order. A class stands beside its characters, since a case beside the other is a change of case. */
interface TrSet {
  readonly list: readonly number[];
  readonly cases: readonly { readonly at: number; readonly name: string }[];
}
const trSet = (loc: Locale, set: string): TrSet => trSets(isWide(loc) ? loc.ctype : "C")(set);
const trSets = once((ctype) => once((set): TrSet => {
  const loc: Locale = { ...C, ctype };
  const all = pointsOf(isWide(loc) ? set : byteText(set));
  const text = all.map((c) => (c < 128 ? String.fromCharCode(c) : "\x80")).join("");
  const list: number[] = [];
  const cases: { at: number; name: string }[] = [];
  let at = 0;
  const one = (): number => {
    const [form = "", octal, letter] = /^\\(?:([0-7]{1,3})|([\s\S]))/.exec(text.slice(at, at + 4)) ?? [];
    at += Math.max(form.length, 1);
    if (octal !== undefined) return Number.parseInt(octal, 8) & 255;
    return letter === undefined || letter === "\x80" ? all[at - 1] ?? 0 : LETTERS[letter] ?? letter.charCodeAt(0);
  };
  while (at < all.length) {
    const named = /^\[:([a-z]+):\]/.exec(text.slice(at, at + 12));
    const found = named === null ? undefined : classOf(loc, named[1] ?? "");
    if (named !== null && found !== undefined) {
      cases.push({ at: list.length, name: named[1] ?? "" });
      for (const [first, last] of found) for (let c = first; c <= last; c++) list.push(c);
      at += named[0].length;
      continue;
    }
    const first = one();
    if (text[at] !== "-" || at + 1 >= all.length) {
      list.push(first);
      continue;
    }
    at += 1;
    const last = one();
    for (let c = first; c <= last; c++) list.push(c);
  }
  return { list, cases };
}));
/** Each character of a text through `change`, which gives undefined for one that goes. */
function eachChar(loc: Locale, text: string, change: (c: number) => number | undefined): string {
  let out = "";
  for (const char of points(loc, beforeBad(loc, text))) {
    const c = change(char.codePointAt(0) ?? 0);
    if (c !== undefined) out += String.fromCodePoint(c);
  }
  return isWide(loc) ? out : fromByteText(out);
}
/** `-s`: a character of the set that came just before goes. */
function squeezer(set: ReadonlySet<number>): (c: number | undefined) => number | undefined {
  let last: number | undefined;
  return (c) => {
    if (c === undefined || (c === last && set.has(c))) return undefined;
    last = c;
    return c;
  };
}

/** `tr <from> <to>`; `-c` is `others`: every character that is not in `from`. */
export function translate(loc: Locale, text: string, from: string, to: string, options?: { readonly others?: boolean; readonly squeeze?: boolean }): string {
  const [a, b] = [trSet(loc, from), trSet(loc, to)];
  const last = b.list.at(-1);
  if (last === undefined) throw new Error("tr was given nothing to put in");
  const change = new Map<number, number>();
  if (options?.others !== true) {
    // `[:upper:]` beside `[:lower:]` is the case of each letter, not the first letter for the first.
    const pair = a.cases.find((one) => b.cases.some((two) => one.at === two.at && one.name + two.name === (one.name === "upper" ? "upperlower" : "lowerupper")));
    a.list.forEach((c, i) => {
      const size = pair === undefined ? 0 : classSize(loc, pair.name);
      if (pair === undefined || i < pair.at) change.set(c, b.list[i] ?? last);
      else if (i < pair.at + size) change.set(c, pair.name === "upper" ? lowerOf(loc, c) : upperOf(loc, c));
      else change.set(c, b.list[i - size + classSize(loc, pair.name === "upper" ? "lower" : "upper")] ?? last);
    });
  }
  const inFrom = new Set(a.list);
  const sorted = [...inFrom].sort((x, y) => x - y);
  const put = (c: number): number => {
    if (options?.others !== true) return change.get(c) ?? c;
    return inFrom.has(c) ? c : b.list[c - sorted.filter((one) => one < c).length] ?? last;
  };
  const squeezed = options?.squeeze === true ? squeezer(new Set(b.list)) : (c: number): number => c;
  return eachChar(loc, text, (c) => squeezed(put(c)));
}
function classSize(loc: Locale, name: string): number {
  return (classOf(loc, name) ?? []).reduce((n, [first, last]) => n + last - first + 1, 0);
}
/** `tr -d <set>` */
export function drop(loc: Locale, text: string, set: string): string {
  const gone = new Set(trSet(loc, set).list);
  return eachChar(loc, text, (c) => (gone.has(c) ? undefined : c));
}
/** `tr -cd <set>` */
export function keepOnly(loc: Locale, text: string, set: string): string {
  const kept = new Set(trSet(loc, set).list);
  return eachChar(loc, text, (c) => (kept.has(c) ? c : undefined));
}
/** `tr -s <set>` */
export function squeeze(loc: Locale, text: string, set: string): string {
  return eachChar(loc, text, squeezer(new Set(trSet(loc, set).list)));
}

// ---- comparing

/** Below 0, 0 or above 0: by byte, as `[ a \> b ]` always does, and `sort` under `LC_ALL=C`. */
export function compareBytes(a: string, b: string): number {
  if (a === b) return 0;
  return isAscii(a) && isAscii(b) ? (a < b ? -1 : 1) : Buffer.compare(encode(a), encode(b));
}
/** `[[ a < b ]]`, sort, `ls` and awk: in the locale's own order, but by byte for bash 3.2. `[ a \> b ]` is `compareBytes`, in every bash. */
export function compare(loc: Locale, a: string, b: string): number {
  const order = loc.bash !== undefined && !atLeast(loc.bash, 4, 1) ? undefined : orderOf(loc.collate);
  return order === undefined || a === b || badByte(a) !== -1 || badByte(b) !== -1 ? compareBytes(a, b) : order(a, b);
}
/** The order of a locale, or undefined where it is the bytes' own. */
export function orderOf(collate: string): ((a: string, b: string) => number) | undefined {
  return orders(collate).compare;
}
interface Order {
  readonly compare: ((a: string, b: string) => number) | undefined;
}
const orders = once((name): Order => {
  if (isPlain(name) || /^C\./.test(name)) return { compare: undefined };
  const view = table(name, "LC_COLLATE", "DARWIN 1.0\n");
  if (view === undefined) return { compare: process.platform === "darwin" ? undefined : new Intl.Collator(name.replace(/\..*/, "").replace("_", "-")).compare };
  return { compare: (a, b) => inTurns(view, a, b) };
});
// The Mac's table of order. A text is gone through several times, each time by another weight of its characters: the
// letters first, then their marks, then their case. A character with no weight in a turn is passed over; one weight may
// stand for several, which then follow each other. One the table lacks is passed over too, but nothing is before anything.
//   24 the number of turns, and 25 how each goes · 88 the length of each turn's list of several · 128 the weight of a
//   character the table lacks · 168 ten weights for each character below 256 · the lists of several, 25 numbers each,
//   the first its name · then [character, ten weights] for the others, in order
function inTurns(view: DataView, a: string, b: string): number {
  const number = (at: number): number => view.getInt32(at, true);
  const others = number(84);
  const several = Array.from({ length: 10 }, (_, turn) => number(88 + 4 * turn));
  const lists = 168 + 256 * 40;
  const rest = lists + 100 * several.reduce((n, one) => n + one, 0);
  const weights = (text: string, turn: number): number[] => {
    const out: number[] = [];
    for (const char of text) {
      const c = char.codePointAt(0) ?? 0;
      let weight = c < 256 ? number(168 + 40 * c + 4 * turn) : undefined;
      for (let low = 0, high = others - 1; weight === undefined && low <= high;) {
        const middle = (low + high) >> 1;
        const found = number(rest + 44 * middle);
        if (found === c) weight = number(rest + 44 * middle + 4 + 4 * turn);
        else if (found < c) low = middle + 1;
        else high = middle - 1;
      }
      if (weight === undefined) out.push((view.getUint8(25 + turn) & 8) !== 0 ? c : number(128 + 4 * turn));
      else if ((weight & 0x40000000) === 0) out.push(weight);
      else {
        const at = lists + 100 * ((weight & ~0x40000000) + several.slice(0, turn).reduce((n, one) => n + one, 0)) + 4;
        for (let i = 0; i < 24 && number(at + 4 * i) > 0; i++) out.push(number(at + 4 * i));
      }
    }
    return out.filter((weight) => weight !== 0);
  };
  if (a === "" || b === "") return a.length - b.length;
  for (let turn = 0; turn < view.getUint8(24); turn++) {
    const [x, y] = [weights(a, turn), weights(b, turn)];
    for (let i = 0; i < Math.max(x.length, y.length); i++) {
      const found = (x[i] ?? 0) - (y[i] ?? 0);
      if (found !== 0) return found;
    }
  }
  return 0;
}
/** An operand of `-eq`, `-gt` and their sisters: undefined when it is no whole number, and the test then fails whichever way it asks. Blanks behind it are allowed, and a newline there only from bash 5 on. */
export function int(v: string): number | undefined {
  return /^[ \t-\r]*[-+]?[0-9]+[ \t]*$/.test(v) ? inShell(BigInt(v.trim().replace(/^\+/, ""))) : undefined;
}
/** A number the shell can hold, or undefined: it has 64 bits. */
function inShell(n: bigint): number | undefined {
  return BigInt.asIntN(64, n) === n ? Number(n) : undefined;
}
/** The value of a variable's text in `$(( ))`: an empty text is 0, `010` is eight, `10#$v` is `arith("10#" + v)`, 0 for an empty `v` as in bash 3.2; undefined where the shell reports a fault. */
export function arith(text: string): number | undefined {
  let at = 0;
  const token = (form: RegExp): string => {
    at += /^[ \t\n]*/.exec(text.slice(at))?.[0].length ?? 0;
    const found = form.exec(text.slice(at))?.[0] ?? "";
    at += found.length;
    return found;
  };
  const unit = (): bigint | undefined => {
    const sign = token(/^[-+!~(]/);
    if (sign === "(") {
      const inner = sum();
      return token(/^\)/) === "" ? undefined : inner;
    }
    if (sign !== "") {
      const n = unit();
      return n === undefined ? undefined : sign === "-" ? -n : sign === "~" ? ~n : sign === "!" ? (n === 0n ? 1n : 0n) : n;
    }
    // A name stands for the variable of that name, which is not set: a text that is one is 0.
    return token(/^[A-Za-z_][A-Za-z0-9_]*/) === "" ? constant(token(/^[0-9][0-9A-Za-z@_#]*/)) : 0n;
  };
  const chain = (next: () => bigint | undefined, signs: RegExp, act: (a: bigint, sign: string, b: bigint) => bigint | undefined): bigint | undefined => {
    let n = next();
    for (let sign = token(signs); n !== undefined && sign !== ""; sign = token(signs)) {
      const other = next();
      n = other === undefined ? undefined : act(n, sign, other);
      if (n !== undefined) n = BigInt.asIntN(64, n);
    }
    return n;
  };
  const product = (): bigint | undefined => chain(unit, /^(?:\*(?!\*)|[/%])/, (a, sign, b) => (sign === "*" ? a * b : b === 0n ? undefined : sign === "/" ? a / b : a % b));
  const sum = (): bigint | undefined => chain(product, /^[-+]/, (a, sign, b) => (sign === "+" ? a + b : a - b));
  if (/^[ \t\n]*$/.test(text)) return 0;
  const n = sum();
  return n === undefined || token(/^[\s\S]/) !== "" ? undefined : Number(BigInt.asIntN(64, n));
}
/** `010` is eight, `0x1f` is 31 and `2#101` is five; undefined where a digit is not one of its base. */
function constant(text: string): bigint | undefined {
  const [, named, given = ""] = /^(?:(\d+)#)?(.*)$/.exec(text) ?? [];
  const hex = named === undefined && /^0[xX]/.test(given);
  const base = named !== undefined ? Number(named) : hex ? 16 : given.startsWith("0") ? 8 : 10;
  const digits = hex ? given.slice(2) : given;
  if (text === "" || base < 2 || base > 64) return undefined;
  let n = 0n;
  for (const digit of digits) {
    const small = base <= 36 ? digit.toLowerCase() : digit;
    const value = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ@_".indexOf(small);
    if (value < 0 || value >= base) return undefined;
    n = BigInt.asIntN(64, n * BigInt(base) + BigInt(value));
  }
  return n;
}
