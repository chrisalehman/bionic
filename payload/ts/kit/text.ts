// Text as the shell holds it. A string is UTF-8 text; a byte that is not UTF-8 is held as one lone surrogate,
// U+DC80 to U+DCFF, so what is read and written back keeps its bytes. bash counts characters and orders by a locale;
// most tools count bytes. Each name says which.
import { Buffer, isUtf8 } from "node:buffer";
import { existsSync, readFileSync } from "node:fs";
import type { BashVersion, LocaleName, Shell } from "../shapes.ts";
import { atLeast } from "./codes.ts";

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
   * in en_US.UTF-8, and `[[ a < b ]]` goes by byte. Under 5.3 the range is a to z, and `[[ a < b ]]` follows `collate`.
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
  for (let c = 0; c < 256; c++) {
    types.push([c, c, view.getUint32(40 + 4 * c, true)]);
    lower.set(c, view.getInt32(1064 + 4 * c, true));
  }
  let at = 3132;
  for (const [i, count] of [view.getInt32(3112, true), view.getInt32(3116, true)].entries()) {
    for (const end = at + 12 * count; at < end; at += 12) {
      const [first, last, what] = [view.getInt32(at, true), view.getInt32(at + 4, true), view.getUint32(at + 8, true)];
      if (i === 0) types.push([first, last, what]);
      else for (let c = first; c <= last; c++) lower.set(c, what + c - first);
    }
  }
  const classes = once((asked) => {
    const mark = MARKS.get(asked);
    return mark === undefined ? undefined : merged(types.filter(([, , what]) => (what & mark) !== 0).map(([first, last]) => [first, last]));
  });
  return { classes, lower };
});
const plainLetters: Letters = {
  classes: (name) => ASCII.get(name),
  lower: new Map(Array.from({ length: 26 }, (_, i) => [65 + i, 97 + i])),
};
/** The classes as Unicode has them, for a system whose own table is not one the kit reads. */
function guessedLetters(): Letters {
  const by: ReadonlyMap<string, RegExp> = new Map([
    ["alpha", /[\p{L}\p{Nl}]/u], ["cntrl", /[\p{Cc}\u2028\u2029]/u], ["digit", /[0-9]/u], ["graph", /[^\p{Z}\p{C}]/u], ["lower", /\p{Ll}/u], ["punct", /[\p{P}\p{S}]/u],
    ["space", /[\s\x85]/u], ["upper", /\p{Lu}/u], ["xdigit", /[0-9A-Fa-f]/u], ["blank", /[\t\p{Zs}]/u], ["print", /[^\p{Zl}\p{Zp}\p{C}]/u], ["alnum", /[\p{L}\p{Nl}\p{Nd}]/u],
  ]);
  const lower = new Map<number, number>();
  for (let c = 0; c < 0x1f000; c++) {
    if (c >= 0xd800 && c < 0xe000) continue;
    const one = String.fromCodePoint(c);
    const down = [...one.toLowerCase()];
    if (down.length === 1 && down[0] !== one) lower.set(c, down[0]?.codePointAt(0) ?? c);
  }
  const classes = once((name) => {
    const test = by.get(name);
    if (test === undefined) return undefined;
    const found: Range[] = [];
    for (let c = 0; c < 0x32000; c++) if (!(c >= 0xd800 && c < 0xe000) && test.test(String.fromCodePoint(c))) found.push([c, c]);
    return merged(found);
  });
  return { classes, lower };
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
/** The lower case of a character, or the character itself where it has none. */
export function lowerOf(loc: Locale, c: number): number {
  return letters(isWide(loc) ? loc.ctype : "C").lower.get(c) ?? c;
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
export function isAscii(v: string): boolean {
  return !/[^\x00-\x7f]/.test(v);
}
/** Where the first byte stands that is no part of a character, or -1. */
export function badByte(v: string): number {
  return v.search(/[\u{dc80}-\u{dcff}]/u);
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

// ---- splitting. `read` and an unquoted value cut one line in different places: use the one the shell used.

/** So many names, so many texts. */
export type Names<N extends number, Have extends readonly string[] = readonly []> = Have["length"] extends N ? Have : Names<N, readonly [...Have, string]>;

/**
 * `IFS=<ifs> read -r a b c` on one line: a text for each name, empty when there is nothing left. Blanks, tabs and
 * newlines in `ifs` merge and are trimmed, so an empty middle field is lost; any other mark does not merge. The last
 * name takes the rest of the line. An empty `ifs` cuts nothing. A mark outside ASCII is refused, here and in `splitWords`:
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
/** An unquoted `$v` under `set -f`: `for w in $v`. Without `set -f` file names are expanded too: that is `expandWords` of the files. */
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

// ---- cutting at a fixed text. A text without it comes back whole.

/** `${v%%<sep>*}` */
export function beforeFirst(v: string, sep: string): string {
  const at = v.indexOf(sep);
  return at === -1 ? v : v.slice(0, at);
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
