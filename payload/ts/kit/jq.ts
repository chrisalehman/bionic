// jq's own ways with JSON. A filter becomes plain code over these; each name says the filter it stands for.
import { chars, compareBytes, decode, encode, type Locale } from "./text.ts";

/** A number whose text would change if it were printed from a JavaScript one: `1.0`, or more digits than fit. */
export interface JsonNumber {
  readonly value: number;
  readonly literal: string;
}
/** An object keeps the order its keys were written in. */
export type JsonObject = ReadonlyMap<string, Json>;
export type Json = null | boolean | number | string | JsonNumber | readonly Json[] | JsonObject;

/** What makes jq stop with status 5: `null` is no fault, a wrong kind of value is. `f?` is a catch of this. Its text is not jq's to the letter. */
export class JqError extends Error {}

// ---- reading

/** `fromjson`: a text that is not one value of JSON is a JqError. jq refuses half of an emoji's pair, which `JSON.parse` takes. */
export function fromJson(text: string): Json {
  const all = [...values(text)];
  const [first] = all;
  if (first === undefined) throw new JqError("Expected JSON value");
  if (all.length > 1) throw new JqError("Unexpected extra JSON values");
  return first;
}
/** jq over its input: each value in turn. At a fault in the text it throws, after the values before it. */
export function values(text: string): Iterable<Json> {
  return reading(text);
}
function* reading(text: string): Iterable<Json> {
  const stack: Open[] = [];
  let next: Json | undefined;
  const put = (v: Json): void => {
    if (next !== undefined) throw new JqError("Expected separator between values");
    next = v;
  };
  const add = (key: string, v: Json): void => {
    const under = stack.at(-1);
    if (under?.kind === "object") under.map.set(key, v);
  };
  const closed = (mark: "]" | "}"): Json => {
    const top = stack.pop();
    if (mark === "]") {
      if (top?.kind !== "array") throw new JqError("Unmatched ']'");
      if (next === undefined && top.list.length > 0) throw new JqError("Expected another array element");
      return next === undefined ? top.list : [...top.list, next];
    }
    if (top?.kind === "key" && next !== undefined) {
      add(top.key, next);
      const under = stack.pop();
      if (under?.kind === "object") return under.map;
    }
    if (top?.kind !== "object") throw new JqError(top === undefined || top.kind === "array" || next === undefined ? "Unmatched '}'" : "Objects must consist of key:value pairs");
    if (next !== undefined) throw new JqError("Objects must consist of key:value pairs");
    if (top.map.size > 0) throw new JqError("Expected another key-value pair");
    return top.map;
  };
  const structure = (mark: string): void => {
    const top = stack.at(-1);
    if (mark === "[" || mark === "{") {
      if (next !== undefined) throw new JqError("Expected separator between values");
      if (stack.length > 10_000) throw new JqError("Exceeds depth limit for parsing");
      stack.push(mark === "[" ? { kind: "array", list: [] } : { kind: "object", map: new Map() });
    } else if (mark === ":") {
      if (next === undefined) throw new JqError("Expected string key before ':'");
      if (top?.kind !== "object") throw new JqError("':' not as part of an object");
      if (typeof next !== "string") throw new JqError("Object keys must be strings");
      stack.push({ kind: "key", key: next });
      next = undefined;
    } else if (mark === ",") {
      if (next === undefined) throw new JqError("Expected value before ','");
      if (top === undefined) throw new JqError("',' not as part of an array or an object");
      if (top.kind === "object") throw new JqError("Objects must consist of key:value pairs");
      if (top.kind === "array") top.list.push(next);
      else {
        stack.pop();
        add(top.key, next);
      }
      next = undefined;
    } else if (mark === "]" || mark === "}") {
      const made = closed(mark);
      next = made;
    }
  };
  const token = /[ \t\r\n]+|([[\]{},:])|"([^"\\]*(?:\\[^][^"\\]*)*)("?)|([^ \t\r\n[\]{},:"]+)/gy;
  token.lastIndex = text.startsWith("\ufeff") ? 1 : 0;
  for (let found = token.exec(text); found !== null; found = token.exec(text)) {
    const [, mark, inside, end, word] = found;
    if (word !== undefined) {
      put(literal(word));
      // A mark right behind a word that opens nothing is read with it, so its fault comes before the word is given.
      if (/[\]},:]/.test(text[token.lastIndex] ?? "")) continue;
    } else if (inside !== undefined) {
      if (end === "") throw new JqError("Unfinished string");
      put(unquoted(inside));
    } else if (mark !== undefined) structure(mark);
    if (stack.length === 0 && next !== undefined) {
      yield next;
      next = undefined;
    }
  }
  if (stack.length > 0) throw new JqError("Unfinished JSON term");
}
/** What is open where a text of JSON is being read. */
type Open =
  | { readonly kind: "array"; readonly list: Json[] }
  | { readonly kind: "object"; readonly map: Map<string, Json> }
  | { readonly kind: "key"; readonly key: string };

