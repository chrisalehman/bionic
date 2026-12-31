// Patterns, in the shell's own text. A pattern is copied from the shell as it stands and means here what it meant there:
// the longest match at the first place, classes by the locale, and a shell pattern's ranges by the locale and the bash. None is written over as a JavaScript one.
import type { Answer } from "../shapes.ts";
import { atLeast } from "./codes.ts";
import type { Locale, Range } from "./text.ts";
import { badByte, beforeFirst, byteText, casesOf, classOf, fromByteText, isAscii, isWide, LETTERS, lines, lowerOf, merged, orderOf, pointsOf, stopAtBadByte, upperOf } from "./text.ts";

// ---- what a pattern is made of. A shell pattern and an expression are read into the same parts, and one matcher serves both.

/** What one place takes: these characters, ranges and classes, or with `not` every other one. */
interface Chars {
  readonly not: boolean;
  readonly ranges: readonly Range[];
  readonly classes: readonly string[];
}
type Part =
  | { readonly kind: "chars"; readonly chars: Chars }
  | { readonly kind: "all" | "either"; readonly parts: readonly Part[] }
  | { readonly kind: "times"; readonly part: Part; readonly least: number; readonly most: number }
  | { readonly kind: "group"; readonly n: number; readonly part: Part }
  | { readonly kind: "start" | "end" }
  | { readonly kind: "edge"; readonly at: "\\b" | "\\B" | "\\<" | "\\>" };

const chars = (not: boolean, ranges: readonly Range[], classes: readonly string[] = []): Part => ({ kind: "chars", chars: { not, ranges, classes } });
const one = (c: number): Part => chars(false, [[c, c]]);
const ANY: Part = chars(true, []);
const NEVER: Part = chars(false, []);
const STAR: Part = { kind: "times", part: ANY, least: 0, most: Infinity };

const LAST = 0x10ffff;
/** What a text is laid out as before a pattern is laid on it. */
interface Ground {
  readonly loc: Locale;
  /** The highest character there may be: an ASCII text needs only the short form of a class. */
  readonly last: 127 | 255 | typeof LAST;
  /** The characters of the text, where a range is what lies between its ends in the locale's order: only these are asked about. */
  readonly seen?: readonly number[];
  /** A shell pattern is laid on it: where case does not count, bash asks what class the character itself is in, and 3.2 the lower one. */
  readonly forShell?: true;
}
/** The text as the matcher reads it, one character for each of the locale's: in the C locale each byte is one. */
interface Laid {
  readonly text: string;
  readonly ground: Ground;
  /** A piece of `text` as a text again. */
  back(piece: string): string;
  /** A text laid out as `text` is. */
  into(v: string): string;
}
const same = (v: string): string => v;
function lay(loc: Locale, v: string, asBytes = !isWide(loc)): Laid {
  if (isAscii(v)) return { text: v, ground: { loc, last: 127 }, back: same, into: same };
  // bash 3.2 asks what a byte is as if it were the character of that number; later ones find it in no class.
  const asked = isWide(loc) && atLeast(loc.bash ?? { major: 5, minor: 0 }, 5, 0) ? { ...loc, ctype: "C", collate: "C" } : loc;
  if (asBytes) return { text: byteText(v), ground: { loc: asked, last: 255 }, back: fromByteText, into: byteText };
  return { text: v, ground: { loc, last: LAST }, back: same, into: same };
}

/** The characters of one place, in order. */
function resolved({ not, ranges, classes }: Chars, { loc, last, seen, forShell }: Ground): readonly Range[] {
  const listed = seen === undefined ? ranges.filter(([first, end]) => first <= end) : seen.filter((c) => ranges.some((range) => inOrder(loc, last, range, c))).map((c): Range => [c, c]);
  const below = (all: readonly Range[]): readonly Range[] => all.filter(([first]) => first <= last).map(([first, end]) => [first, Math.min(end, last)]);
  const inClass = classes.map((name) => below(classOf(loc, name) ?? []));
  const cased = (all: readonly Range[]): readonly Range[] => (loc.nocase ? inEachCase(all, forShell === true ? (c) => casesOf(loc, c) : (c) => [c, lowerOf(loc, c), upperOf(loc, c)]) : all);
  const known = forShell === undefined ? inClass.map(cased) : loc.nocase && isOld(loc) ? inClass.map((all) => cased(all).filter(([c]) => within(all, lowerOf(loc, c)))) : inClass;
  const list = merged([...cased(below(listed)), ...known.flat()].filter(([first]) => first <= last));
  if (!not) return list;
  const others: Range[] = [];
  let next = 0;
  for (const [first, end] of list) {
    if (first > next) others.push([next, first - 1]);
    next = end + 1;
  }
  return next <= last ? [...others, [next, last]] : others;
}
/** These characters, each in its other cases too, one by one. */
function inEachCase(all: readonly Range[], cases: (c: number) => readonly number[]): Range[] {
  const out: Range[] = [];
  for (const [first, end] of all) for (let c = first; c <= end; c++) for (const each of cases(c)) out.push([each, each]);
  return out;
}
/** Whether a character is in a list that is in order. */
function within(list: readonly Range[], c: number): boolean {
  let [low, high] = [0, list.length - 1];
  while (low <= high) {
    const middle = (low + high) >> 1;
    const [first, end] = list[middle] ?? [0, 0];
    if (c < first) high = middle - 1;
    else if (c > end) low = middle + 1;
    else return true;
  }
  return false;
}
/** Whether a range is what lies between its ends in the locale's order, and not by number: bash 3.2 reads a shell pattern so. */
function byOrder(loc: Locale): boolean {
  return isOld(loc) && orderOf(loc.collate) !== undefined;
}
function inOrder(loc: Locale, highest: number, [first, last]: Range, c: number): boolean {
  if (first === last) return c === first;
  // A byte that is part of a character has no place in the order but its number.
  if (highest === 255 && isWide(loc) && Math.max(first, last, c) > 127) return first <= c && c <= last;
  const order = orderOf(loc.collate);
  const char = String.fromCodePoint(c);
  return order !== undefined && c !== 0 && order(String.fromCodePoint(first), char) <= 0 && order(char, String.fromCodePoint(last)) <= 0;
}

