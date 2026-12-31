// Shell patterns, in the shell's own text. A pattern is copied from the shell as it stands and means here what it meant there:
// classes by the locale, and ranges by the locale and the bash. None is written over as a JavaScript expression.
import { atLeast } from "./codes.ts";
import type { Locale, Range } from "./text.ts";
import { badByte, byteText, casesOf, classOf, isAscii, isWide, lowerOf, merged, orderOf, pointsOf } from "./text.ts";

// ---- what a pattern is made of

/** What one place takes: these characters, ranges and classes, or with `not` every other one. */
interface Chars {
  readonly not: boolean;
  readonly ranges: readonly Range[];
  readonly classes: readonly string[];
}
type Part =
  | { readonly kind: "chars"; readonly chars: Chars }
  | { readonly kind: "all"; readonly parts: readonly Part[] }
  | { readonly kind: "any many"; readonly part: Part };

const chars = (not: boolean, ranges: readonly Range[], classes: readonly string[] = []): Part => ({ kind: "chars", chars: { not, ranges, classes } });
const one = (c: number): Part => chars(false, [[c, c]]);
const ANY: Part = chars(true, []);
const NEVER: Part = chars(false, []);
const STAR: Part = { kind: "any many", part: ANY };

const LAST = 0x10ffff;
/** What a text is laid out as before a pattern is laid on it. */
interface Ground {
  readonly loc: Locale;
  /** The highest character there may be: an ASCII text needs only the short form of a class. */
  readonly last: 127 | 255 | typeof LAST;
  /** The characters of the text, where a range is what lies between its ends in the locale's order: only these are asked about. */
  readonly seen?: readonly number[];
}
/** The text as the matcher reads it, one character for each of the locale's: in the C locale each byte is one. */
interface Laid {
  readonly text: string;
  readonly ground: Ground;
}
function lay(loc: Locale, v: string, asBytes: boolean): Laid {
  if (isAscii(v)) return { text: v, ground: { loc, last: 127 } };
  // bash 3.2 asks what a byte is as if it were the character of that number; later ones find it in no class.
  const asked = isWide(loc) && atLeast(loc.bash ?? { major: 5, minor: 0 }, 5, 0) ? { ...loc, ctype: "C", collate: "C" } : loc;
  if (asBytes) return { text: byteText(v), ground: { loc: asked, last: 255 } };
  return { text: v, ground: { loc, last: LAST } };
}

/** The characters of one place, in order. */
function resolved({ not, ranges, classes }: Chars, { loc, last, seen }: Ground): readonly Range[] {
  const listed = seen === undefined ? ranges.filter(([first, end]) => first <= end) : seen.filter((c) => ranges.some((range) => inOrder(loc, last, range, c))).map((c): Range => [c, c]);
  const below = (all: readonly Range[]): readonly Range[] => all.filter(([first]) => first <= last).map(([first, end]) => [first, Math.min(end, last)]);
  const inClass = classes.map((name) => below(classOf(loc, name) ?? []));
  const cased = (all: readonly Range[]): readonly Range[] => (loc.nocase ? inEachCase(loc, all) : all);
  // Where case does not count, bash asks what class the character itself is in, and 3.2 the lower one.
  const known = loc.nocase && isOld(loc) ? inClass.map((all) => cased(all).filter(([c]) => within(all, lowerOf(loc, c)))) : inClass;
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
function inEachCase(loc: Locale, all: readonly Range[]): Range[] {
  const out: Range[] = [];
  for (const [first, end] of all) for (let c = first; c <= end; c++) for (const each of casesOf(loc, c)) out.push([each, each]);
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

/** The part as a JavaScript expression, which fits the same texts. */
function written(part: Part, ground: Ground): string {
  switch (part.kind) {
    case "chars": {
      if (part.chars.not && part.chars.ranges.length + part.chars.classes.length === 0) return "[^]";
      const char = (c: number): string => (ground.last === LAST ? `\\u{${c.toString(16)}}` : `\\x${c.toString(16).padStart(2, "0")}`);
      return `[${resolved(part.chars, ground).map(([first, last]) => (first === last ? char(first) : `${char(first)}-${char(last)}`)).join("")}]`;
    }
    case "all": return part.parts.map((each) => written(each, ground)).join("");
    case "any many": return `(?:${written(part.part, ground)})*`;
  }
}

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

interface List {
  readonly part: Part;
  readonly next: number;
  /** What stood before the first class that is none, where there is one. */
  readonly beforeUnknown: Part | undefined;
}
/** `[…]`, from behind its first mark: undefined when nothing closes it. */
function readList(all: readonly number[], from: number, isClass: (name: string) => boolean): List | undefined {
  let at = from;
  const not = all[at] === 94 || all[at] === 33;
  if (not) at += 1;
  const ranges: Range[] = [];
  const classes: string[] = [];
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
    if (all[at] === 92 && all[at + 1] !== undefined) at += 1;
    at += 1;
    return all[at - 1];
  };
  while (all[at] !== undefined) {
    if (all[at] === 93 && at > start) return { part: chars(not, ranges, classes), next: at + 1, beforeUnknown };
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
  }
  return undefined;
}

// ---- shell patterns: `*`, `?`, `[…]` and `\`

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
      const list = c === 91 ? readList(all, at, (name) => classOf(loc, name) !== undefined) : undefined;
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
/** A shell pattern as an expression over the whole text. */
const wholly = kept((loc, pattern): ((ground: Ground) => RegExp) => {
  const part = globPart(loc, pattern);
  const ready = new Map<number, RegExp>();
  return (ground) => {
    const made = ready.get(ground.last) ?? new RegExp(`^${written(part, ground)}$`, ground.last === LAST ? "u" : "");
    if (ground.seen === undefined) ready.set(ground.last, made);
    return made;
  };
});
/** The characters a pattern is asked about: those of the text in both cases, and its own. */
function seenIn(loc: Locale, pattern: string, text: string): readonly number[] {
  const all = pointsOf(text + pattern);
  return loc.nocase ? [...new Set([...all, ...all.map((c) => lowerOf(loc, c))])] : [...new Set(all)];
}
/** The pattern and the text made ready for each other. Where one of them holds a byte that is no character, bash goes by bytes. */
function laidOn(loc: Locale, pattern: string, v: string): readonly [RegExp, Laid] {
  const asBytes = !isWide(loc) || badByte(v) !== -1 || badByte(pattern) !== -1;
  const laid = lay(loc, v, asBytes);
  const ground: Ground = { ...laid.ground, ...(byOrder(loc) ? { seen: seenIn(loc, pattern, laid.text) } : {}) };
  return [wholly(ground.loc, asBytes ? byteText(pattern) : pattern)(ground), laid];
}

/** `case <v> in <pattern>|<pattern>)`, `[[ <v> == <pattern> ]]`: the whole text fits one. `*` and `?` take a newline and a `/`. */
export function glob(loc: Locale, v: string, ...patterns: readonly string[]): boolean {
  return patterns.some((pattern) => {
    const [expression, laid] = laidOn(loc, pattern, v);
    return expression.test(laid.text);
  });
}