/** `true`, `null` or a number. jq reads more numbers than JSON has: `01`, `.5`, `+1` and `nan`. */
function literal(word: string): Json {
  if (word === "true" || word === "false") return word === "true";
  if (word === "null") return null;
  const [, minus = "", whole = "", part = "", power = "0", name] = /^(?:\+|(-))?(?:(?=\.?[0-9])([0-9]*)(?:\.([0-9]*))?(?:[eE]([-+]?[0-9]+))?|(inf|infinity|nan))$/i.exec(word) ?? [];
  if (name !== undefined) return /^n/i.test(name) ? NaN : minus === "" ? Infinity : -Infinity;
  if (whole + part === "") throw new JqError(/^[tfn]/.test(word) ? "Invalid literal" : "Invalid numeric literal");
  const text = minus + canonical((whole + part).replace(/^0+(?=.)/, ""), Number(power) - part.length);
  const value = Number(text);
  return made(value) === text ? value : { value, literal: text };
}
/** The digits and the power of ten of a number as jq writes one it has read: `1.0`, `1E+2`, `0.00001`. */
function canonical(digits: string, power: number): string {
  const places = digits.length + power;
  if (power <= 0 && places > -6) return power === 0 ? digits : places > 0 ? `${digits.slice(0, places)}.${digits.slice(places)}` : `0.${"0".repeat(-places)}${digits}`;
  const first = digits.length === 1 ? digits : `${digits.slice(0, 1)}.${digits.slice(1)}`;
  return `${first}E${places - 1 < 0 ? "-" : "+"}${Math.abs(places - 1)}`;
}
/** A number that a filter made, as jq prints it: the shortest digits that are that number. */
function made(n: number): string {
  if (Number.isNaN(n)) return "null";
  if (!Number.isFinite(n)) return n < 0 ? "-1.7976931348623157e+308" : "1.7976931348623157e+308";
  const [, minus = "", first = "", more = "", power = ""] = /^(-?)(\d)(?:\.(\d+))?e([-+]\d+)$/.exec(n.toExponential()) ?? [];
  const sign = Object.is(n, -0) ? "-" : minus;
  const [digits, point] = [first + more, Number(power) + 1];
  if (n !== 0 && (point <= -4 || point > digits.length + 15)) return `${sign}${first}${more === "" ? "" : "."}${more}e${point - 1 < 0 ? "-" : "+"}${String(Math.abs(point - 1)).padStart(2, "0")}`;
  if (point <= 0) return `${sign}0.${"0".repeat(-point)}${digits}`;
  return sign + (digits.length <= point ? digits.padEnd(point, "0") : `${digits.slice(0, point)}.${digits.slice(point)}`);
}
/** The inside of a string: its escapes become characters. */
function unquoted(inside: string): string {
  if (/[\x00-\x1f]/.test(inside)) throw new JqError("Invalid string: control characters from U+0000 through U+001F must be escaped");
  if (!inside.includes("\\")) return whole(inside);
  return whole(inside.replace(/\\(?:u([dD][89abAB][0-9a-fA-F]{2})(?:\\u([dD][c-fC-F][0-9a-fA-F]{2}))?|u([0-9a-fA-F]{4})|([^]))/g, (_, high?: string, low?: string, code?: string, letter?: string) => {
    if (high !== undefined) {
      if (low === undefined) throw new JqError("Invalid \\uXXXX\\uXXXX surrogate pair escape");
      return String.fromCharCode(Number.parseInt(high, 16), Number.parseInt(low, 16));
    }
    if (code !== undefined) return /^d[c-f]/i.test(code) ? "\ufffd" : String.fromCharCode(Number.parseInt(code, 16));
    const char = ESCAPES.get(letter ?? "");
    if (char === undefined) throw new JqError(letter === "u" ? "Invalid \\uXXXX escape" : "Invalid escape");
    return char;
  }));
}
const ESCAPES: ReadonlyMap<string, string> = new Map([["b", "\b"], ["f", "\f"], ["n", "\n"], ["r", "\r"], ["t", "\t"], ["\\", "\\"], ["\"", "\""], ["/", "/"]]);
/** A text as jq holds it: where bytes are no character, each beginning of one is the mark for that, and so is each byte that begins none. */
function whole(text: string): string {
  if (text.isWellFormed()) return text;
  const all = encode(text);
  let out = "";
  let good = 0;
  for (let at = 0; at < all.length;) {
    const lead = all[at] ?? 0;
    const size = lead < 0x80 ? 1 : lead < 0xc2 || lead > 0xf4 ? 0 : lead < 0xe0 ? 2 : lead < 0xf0 ? 3 : 4;
    let end = at + 1;
    // Where the text ends before the character could, all that is left goes with it.
    if (size > 1 && at + size > all.length) end = all.length;
    else while (end < at + size && ((all[end] ?? 0) & 0xc0) === 0x80) end += 1;
    const piece = decode(all.subarray(at, end));
    if (size === 0 || end < at + size || !piece.isWellFormed()) {
      out += `${decode(all.subarray(good, at))}\ufffd`;
      good = end;
    }
    at = end;
  }
  return out + decode(all.subarray(good));
}
/** `jq -R 'fromjson? | …'`: the filter over each line that is JSON, and what it prints, a newline after each. A line that is not, and a fault in the filter, are passed over. */
export function perLine(lines: Iterable<string>, filter: (v: Json, print: (text: string) => void) => void): string {
  let out = "";
  for (const line of lines) {
    try {
      filter(fromJson(line), (text) => { out += `${text}\n`; });
    } catch (error) {
      if (!(error instanceof JqError)) throw error;
    }
  }
  return out;
}