/** The part as a JavaScript expression. It fits the same texts; which of several fits is taken is settled elsewhere. */
function written(part: Part, ground: Ground, lazy = false): string {
  switch (part.kind) {
    case "chars": {
      if (part.chars.not && part.chars.ranges.length + part.chars.classes.length === 0) return "[^]";
      const char = (c: number): string => (ground.last === LAST ? `\\u{${c.toString(16)}}` : `\\x${c.toString(16).padStart(2, "0")}`);
      return `[${resolved(part.chars, ground).map(([first, last]) => (first === last ? char(first) : `${char(first)}-${char(last)}`)).join("")}]`;
    }
    case "all": return part.parts.map((each) => written(each, ground, lazy)).join("");
    case "either": return `(?:${part.parts.map((each) => written(each, ground, lazy)).join("|")})`;
    case "times": {
      const count = part.most === Infinity ? (part.least === 0 ? "*" : part.least === 1 ? "+" : `{${part.least},}`) : part.least === 0 && part.most === 1 ? "?" : `{${part.least},${part.most}}`;
      return `(?:${written(part.part, ground, lazy)})${count}${lazy ? "?" : ""}`;
    }
    case "group": return `(${written(part.part, ground, lazy)})`;
    case "start": return "^";
    case "end": return "$";
    case "edge": {
      const word = written(WORD, ground);
      const [before, after] = [`(?<=${word})(?!${word})`, `(?<!${word})(?=${word})`];
      if (part.at === "\\<") return after;
      if (part.at === "\\>") return before;
      const edge = `(?:^|(?<=${BEHIND})|$|${after}|${before})`;
      return part.at === "\\b" ? edge : `(?!${edge})`;
    }
  }
}
/** What stands for the text behind the place where a search begins anew. */
const BEHIND = "\0";
const WORD: Part = chars(false, [[95, 95]], ["alnum"]);
const flags = (ground: Ground): string => (ground.last === LAST ? "gu" : "g");

/** An answer by the text it was asked with, kept: a pattern is made ready once for each text and locale. */
function kept<T>(make: (loc: Locale, text: string) => T): (loc: Locale, text: string) => T {
  const had = new Map<string, T>();
  return (loc, text) => {
    const key = `${loc.ctype}\0${loc.collate}\0${loc.nocase ? "i" : ""}${loc.bash?.major ?? ""}.${loc.bash?.minor ?? ""}\0${text}`;
    const known = had.get(key);
    if (known !== undefined) return known;
    const made = make(loc, text);
    // A pattern may hold a value, so there may be as many of them as there are values.
    if (had.size > 5000) had.clear();
    had.set(key, made);
    return made;
  };
}

/** How the inside of a list is read. */
interface ListRules {
  /** `!` turns the list round, beside `^`. */
  readonly bang: boolean;
  /** What a `\` at this place stands for, and where the next character is; undefined where it is itself. */
  readonly escape: (all: readonly number[], at: number) => readonly [number, number] | undefined;
}
interface List {
  readonly part: Part;
  readonly next: number;
  /** A range from a later character to an earlier one. A shell pattern and awk have it for one of nothing. */
  readonly fault: boolean;
  /** What stood before the first class that is none, where there is one. */
  readonly beforeUnknown: Part | undefined;
}
/** `[…]`, from behind its first mark: undefined when nothing closes it. */
function readList(all: readonly number[], from: number, rules: ListRules, isClass: (name: string) => boolean): List | undefined {
  let at = from;
  const not = all[at] === 94 || (rules.bang && all[at] === 33);
  if (not) at += 1;
  const ranges: Range[] = [];
  const classes: string[] = [];
  let fault = false;
  let beforeUnknown: Part | undefined;
  const start = at;
  const named = (mark: number): readonly [string, number] | undefined => {
    if (all[at] !== 91 || all[at + 1] !== mark) return undefined;
    for (let end = at + 2; end + 1 < all.length; end++) if (all[end] === mark && all[end + 1] === 93) return [String.fromCodePoint(...all.slice(at + 2, end)), end + 2];
    return undefined;
  };
  const next = (): number | undefined => {
    const single = named(46) ?? named(61);
    if (single !== undefined && [...single[0]].length === 1) {
      at = single[1];
      return single[0].codePointAt(0);
    }
    const escaped = all[at] === 92 ? rules.escape(all, at) : undefined;
    at = escaped?.[1] ?? at + 1;
    return escaped?.[0] ?? all[at - 1];
  };
  while (all[at] !== undefined) {
    if (all[at] === 93 && at > start) return { part: chars(not, ranges, classes), next: at + 1, fault, beforeUnknown };
    const name = named(58);
    if (name !== undefined) {
      at = name[1];
      if (isClass(name[0])) classes.push(name[0]);
      else beforeUnknown ??= not ? NEVER : chars(not, [...ranges], [...classes]);
      continue;
    }
    const first = next();
    let last = first;
    if (all[at] === 45 && all[at + 1] !== 93 && all[at + 1] !== undefined) {
      at += 1;
      last = next();
    }
    if (first === undefined || last === undefined) return undefined;
    ranges.push([first, last]);
    if (first > last) fault = true;
  }
  return undefined;
}

// ---- shell patterns: `*`, `?`, `[…]` and `\`

