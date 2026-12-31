// jq's own ways with JSON. A filter becomes plain code over these; each name says the filter it stands for.
import { unwritten } from "./unwritten.ts";

/** A number whose text would change if it were printed from a JavaScript one: `1.0`, or more digits than fit. */
export interface JsonNumber {
  readonly value: number;
  readonly literal: string;
}
/** An object keeps the order its keys were written in. */
export type JsonObject = ReadonlyMap<string, Json>;
export type Json = null | boolean | number | string | JsonNumber | readonly Json[] | JsonObject;

/** What makes jq stop with status 5: `null` is no fault, a wrong kind of value is. `f?` is a catch of this. */
export class JqError extends Error {}

/** `fromjson`: a text that is not one value of JSON is a JqError. jq refuses half of an emoji's pair, which `JSON.parse` takes. */
export function fromJson(text: string): Json {
  return unwritten("fromJson");
}
/** jq over its input: each value in turn. At a fault in the text it throws, after the values before it. */
export function values(text: string): Iterable<Json> {
  return unwritten("values");
}
/** `jq -R 'fromjson? | …'`: the filter over each line that is JSON, and what it prints, a newline after each. A line that is not, and a fault in the filter, are passed over. */
export function perLine(lines: Iterable<string>, filter: (v: Json, print: (text: string) => void) => void): string {
  return unwritten("perLine");
}

/** `.key`: null when it is not there or `v` is null; a JqError when `v` is no object. */
export function get(v: Json, key: string): Json {
  return unwritten("get");
}
/** `.key?`: undefined, which is jq's `empty`, where `.key` is a fault. */
export function maybe(v: Json | undefined, key: string): Json | undefined {
  return unwritten("maybe");
}
/** `a // b`: `b` when `a` is null, false or empty. */
export function or(a: Json | undefined, b: Json): Json {
  return unwritten("or");
}
/** `if v`, `select(v)`: everything but null and false, 0 and the empty text too. */
export function truthy(v: Json | undefined): boolean {
  return unwritten("truthy");
}
/** `type` */
export function kindOf(v: Json): "null" | "boolean" | "number" | "string" | "array" | "object" {
  return unwritten("kindOf");
}
/** `.[]` of an array or an object: a JqError for anything else. */
export function items(v: Json): readonly Json[] {
  return unwritten("items");
}
/** `keys`: in order; `to_entries` keeps the object's own: `[...v]`. */
export function keys(v: Json): readonly string[] {
  return unwritten("keys");
}
/** `length`: characters of a text, items, keys; 0 for null. */
export function length(v: Json): number {
  return unwritten("length");
}
/** `a == b`: 1 and 1.0 are equal, and the order of keys does not count. */
export function equal(a: Json, b: Json): boolean {
  return unwritten("equal");
}
/** `a < b`, `sort`, `unique`, `group_by`: null, false, true, numbers, texts by code point, arrays, objects. */
export function order(a: Json, b: Json): number {
  return unwritten("order");
}
/** `join(by)`: null is an empty text; an array or an object in it is a JqError. */
export function join(list: readonly Json[], by: string): string {
  return unwritten("join");
}
/** `{"a": 1}`: an object to print. */
export function object(entries: Iterable<readonly [string, Json]>): JsonObject {
  return unwritten("object");
}

/** `tostring`, `\( )`, and what `jq -r` prints: a text as it is, anything else as `toJson`. */
export function rawText(v: Json): string {
  return unwritten("rawText");
}
/** `tojson`, `jq -c`; `indent` is jq with no `-c`, `sorted` is `-S`. No newline at the end. */
export function toJson(v: Json, options?: { readonly indent?: boolean; readonly sorted?: boolean }): string {
  return unwritten("toJson");
}
/** `@tsv` */
export function tsv(row: readonly Json[]): string {
  return unwritten("tsv");
}