// ---- asking

const isList = (v: Json): v is readonly Json[] => Array.isArray(v);
const isObject = (v: Json): v is JsonObject => v instanceof Map;
const isNumber = (v: Json): v is number | JsonNumber => typeof v === "number" || (typeof v === "object" && v !== null && "literal" in v);

/** `.key`: null when it is not there or `v` is null; a JqError when `v` is no object. */
export function get(v: Json, key: string): Json {
  if (v === null) return null;
  if (!isObject(v)) throw new JqError(`Cannot index ${kindOf(v)} with string "${key}"`);
  return v.get(key) ?? null;
}
/** `.key?`: undefined, which is jq's `empty`, where `.key` is a fault. */
export function maybe(v: Json | undefined, key: string): Json | undefined {
  return v === undefined || (v !== null && !isObject(v)) ? undefined : get(v, key);
}
/** `a // b`: `b` when `a` is null, false or empty. */
export function or(a: Json | undefined, b: Json): Json {
  return a !== undefined && truthy(a) ? a : b;
}
/** `if v`, `select(v)`: everything but null and false, 0 and the empty text too. */
export function truthy(v: Json | undefined): boolean {
  return v !== undefined && v !== null && v !== false;
}
/** `type` */
export function kindOf(v: Json): "null" | "boolean" | "number" | "string" | "array" | "object" {
  if (v === null) return "null";
  if (typeof v === "boolean") return "boolean";
  if (typeof v === "string") return "string";
  return isNumber(v) ? "number" : isList(v) ? "array" : "object";
}
/** `.[]` of an array or an object: a JqError for anything else, null too. */
export function items(v: Json): readonly Json[] {
  if (v !== null && isList(v)) return v;
  if (v !== null && isObject(v)) return [...v.values()];
  throw new JqError(`Cannot iterate over ${kindOf(v)} (${toJson(v)})`);
}
/** `keys` of an object: in order; `to_entries` keeps the object's own: `[...v]`. The kit does not hold the `keys` of an array, which are its places. */
export function keys(v: Json): readonly string[] {
  if (isObject(v)) return [...v.keys()].sort(compareBytes);
  if (v !== null && isList(v)) throw new Error("the kit does not hold the keys of an array");
  throw new JqError(`${kindOf(v)} (${toJson(v)}) has no keys`);
}
const UTF8: Locale = { ctype: "UTF-8", collate: "C", nocase: false };
/** `length`: characters of a text, items, keys; a number without its sign; 0 for null. */
export function length(v: Json): number {
  if (v === null) return 0;
  if (typeof v === "string") return chars(UTF8, v);
  if (isNumber(v)) return Math.abs(valueOf(v));
  if (isList(v)) return v.length;
  if (isObject(v)) return v.size;
  throw new JqError(`boolean (${v}) has no length`);
}
const valueOf = (v: number | JsonNumber): number => (typeof v === "number" ? v : v.value);
/** `a == b`: 1 and 1.0 are equal, and the order of keys does not count. */
export function equal(a: Json, b: Json): boolean {
  return order(a, b) === 0;
}
/** `a < b`, `sort`, `unique`, `group_by`: null, false, true, numbers, texts by code point, arrays, objects. */
export function order(a: Json, b: Json): number {
  // `nan` is before every number, and before itself.
  if (typeof a === "number" && Number.isNaN(a)) return rank(b) < 3 ? 1 : -1;
  if (typeof b === "number" && Number.isNaN(b)) return rank(a) < 3 ? -1 : 1;
  const ranks = rank(a) - rank(b);
  if (ranks !== 0 || a === null || b === null) return ranks;
  if (typeof a === "string" && typeof b === "string") return compareBytes(a, b);
  if (isNumber(a) && isNumber(b)) return orderNumbers(a, b);
  if (isList(a) && isList(b)) return orderLists(a, b);
  if (!isObject(a) || !isObject(b)) return 0;
  const [mine, other] = [keys(a), keys(b)];
  const found = orderLists(mine, other);
  return found === 0 ? orderLists(mine.map((key) => get(a, key)), other.map((key) => get(b, key))) : found;
}
function rank(v: Json): number {
  return v === false ? 1 : v === true ? 2 : ["null", "boolean", "", "number", "string", "array", "object"].indexOf(kindOf(v));
}
function orderLists(a: readonly Json[], b: readonly Json[]): number {
  for (const [i, one] of a.entries()) {
    const other = b[i];
    const found = other === undefined ? 1 : order(one, other);
    if (found !== 0) return found;
  }
  return a.length - b.length;
}
/** Two numbers that were read are compared digit by digit, since they may be longer than a JavaScript number holds. */
function orderNumbers(a: number | JsonNumber, b: number | JsonNumber): number {
  const [x, y] = [valueOf(a), valueOf(b)];
  if (x !== y || (typeof a === "number" && typeof b === "number")) return x < y ? -1 : x > y ? 1 : 0;
  const read = (v: number | JsonNumber): readonly [bigint, number] => {
    const [, minus = "", first = "", part = "", power = "0"] = /^(-?)(\d+)(?:\.(\d+))?(?:[eE]([-+]\d+))?$/.exec(toJson(v)) ?? [];
    return [BigInt(minus + first + part), Number(power) - part.length];
  };
  const [[m, i], [n, j]] = [read(a), read(b)];
  if (m === 0n || n === 0n || Math.abs(i - j) > 10_000) return 0;
  const [p, q] = [m * 10n ** BigInt(Math.max(i - j, 0)), n * 10n ** BigInt(Math.max(j - i, 0))];
  return p < q ? -1 : p > q ? 1 : 0;
}