const GLOB: ListRules = { bang: true, escape: (all, at) => { const c = all[at + 1]; return c === undefined ? undefined : [c, at + 2]; } };
const isOld = (loc: Locale): boolean => loc.bash !== undefined && !atLeast(loc.bash, 5, 0);
const globPart = kept((loc, pattern): Part => {
  const all = pointsOf(pattern);
  const parts: Part[] = [];
  let at = 0;
  while (at < all.length) {
    const c = all[at] ?? 0;
    at += 1;
    if (c === 42) parts.push(...(parts.at(-1) === STAR ? [] : [STAR]));
    else if (c === 63) parts.push(ANY);
    else if (c === 92) parts.push(at < all.length ? one(all[at++] ?? 0) : isOld(loc) ? NEVER : one(c));
    else {
      const list = c === 91 ? readList(all, at, GLOB, (name) => classOf(loc, name) !== undefined) : undefined;
      // bash 3.2 gives up at a class it does not know; a later one passes it over.
      parts.push(list === undefined ? one(c) : inOneCase(loc, (isOld(loc) ? list.beforeUnknown : undefined) ?? list.part));
      at = list?.next ?? at;
    }
  }
  return { kind: "all", parts };
});
/** Where upper and lower case are the same, the ends of a range are taken for lower ones before it is read: `[a-B]` is a and b. */
function inOneCase(loc: Locale, part: Part): Part {
  if (!loc.nocase || part.kind !== "chars") return part;
  return chars(part.chars.not, part.chars.ranges.map(([first, last]) => [lowerOf(loc, first), lowerOf(loc, last)]), part.chars.classes);
}
/** A shell pattern as an expression over the whole text, its start, its end behind a first group, or any place in it. */
type Way = "whole" | "start" | "shortest start" | "end" | "shortest end" | "place";
const inWay = kept((loc, asked): ((ground: Ground) => RegExp) => {
  const way = beforeFirst(asked, ":");
  const part = globPart(loc, asked.slice(way.length + 1));
  const ready = new Map<number, RegExp>();
  const [before, after] = { "start": ["^", ""], "shortest start": ["^", ""], "end": ["^([^]*?)", "$"], "shortest end": ["^([^]*)", "$"], "place": ["", ""] }[way] ?? ["^", "$"];
  return (ground) => {
    const made = ready.get(ground.last) ?? new RegExp(`${before}${written(part, ground, way === "shortest start")}${after}`, flags(ground));
    if (ground.seen === undefined) ready.set(ground.last, made);
    made.lastIndex = 0;
    return made;
  };
});
/** The characters a pattern is asked about: those of the text in both cases, and its own. */
function seenIn(loc: Locale, pattern: string, text: string): readonly number[] {
  const all = pointsOf(text + pattern);
  return loc.nocase ? [...new Set([...all, ...all.map((c) => lowerOf(loc, c))])] : [...new Set(all)];
}
/** The pattern and the text made ready for each other. Where one of them holds a byte that is no character, bash goes by bytes. */
function laidOn(way: Way, loc: Locale, pattern: string, v: string): readonly [RegExp, Laid] {
  const asBytes = !isWide(loc) || badByte(v) !== -1 || badByte(pattern) !== -1;
  const laid = lay(loc, v, asBytes);
  const ground: Ground = { ...laid.ground, forShell: true, ...(byOrder(loc) ? { seen: seenIn(loc, pattern, laid.text) } : {}) };
  return [inWay(ground.loc, `${way}:${asBytes ? byteText(pattern) : pattern}`)(ground), laid];
}

/** `case <v> in <pattern>|<pattern>)`, `[[ <v> == <pattern> ]]`: the whole text fits one. `*` and `?` take a newline and a `/`. */
export function glob(loc: Locale, v: string, ...patterns: readonly string[]): boolean {
  return patterns.some((pattern) => {
    const [expression, laid] = laidOn("whole", loc, pattern, v);
    return expression.test(laid.text);
  });
}
/** A quoted value inside a pattern: `*"$x"*` is `"*" + quoteGlob(x) + "*"`. */
export function quoteGlob(v: string): string {
  return v.replace(/[*?[\]\\!^-]/g, "\\$&");
}
/**
 * What is left of a text when a piece at one end is cut off. bash tries each piece by itself, so of a text with a byte that is no
 * character a piece may still be read by characters. Undefined where the text is not such a one.
 */
function pieceByPiece(loc: Locale, v: string, pattern: string, atEnd: boolean, longest: boolean): string | undefined {
  if (!isWide(loc) || badByte(v) === -1) return undefined;
  const all = byteText(v);
  for (let i = 0; i <= all.length; i++) {
    const at = longest === atEnd ? i : all.length - i;
    const [piece, rest] = atEnd ? [all.slice(at), all.slice(0, at)] : [all.slice(0, at), all.slice(at)];
    if (glob(loc, fromByteText(piece), pattern)) return fromByteText(rest);
  }
  return v;
}
/** `${v#<pattern>}` */
export function dropStart(loc: Locale, v: string, pattern: string): string {
  const old = pieceByPiece(loc, v, pattern, false, false);
  if (old !== undefined) return old;
  const [expression, laid] = laidOn("shortest start", loc, pattern, v);
  const found = expression.exec(laid.text);
  return found === null ? v : laid.back(laid.text.slice(found[0].length));
}
/** `${v##<pattern>}` */
export function dropStartLongest(loc: Locale, v: string, pattern: string): string {
  const old = pieceByPiece(loc, v, pattern, false, true);
  if (old !== undefined) return old;
  const [expression, laid] = laidOn("start", loc, pattern, v);
  const found = expression.exec(laid.text);
  return found === null ? v : laid.back(laid.text.slice(found[0].length));
}
/** `${v%<pattern>}` */
export function dropEnd(loc: Locale, v: string, pattern: string): string {
  const old = pieceByPiece(loc, v, pattern, true, false);
  if (old !== undefined) return old;
  const [expression, laid] = laidOn("shortest end", loc, pattern, v);
  const found = expression.exec(laid.text);
  return found === null ? v : laid.back(found[1] ?? "");
}
/** `${v%%<pattern>}` */
export function dropEndLongest(loc: Locale, v: string, pattern: string): string {
  const old = pieceByPiece(loc, v, pattern, true, true);
  if (old !== undefined) return old;
  const [expression, laid] = laidOn("end", loc, pattern, v);
  const found = expression.exec(laid.text);
  return found === null ? v : laid.back(found[1] ?? "");
}
/** `${v//<pattern>/<by>}`; `first` is `${v/…}`. `by` is read as in `replaceFirst`. */
export function replaceGlob(loc: Locale, v: string, pattern: string, by: string, options?: { readonly first?: boolean }): string {
  // `nocasematch` counts here only in later versions.
  const own: Locale = loc.nocase && isOld(loc) ? { ...loc, nocase: false } : loc;
  if (pattern === "" || (!isOld(loc) && isMiscounted(pattern))) return v;
  // Of an empty value a later bash replaces what a `*` takes, and 3.2 nothing.
  if (v === "") return !isOld(loc) && glob(own, v, pattern) ? newText(loc, by, v) : v;
  let out = "";
  let rest = v;
  for (;;) {
    // What is left is looked at anew: behind the last bad byte bash goes by characters again.
    const piece = firstPiece(own, rest, pattern);
    if (piece !== undefined) {
      const [before, matched, after] = piece;
      out += before + (matched === "" ? "" : newText(loc, by, matched));
      if (options?.first === true || after === "") return out + after;
      rest = after;
      continue;
    }
    const [expression, laid] = laidOn("place", own, pattern, rest);
    let at = 0;
    for (let found = expression.exec(laid.text); found !== null; found = expression.exec(laid.text)) {
      out += laid.back(laid.text.slice(at, found.index)) + newText(loc, by, laid.back(found[0]));
      at = found.index + found[0].length;
      if (options?.first === true || at === laid.text.length) return out + laid.back(laid.text.slice(at));
      if (badByte(rest) !== -1) break;
    }
    if (at === 0 || badByte(rest) === -1) return out + laid.back(laid.text.slice(at));
    rest = laid.back(laid.text.slice(at));
  }
}
/**
 * The first piece that a pattern takes of a text with a byte that is no character, each tried by itself, the longest first, once
 * the whole text has one. Where the pattern has no `*`, a later bash tries only pieces of its length in bytes.
 */