// ---- making and printing

/** `join(by)`: null is an empty text; an array or an object in it is a JqError. */
export function join(list: readonly Json[], by: string): string {
  return list.map((v) => {
    if (v === null) return "";
    const kind = kindOf(v);
    if (kind === "array" || kind === "object") throw new JqError(`string and ${kind} (${toJson(v)}) cannot be added`);
    return rawText(v);
  }).join(by);
}
/** `{"a": 1}`: an object to print. */
export function object(entries: Iterable<readonly [string, Json]>): JsonObject {
  return new Map(entries);
}

/** `tostring`, `\( )`, and what `jq -r` prints: a text as it is, anything else as `toJson`. */
export function rawText(v: Json): string {
  return typeof v === "string" ? whole(v) : toJson(v);
}
/** `tojson`, `jq -c`; `indent` is jq with no `-c`, `sorted` is `-S`. No newline at the end. */
export function toJson(v: Json, options?: { readonly indent?: boolean; readonly sorted?: boolean }): string {
  return printed(v, options?.indent === true ? "\n" : "", options?.sorted === true);
}
/** `line` is what a new line starts with, a newline and its blanks, or nothing where all is on one line. */
function printed(v: Json, line: string, sorted: boolean): string {
  if (v === null || typeof v === "boolean") return String(v);
  if (typeof v === "string") return JSON.stringify(whole(v)).replaceAll("\x7f", "\\u007f");
  if (isNumber(v)) return typeof v === "number" ? made(v) : v.literal;
  const more = line === "" ? "" : `${line}  `;
  const [open, close] = isList(v) ? ["[", "]"] : ["{", "}"];
  const all = isList(v) ? v.map((one) => printed(one, more, sorted)) : (sorted ? keys(v).map((key) => [key, get(v, key)] as const) : [...v]).map(([key, one]) => `${printed(key, "", false)}:${line === "" ? "" : " "}${printed(one, more, sorted)}`);
  return all.length === 0 ? open + close : `${open}${more}${all.join(`,${more}`)}${line}${close}`;
}
/** `@tsv` */
export function tsv(row: readonly Json[]): string {
  return row.map((v) => {
    if (typeof v === "string") return whole(v).replace(/[\t\n\r\\\0]/g, (char) => ({ "\0": "\\0", "\t": "\\t", "\n": "\\n", "\r": "\\r" })[char] ?? "\\\\");
    if (v === null) return "";
    const kind = kindOf(v);
    if (kind === "array" || kind === "object") throw new JqError(`${kind} (${toJson(v)}) is not valid in a csv row`);
    return toJson(v);
  }).join("\t");
}