function firstPiece(loc: Locale, v: string, pattern: string): readonly [string, string, string] | undefined {
  const isPlain = !/[*?[]/.test(pattern.replace(/\\[^]/g, ""));
  if (isPlain || !isWide(loc) || badByte(v) === -1) return undefined;
  if (!glob(loc, v, `*${pattern}*`)) return [v, "", ""];
  const all = byteText(v);
  const read = globPart(loc, byteText(pattern));
  const size = read.kind === "all" && !read.parts.includes(STAR) ? read.parts.length : undefined;
  const [least, most] = size === undefined ? [1, all.length] : isOld(loc) ? [1, 4 * size] : [size, size];
  for (let at = 0; at < all.length; at++) {
    for (let end = Math.min(all.length, at + most); end >= at + least; end--) {
      if (glob(loc, fromByteText(all.slice(at, end)), pattern)) return [fromByteText(all.slice(0, at)), fromByteText(all.slice(at, end)), fromByteText(all.slice(end))];
    }
  }
  return [v, "", ""];
}
/**
 * A pattern that a later bash puts nothing in place of, though `case` fits it: it reckons the length of the text first, and counts
 * a `]` right behind `[!`, and a `\` at the end, for one character more than they take.
 */
function isMiscounted(pattern: string): boolean {
  const plain = pattern.replace(/\\[^]/g, "x");
  return plain.endsWith("\\") || (!plain.includes("*") && /\[[!^]\]/.test(plain));
}
/** The new text of `${v/…}`: from bash 5.2 on, a plain `&` in it is what was replaced, and a `\` before one or before itself goes. */
function newText(loc: Locale, by: string, matched: string): string {
  if (loc.bash === undefined || !atLeast(loc.bash, 5, 2)) return by;
  return by.replace(/\\([&\\])|&/g, (_, plain: string | undefined) => plain ?? matched);
}

// ---- expressions

const KINDS = ["ere", "bre", "sedEre", "sedBre", "awkEre"] as const;
type Kind = (typeof KINDS)[number];
/** Those that put new text in the place of what fits. */
type Changing = Exclude<Kind, "ere" | "bre">;
/**
 * A POSIX expression as one tool reads it. It is made ready once for each text and locale, so it may be asked for inside a loop.
 *
 * awk, sed and grep stop at an expression they refuse, and the kit throws where one is made. bash goes on, and there it fits
 * nothing. In a UTF-8 locale sed stops at a text with a byte that is no character, and awk where it comes to that byte before
 * it has its answer: the kit throws there. grep and bash pass such a text over, and no expression fits it.
 */
export interface Expression<K extends Kind = Kind> {
  readonly source: string;
  readonly kind: K;
  readonly loc: Locale;
}
function made<K extends Kind>(kind: K, loc: Locale, source: string): Expression<K> {
  const e = { source, kind, loc };
  ready(e);
  return e;
}
/**
 * An extended one: `grep -E`, and `[[ =~ ]]` where the locale is bash's. `^` and `$` are the ends of the text given.
 * grep's `\s`, `\w`, `\d`, `\b`, `\<` and `\t` are read; bash takes each for the letter alone.
 */
export function ere(loc: Locale, source: string): Expression<"ere"> {
  return made("ere", loc, source);
}
/** A basic one of `grep` with no `-E`. `\(`, `\)`, `\{`, `\}`, `\|`, `\+` and `\?` are the special ones; without the `\` each is itself. */
export function bre(loc: Locale, source: string): Expression<"bre"> {
  return made("bre", loc, source);
}
/** `sed -E`. `\t`, `\r`, `\n` and `\x41` are characters outside a list; `\s`, `\w` and `\b` are the letters alone. */
export function sedEre(loc: Locale, source: string): Expression<"sedEre"> {
  return made("sedEre", loc, source);
}
/** `sed` with no `-E`. `\(`, `\)`, `\{` and `\}` are the special ones; `\|`, `\+` and `\?` are characters. */
export function sedBre(loc: Locale, source: string): Expression<"sedBre"> {
  return made("sedBre", loc, source);
}
/** One of awk's: an extended one, with nothing before a `^`, whose `\t`, `\"`, `\/`, `\\` and octal codes are characters inside a list too. A second `$` on the way through it is refused: awk's takes the end of the text with it. */
export function awkEre(loc: Locale, source: string): Expression<"awkEre"> {
  return made("awkEre", loc, source);
}
/** A value inside an expression, taken as it stands. */
export function quoteEre(v: string): string {
  return v.replace(/[\\^$.*+?()[\]{}|]/g, "\\$&");
}

/** What the kit does not do is said, and not guessed. */
function lack(what: string, source: string): never {
  throw new Error(`the kit does not hold ${what} in an expression: ${source}`);
}
/** An expression read into its parts: `part` is not there when bash refuses it. */
interface Ready extends Expression {
  readonly part: Part | undefined;
  readonly groups: number;
  /** JavaScript's first choice is the longest too, whatever the text. */
  readonly sure: boolean;
  readonly hasChoice: boolean;
  readonly hasEdge: boolean;
  /** For each kind of ground, the JavaScript expression, and what each place takes. */
  readonly forms: Map<number, readonly [RegExp, Map<Part, readonly Range[]>]>;
}
const expression = kept((loc, asked): Ready => {
  const word = beforeFirst(asked, ":");
  const kind = KINDS.find((one) => one === word) ?? "ere";
  const source = asked.slice(word.length + 1);
  const tool = kind === "awkEre" ? "awk" : isSed(kind) ? "sed" : loc.bash === undefined ? "grep" : "bash";
  if (tool !== "bash") stopAtBadByte(loc, source, tool);
  if (tool === "sed" && source === "") lack("what an empty text is to sed, the one used last,", source);
  const refused = tool === "bash" && (source === "" || (isWide(loc) && badByte(source) !== -1));
  const read = refused ? undefined : readExpression(kind, loc, pointsOf(isWide(loc) ? source : byteText(source)));
  if (read === undefined && tool !== "bash") throw new Error(`${tool} stops at an expression it refuses, and the kit with it: ${source}`);
  if (tool === "awk" && read !== undefined && endsIn(read.part) > 1) lack("a $ behind another", source);
  return {
    source, kind, loc, part: read?.part, groups: read?.groups ?? 0,
    sure: read !== undefined && isSure(read.part), hasChoice: read !== undefined && holds(read.part, "either"), hasEdge: read !== undefined && holds(read.part, "edge"), forms: new Map(),
  };
});
const isSed = (kind: Kind): boolean => kind === "sedEre" || kind === "sedBre";
/** How often one way through a part asks for the end of the text. A turn that need not be taken adds none: behind the end it finds nothing more. */
function endsIn(part: Part): number {
  if (part.kind === "end") return 1;
  if (part.kind === "group") return endsIn(part.part);
  if (part.kind === "times") return endsIn(part.part) * Math.max(part.least, 1);
  if (part.kind === "all") return part.parts.reduce((n, each) => n + endsIn(each), 0);
  return part.kind === "either" ? Math.max(...part.parts.map(endsIn)) : 0;
}
/** What stands behind an expression is found again by its text. */
const ready = (e: Expression): Ready => expression(e.loc, `${e.kind}:${e.source}`);

const PLAIN: ListRules = { bang: false, escape: () => undefined };
const AWK: ListRules = { bang: false, escape: awkEscape };
/** `\t`, `\"`, `\101`, `\x41` in awk: the character, and where the next one is. */
function awkEscape(all: readonly number[], at: number): readonly [number, number] | undefined {
  const text = String.fromCodePoint(...all.slice(at + 1, at + 4).map((c) => (c < 128 ? c : 128)));
  const [digits] = /^[0-7]{1,3}/.exec(text) ?? [];
  if (digits !== undefined) return [Number.parseInt(digits, 8) & 255, at + 1 + digits.length];
  const [, hex] = /^x([0-9a-fA-F]{1,2})/.exec(text) ?? [];
  if (hex !== undefined) return [Number.parseInt(hex, 16), at + 2 + hex.length];
  const c = all[at + 1];
  return c === undefined ? undefined : [LETTERS[String.fromCodePoint(c)] ?? c, at + 2];
}
/** grep's letters: a class, or the edge of a word. */
const SHORT: ReadonlyMap<string, Part> = new Map<string, Part>([
  ["s", chars(false, [], ["space"])], ["S", chars(true, [], ["space"])], ["d", chars(false, [], ["digit"])], ["D", chars(true, [], ["digit"])],
  ["w", WORD], ["W", chars(true, [[95, 95]], ["alnum"])],
  ["b", { kind: "edge", at: "\\b" }], ["B", { kind: "edge", at: "\\B" }], ["<", { kind: "edge", at: "\\<" }], [">", { kind: "edge", at: "\\>" }],
]);

/** Reads an expression; undefined where the tool refuses it. */
function readExpression(kind: Expression["kind"], loc: Locale, all: readonly number[]): { readonly part: Part; readonly groups: number } | undefined {
  const basic = kind === "bre" || kind === "sedBre";
  const forSed = isSed(kind);
  const forAwk = kind === "awkEre";
  const forGrep = !forAwk && !forSed && loc.bash === undefined;
  const char = (i: number): string => { const c = all[i]; return c === undefined ? "" : String.fromCodePoint(c); };
  let at = 0;
  let groups = 0;
  let depth = 0;
  /** Whether a special mark stands here: in a basic expression it has a `\` before it. */
  const special = (mark: string): boolean => (basic ? char(at) === "\\" && char(at + 1) === mark && !(forSed && "|+?".includes(mark)) : char(at) === mark);
  const size = basic ? 2 : 1;
  const missing = (what: string): never => lack(what, String.fromCodePoint(...all));

  const either = (): Part | undefined => {
    const parts: Part[] = [];
    for (;;) {
      const part = sequence();
      if (part === undefined) return undefined;
      parts.push(part);
      if (!special("|")) break;
      at += size;
    }
    if (parts.length === 1) return parts[0];
    return parts.some((part) => part.kind === "all" && part.parts.length === 0) ? undefined : { kind: "either", parts };
  };
  const sequence = (): Part | undefined => {
    const parts: Part[] = [];
    while (at < all.length && !special("|") && !(special(")") && (basic || depth > 0))) {
      const first = parts.length === 0 || (basic && parts.length === 1 && parts[0]?.kind === "start");
      const part = atom(first, parts.length === 0);
      const counted = part === undefined ? undefined : times(part);
      if (counted === undefined) return undefined;
      parts.push(counted);
    }
    return { kind: "all", parts };
  };
  /** One part with no count. `first` is where a `*` is itself in a basic expression, `start` where a `^` is the start. */
  const atom = (first: boolean, start: boolean): Part | undefined => {
    if (special("(")) return group();
    const mark = char(at);
    if (mark === "[") {
      const list = readList(all, at + 1, forAwk ? AWK : PLAIN, (name) => classOf(loc, name) !== undefined);
      if (forAwk && list?.beforeUnknown !== undefined) missing("a class that is none");
      if (forAwk && list?.fault === true && list.part.kind === "chars" && !list.part.chars.not && list.part.chars.classes.length === 0 && list.part.chars.ranges.every(([first, end]) => first > end)) missing("a list of nothing");
      // To awk a range from a later character to an earlier one is one of nothing; the others refuse it.
      if (list === undefined || (list.fault && !forAwk) || list.beforeUnknown !== undefined) return undefined;
      at = list.next;
      return list.part;
    }
    if (mark === "\\") return escaped();
    at += 1;
    if (mark === ".") return ANY;
    // awk takes a `^` for a fault where anything stands before it.
    if (mark === "^" && forAwk && !start) return undefined;
    if (mark === "^" && (!basic || start)) return { kind: "start" };
    if (mark === "$" && (!basic || at === all.length || special(")") || special("|"))) return { kind: "end" };
    const isCount = basic ? mark === "*" && !first : "*+?".includes(mark) || (mark === "{" && /[0-9]/.test(char(at)));
    return isCount ? undefined : one(mark.codePointAt(0) ?? 0);
  };
  const group = (): Part | undefined => {
    at += size;
    if (char(at) === "?" && forGrep && !basic) missing("(?");
    groups += 1;
    const n = groups;
    depth += 1;
    const part = either();
    depth -= 1;
    if (part === undefined || !special(")")) return undefined;
    at += size;
    return { kind: "group", n, part };
  };
  const escaped = (): Part | undefined => {
    if (forAwk) {
      const [c, next] = awkEscape(all, at) ?? [];
      if (c === undefined || next === undefined) return missing("a \\ at the end");
      at = next;
      return one(c);
    }
    const letter = char(at + 1);
    if (letter === "" || (basic && (forSed ? "{" : "{+?").includes(letter))) return undefined;
    at += 2;
    if (!forGrep && !forSed) return one(letter.codePointAt(0) ?? 0);
    if (/[0-9]/.test(letter)) missing(`\\${letter}`);
    const hex = letter === "x" ? /^[0-9a-fA-F]{2}/.exec(char(at) + char(at + 1)) : null;
    if (hex !== null) {
      at += 2;
      return one(Number.parseInt(hex[0], 16));
    }
    if (forSed && letter === "x") missing("a \\x with no two digits behind it");
    if (forSed) return one(("nrt".includes(letter) ? LETTERS[letter] : letter.codePointAt(0)) ?? 0);
    return SHORT.get(letter) ?? one(("afnrt".includes(letter) ? LETTERS[letter] : letter.codePointAt(0)) ?? 0);
  };
  /** The part with the counts behind it. */
  const times = (part: Part): Part | undefined => {
    let counted = part;
    for (let more = 0; ; more++) {
      let [least, most] = [0, Infinity];
      // In a basic expression a `*` behind the start is itself.
      if (char(at) === "*" && !(basic && part.kind === "start")) at += 1;
      else if (special("+")) [least, at] = [1, at + size];
      else if (special("?")) [most, at] = [1, at + size];
      else if (special("{") && (basic || /[0-9]/.test(char(at + 1)))) {
        const [form, from = "", comma, to = ""] = (basic ? /^\\\{(\d+)(,?)(\d*)\\\}/ : /^\{(\d+)(,?)(\d*)\}/).exec(String.fromCodePoint(...all.slice(at, at + 16))) ?? [];
        if (form === undefined || (comma === "" && to !== "")) return undefined;
        least = Number(from);
        most = comma === "" ? least : to === "" ? Infinity : Number(to);
        if (least > 255 || most < least || (most > 255 && most !== Infinity)) return undefined;
        at += form.length;
      } else {
        // sed takes a `\+` for a plus sign, and yet refuses it right behind a `*`.
        return forSed && basic && more > 0 && char(at - 1) === "*" && char(at) === "\\" && char(at + 1) === "+" ? undefined : counted;
      }
      // awk alone takes a count behind a count, or behind a `^`.
      if (!forAwk && (more > 0 || part.kind === "start")) return forGrep && !basic && char(at - 1) === "?" ? missing("a count with a ? behind it") : undefined;
      counted = { kind: "times", part: counted, least, most };
    }
  };
  const part = either();
  return part === undefined || at < all.length ? undefined : { part, groups };
}

/** How many characters a part takes, when that is one number. */
function width(part: Part): number | undefined {
  switch (part.kind) {
    case "chars": return 1;
    case "group": return width(part.part);
    case "times": {
      const each = width(part.part);
      if (each === 0) return 0;
      return each === undefined || part.least !== part.most ? undefined : each * part.least;
    }
    case "all": {
      let n = 0;
      for (const each of part.parts) {
        const more = width(each);
        if (more === undefined) return undefined;
        n += more;
      }
      return n;
    }
    case "either": {
      const [first, ...others] = part.parts.map(width);
      return others.every((each) => each === first) ? first : undefined;
    }
    default: return 0;
  }
}
function isSure(part: Part): boolean {
  if (width(part) !== undefined) return true;
  if (part.kind === "group") return isSure(part.part);
  if (part.kind === "times") return width(part.part) !== undefined;
  if (part.kind !== "all") return false;
  const last = part.parts.at(-1);
  if (last?.kind === "end" || (last?.kind === "times" && last.part === ANY && last.most === Infinity)) return true;
  const open = part.parts.filter((each) => width(each) === undefined);
  return open.length === 1 && open.every(isSure);
}
function holds(part: Part, kind: Part["kind"]): boolean {
  if (part.kind === kind) return true;
  if (part.kind === "all" || part.kind === "either") return part.parts.some((each) => holds(each, kind));
  return (part.kind === "group" || part.kind === "times") && holds(part.part, kind);
}

// The longest fit. JavaScript finds where the first one starts and takes the alternative written first; POSIX takes the
// longest, and in it each part from the left as long as it can be. So the places that can be reached from a start, or from an
// end backwards, are followed for every way at once.
interface Look {
  readonly text: string;
  readonly wide: boolean;
  /** The place of the first byte that is no character, or -1, and whether a way through came to it. */
  readonly bad: number;
  met: boolean;
  takes(part: Part, c: number): boolean;
}
type Places = ReadonlySet<number>;
const NONE: Places = new Set();
function through(part: Part, from: Places, step: 1 | -1, look: Look): Places {
  const { text } = look;
  if (from.has(look.bad)) look.met = true;
  switch (part.kind) {
    case "chars": {
      const to = new Set<number>();
      for (const at of from) {
        let first = step === 1 ? at : at - 1;
        if (step === -1 && look.wide && isSecondHalf(text, first)) first -= 1;
        const c = first < 0 ? undefined : text.codePointAt(first);
        if (c !== undefined && look.takes(part, c)) to.add(step === 1 ? first + (c > 0xffff ? 2 : 1) : first);
      }
      return to;
    }
    case "group": return through(part.part, from, step, look);
    case "either": return new Set(part.parts.flatMap((each) => [...through(each, from, step, look)]));
    case "all": {
      let places = from;
      for (const each of step === 1 ? part.parts : [...part.parts].reverse()) places = places.size === 0 ? places : through(each, places, step, look);
      return places;
    }
    case "times": {
      let places = from;
      for (let i = 0; i < part.least && places.size > 0; i++) places = through(part.part, places, step, look);
      const reached = new Set(places);
      for (let i = part.least; i < part.most && places.size > 0; i++) {
        places = new Set([...through(part.part, places, step, look)].filter((at) => !reached.has(at)));
        for (const at of places) reached.add(at);
      }
      return reached;
    }
    case "start": return from.has(0) ? new Set([0]) : NONE;
    case "end": return from.has(text.length) ? new Set([text.length]) : NONE;
    case "edge": {
      const isWord = (at: number): boolean => { const c = text.codePointAt(at); return at >= 0 && c !== undefined && look.takes(WORD, c); };
      return new Set([...from].filter((at) => {
        const [before, after] = [isWord(at - 1 - (look.wide && isSecondHalf(text, at - 1) ? 1 : 0)), isWord(at)];
        if (part.at === "\\<" || part.at === "\\>") return part.at === "\\<" ? !before && after : before && !after;
        // Both ends of what is searched are the edge of a word to grep, whatever stands there.
        return (before !== after || at === 0 || at === text.length || text[at - 1] === BEHIND) === (part.at === "\\b");
      }));
    }
  }
}
function isSecondHalf(text: string, at: number): boolean {
  return at > 0 && (text.codePointAt(at - 1) ?? 0) > 0xffff;
}
function last(places: Iterable<number>, none: number): number {
  let most = -1;
  for (const at of places) most = Math.max(most, at);
  return most === -1 ? none : most;
}
/** A group holds what it took in the last turn of a count, and nothing when it took no part in that one. */
function forget(part: Part, groups: string[]): void {
  if (part.kind === "group") groups[part.n] = "";
  if (part.kind === "group" || part.kind === "times") forget(part.part, groups);
  else if (part.kind === "all" || part.kind === "either") for (const each of part.parts) forget(each, groups);
}
/** What each group took, where the part took the text from one place to another. */
function groupsOf(part: Part, from: number, to: number, look: Look, groups: string[]): void {
  switch (part.kind) {
    case "group":
      groups[part.n] = look.text.slice(from, to);
      return groupsOf(part.part, from, to, look, groups);
    case "either": {
      const took = part.parts.find((each) => through(each, new Set([from]), 1, look).has(to));
      return took === undefined ? undefined : groupsOf(took, from, to, look, groups);
    }
    case "all": {
      // For each part, the places behind it from which the rest can still come to the end.
      const good: Places[] = [new Set([to])];
      for (const each of part.parts.slice(1).reverse()) good.unshift(through(each, good[0] ?? NONE, -1, look));
      let at = from;
      for (const [i, each] of part.parts.entries()) {
        const next = last([...through(each, new Set([at]), 1, look)].filter((place) => good[i]?.has(place) === true), at);
        groupsOf(each, at, next, look, groups);
        at = next;
      }
      return;
    }
    case "times": {
      if (part.least === 0 && part.most === 1) return from === to ? undefined : groupsOf(part.part, from, to, look, groups);
      if (part.least > 0 || part.most !== Infinity) {
        const more: Part[] = part.most === Infinity ? [{ ...part, least: 0 }] : Array.from({ length: part.most - part.least }, () => ({ ...part, least: 0, most: 1 }));
        return groupsOf({ kind: "all", parts: [...Array.from({ length: part.least }, () => part.part), ...more] }, from, to, look, groups);
      }
      const good = through(part, new Set([to]), -1, look);
      for (let at = from; at < to;) {
        const next = last([...through(part.part, new Set([at]), 1, look)].filter((place) => place > at && good.has(place)), to);
        forget(part.part, groups);
        groupsOf(part.part, at, next, look, groups);
        at = next;
      }
      return;
    }
    default: return;
  }
}

/** The text laid out for an expression, and what finds its fits there; undefined where it can have none. */
function searched(e: Expression, v: string): Search | undefined {
  const own = ready(e);
  if (isSed(own.kind)) stopAtBadByte(own.loc, v, "sed");
  // An expression of nothing is not laid on the text: grep has it in every line.
  if (own.part === undefined || (own.kind !== "awkEre" && own.source !== "" && isWide(own.loc) && badByte(v) !== -1)) return undefined;
  const laid = lay(own.loc, v);
  let form = own.forms.get(laid.ground.last);
  if (form === undefined) {
    form = [new RegExp(written(own.part, laid.ground), flags(laid.ground)), new Map()];
    own.forms.set(laid.ground.last, form);
  }
  return new Search(own, own.part, laid, form[0], form[1]);
}
class Search implements Look {
  readonly own: Ready;
  readonly part: Part;
  readonly laid: Laid;
  text: string;
  readonly wide: boolean;
  readonly form: RegExp;
  readonly lists: Map<Part, readonly Range[]>;
  readonly bad: number;
  met = false;
  constructor(own: Ready, part: Part, laid: Laid, form: RegExp, lists: Map<Part, readonly Range[]>) {
    this.own = own;
    this.part = part;
    this.laid = laid;
    this.text = laid.text;
    this.wide = laid.ground.last === LAST;
    this.form = form;
    this.lists = lists;
    this.bad = own.kind === "awkEre" && this.wide ? badByte(laid.text) : -1;
  }
  takes(part: Part, c: number): boolean {
    if (part.kind !== "chars") return false;
    let list = this.lists.get(part);
    if (list === undefined) {
      list = resolved(part.chars, this.laid.ground);
      this.lists.set(part, list);
    }
    return within(list, c);
  }
  has(): boolean {
    // awk asks for the end that comes first, wherever it starts, and is content with it.
    for (let at = 0; at <= this.bad; at = this.behind(at)) {
      for (const end of through(this.part, new Set([at]), 1, this)) if (end <= this.bad) return true;
    }
    if (this.bad !== -1) this.stop();
    this.form.lastIndex = 0;
    return this.form.test(this.text);
  }
  /** The first fit from a place on. */
  from(at: number): Fit | undefined {
    // awk reads on from each place in turn for as long as a longer fit may come.
    for (let start = at; start <= this.bad; start = this.behind(start)) {
      this.met = false;
      const ends = through(this.part, new Set([start]), 1, this);
      if (this.met || ends.has(this.bad)) this.stop();
      if (ends.size > 0) return new Fit(this, start, last(ends, start), undefined);
    }
    this.form.lastIndex = at;
    const found = this.form.exec(this.text);
    if (found === null) return undefined;
    const first = found.index + found[0].length;
    const end = this.own.sure ? first : last(through(this.part, new Set([found.index]), 1, this), first);
    return new Fit(this, found.index, end, first === end && !this.own.hasChoice ? found : undefined);
  }
  /** The place behind the character that stands at this one. */
  behind(at: number): number {
    return at + ((this.text.codePointAt(at) ?? 0) > 0xffff ? 2 : 1);
  }
  stop(): never {
    throw new Error("awk stops at a byte that is no character, and the kit with it");
  }
}
/** A fit. Its texts are cut out when they are asked for, since most callers want one of them. */
class Fit implements Match {
  readonly search: Search;
  readonly start: number;
  readonly end: number;
  readonly found: RegExpExecArray | undefined;
  constructor(search: Search, start: number, end: number, found: RegExpExecArray | undefined) {
    this.search = search;
    this.start = start;
    this.end = end;
    this.found = found;
  }
  get before(): string {
    return this.search.laid.back(this.search.text.slice(0, this.start));
  }
  get text(): string {
    return this.search.laid.back(this.search.text.slice(this.start, this.end));
  }
  get after(): string {
    return this.search.laid.back(this.search.text.slice(this.end));
  }
  get groups(): readonly string[] {
    const { own, part, laid, text } = this.search;
    const groups = Array.from({ length: own.groups + 1 }, (_, i) => this.found?.[i] ?? "");
    groups[0] = text.slice(this.start, this.end);
    if (this.found === undefined) groupsOf(part, this.start, this.end, this.search, groups);
    return groups.map((each) => laid.back(each));
  }
}
/**
 * Each fit in turn. One of nothing, right behind another, does not count. `anew`: the next search begins behind a fit, and does
 * not see it. `by byte`: behind a fit of nothing the next search begins one byte on, and awk stops where that is inside a character.
 */
function* fits(search: Search, how?: "anew" | "by byte"): Iterable<Fit> {
  let behind = -1;
  for (let at = 0; at <= search.text.length;) {
    const fit = search.from(at);
    if (fit === undefined) return;
    const empty = fit.end === fit.start;
    if (!empty || fit.start !== behind) yield fit;
    if (how === "by byte" && empty && search.wide && (search.text.codePointAt(fit.end) ?? 0) > 127) throw new Error(`awk stops inside a character behind a fit of nothing, and the kit with it: ${search.own.source}`);
    if (how === "anew" && search.own.hasEdge) search.text = BEHIND.repeat(fit.end) + search.text.slice(fit.end);
    if (!empty) behind = fit.end;
    at = empty ? search.behind(fit.end) : fit.end;
  }
}

/**
 * One place an expression fits. `groups[0]` is `text`; a group that took no part is empty. `BASH_REMATCH` is `groups`, but for a
 * group inside a counted one, as in `((a)|b)+`, that the last turn passed by: bash leaves a text of no meaning there.
 */
export interface Match {
  readonly before: string;
  readonly text: string;
  readonly after: string;
  readonly groups: readonly string[];
}
/** `[[ v =~ e ]]`, awk's `v ~ /e/` */
export function test(e: Expression, v: string): boolean {
  return searched(e, v)?.has() ?? false;
}
/** The first place it fits, or undefined. Where a program goes on by RSTART and RLENGTH, use `awkMatch`. */
export function match(e: Expression, v: string): Match | undefined {
  return searched(e, v)?.from(0);
}
/** The text after a replacement and how many were made. `sed -n 's/…/…/p'` prints the line only when `n` is above 0. */
export interface Replaced {
  readonly text: string;
  readonly n: number;
}
/** The pieces of a text between the fits of an expression, as awk parts a line. A fit of nothing parts nothing. */
export function between(e: Expression<"awkEre">, v: string): readonly string[] {
  const search = searched(e, v);
  if (search === undefined) return [v];
  const { laid, text } = search;
  const out: string[] = [];
  let at = 0;
  for (const fit of fits(search)) {
    if (fit.end === fit.start) continue;
    out.push(laid.back(text.slice(at, fit.start)));
    at = fit.end;
  }
  return [...out, laid.back(text.slice(at))];
}
/** `s/<e>/<by>/`, awk's `sub`. A text is put in as it stands; `&` and `\1` are a function's work: `(m) => m.groups[1] ?? ""`. */
export function sub(e: Expression<Changing>, by: string | ((m: Match) => string), v: string): Replaced {
  return replaced(e, by, v, false);
}
/** `s/<e>/<by>/g`, awk's `gsub`. */
export function gsub(e: Expression<Changing>, by: string | ((m: Match) => string), v: string): Replaced {
  return replaced(e, by, v, true);
}
function replaced(e: Expression<Changing>, by: string | ((m: Match) => string), v: string, every: boolean): Replaced {
  const search = searched(e, v);
  if (search === undefined) return { text: v, n: 0 };
  const { laid, text } = search;
  let out = "";
  let at = 0;
  let n = 0;
  for (const fit of fits(search, e.kind === "awkEre" ? "by byte" : undefined)) {
    // Put together as bytes where the text is, so two halves of a character that meet are one again.
    out += text.slice(at, fit.start) + laid.into(typeof by === "string" ? by : by(fit));
    at = fit.end;
    n += 1;
    if (!every) break;
  }
  return { text: n === 0 ? v : laid.back(out + text.slice(at)), n };
}

// ---- grep

/** The lines that pass, each with its newline, and grep's status: 0 when there is one, 1 when there is none. `most` is `-m`, `not` is `-v`. */
export function grepLines(text: string, passes: (line: string) => boolean, options?: { readonly not?: boolean; readonly most?: number }): Answer<0 | 1> {
  let out = "";
  let n = 0;
  for (const line of lines(text)) {
    if (n === options?.most) break;
    if (passes(line) === (options?.not === true)) continue;
    out += `${line}\n`;
    n += 1;
  }
  return { out, rc: n > 0 ? 0 : 1 };
}
/** `grep -o`: each match on a line of its own. */
export function grepOnly(text: string, e: Expression<"ere" | "bre">): Answer<0 | 1> {
  let out = "";
  let rc: 0 | 1 = 1;
  for (const line of lines(text)) {
    const search = searched(e, line);
    if (search === undefined) continue;
    for (const fit of fits(search, "anew")) {
      rc = 0;
      if (fit.end > fit.start) out += `${fit.text}\n`;
    }
  }
  return { out, rc };
}
/** `grep -F <patterns>` as the test of one line: a newline in `patterns` parts them, an empty one is in every line. `whole` is `-x`. */
export function fixed(loc: Locale, patterns: string, options?: { readonly whole?: boolean }): (line: string) => boolean {
  stopAtBadByte(loc, patterns, "grep");
  const plain = (v: string): string => (loc.nocase ? pointsOf(v).map((c) => String.fromCodePoint(lowerOf(loc, c))).join("") : v);
  const wanted = plain(patterns).split("\n");
  const every = options?.whole !== true && wanted.includes("");
  return (line) => {
    if (every) return true;
    if (isWide(loc) && badByte(line) !== -1) return false;
    const text = plain(line);
    return wanted.some((each) => (options?.whole === true ? text === each : text.includes(each)));
  };
}
