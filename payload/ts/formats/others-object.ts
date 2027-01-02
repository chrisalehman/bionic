// An object of JSON in a file that is no file of bionic's, such as Claude Code's settings: others write it and may put anything into it. So
// it has no form and no version here. What is read of it is asked member by member, and a change is made in the text itself: every other
// letter stays, for a file written anew from what was read would lose the order of names that are numbers and the end of a long number.
import { type Json, jsonFile } from "../core/text/json.ts";
import { isObject } from "./shape.ts";

export type Members = { readonly [member: string]: Json };
export const isMembers = (one: Json): one is Members => isObject(one);

/** The object a text holds. Null where it holds none. */
export function othersObject(text: string): Members | null {
  try {
    const found = JSON.parse(text) as Json;
    return isMembers(found) ? found : null;
  } catch {
    return null;
  }
}

// ---- a change of the text, which othersObject has read

/** The text with one member set, with the objects on the way where they are not there, or with the member taken out where it is null. Null where what stands on the way is no object. */
export function withMember(text: string, path: readonly string[], to: Json): string | null {
  const place = placeIn(text, path);
  if (place === null) return null;
  if (to === null) return place.value === null ? text : withoutMember(text, place.holder, place.name);
  const indent = indentAt(text, place.value?.from ?? place.holder);
  if (place.value !== null) return spliced(text, place.value, valueText(to, indent));
  return withPart(text, place.holder, (within) => `${valueText(place.name, within)}: ${valueText(place.below.reduceRight<Json>((held, name) => ({ [name]: held }), to), within)}`);
}
/** The text with one more at the end of a list, which is made where none is there. One that stands there by itself becomes the first. */
export function withOneMore(text: string, path: readonly string[], one: Json): string | null {
  const value = placeIn(text, path)?.value ?? null;
  if (value === null) return withMember(text, path, [one]);
  const held = text.slice(value.from, value.end);
  return held.startsWith("[") ? withPart(text, value.from, (indent) => valueText(one, indent)) : spliced(text, value, `[${held}, ${valueText(one, indentAt(text, value.from))}]`);
}

interface Span {
  readonly from: number;
  readonly end: number;
}
const spliced = (text: string, { from, end }: Span, by: string): string => text.slice(0, from) + by + text.slice(end);
/** A value over as many lines as it needs, the later ones as far in as the line it stands on. */
const valueText = (value: Json, indent: string): string => jsonFile(value).trimEnd().replaceAll("\n", `\n${indent}`);
/** How far in the line of a place begins. */
const indentAt = (text: string, at: number): string => /^[ \t]*/.exec(text.slice(text.lastIndexOf("\n", at) + 1))?.[0] ?? "";

interface Place {
  /** Where the object begins that holds the member, or that would hold the first of the names that are not there. */
  readonly holder: number;
  readonly name: string;
  readonly value: Span | null;
  /** The names below one that is not there. */
  readonly below: readonly string[];
}
function placeIn(text: string, [name = "", ...below]: readonly string[], holder = pastSpace(text, 0)): Place | null {
  if (text[holder] !== "{") return null;
  // Of two members of one name the later counts for whoever reads the file.
  const value = partsIn(text, holder).findLast((one) => one.name === name)?.value ?? null;
  return value === null || below.length === 0 ? { holder, name, value, below } : placeIn(text, below, value.from);
}

/** With one more member or item at the end of what begins at a place, laid out as the first one there is. */
function withPart(text: string, holder: number, part: (indent: string) => string): string {
  const [first, last] = [partsIn(text, holder).at(0), partsIn(text, holder).at(-1)];
  if (first === undefined || last === undefined) {
    const [outer, end] = [indentAt(text, holder), endOfValue(text, holder)];
    return spliced(text, { from: holder + 1, end: end - 1 }, `\n${outer}  ${part(`${outer}  `)}\n${outer}`);
  }
  const gap = text.slice(holder + 1, first.from);
  return spliced(text, { from: last.value.end, end: last.value.end }, `,${gap === "" ? " " : gap}${part(indentAt(text, first.from))}`);
}
function withoutMember(text: string, holder: number, name: string): string {
  const parts = partsIn(text, holder);
  const at = parts.findIndex((one) => one.name === name);
  const [before, one, after] = [parts[at - 1], parts[at], parts[at + 1]];
  if (one === undefined) return text;
  const gone = before !== undefined ? { from: before.value.end, end: one.value.end } : after !== undefined ? { from: one.from, end: after.from } : { from: holder + 1, end: endOfValue(text, holder) - 1 };
  return withoutMember(spliced(text, gone, ""), holder, name);
}

// ---- where the parts of a text stand, which is known to be whole JSON

const TOKEN = /"[^"\\]*(?:\\.[^"\\]*)*"|[{}[\],:]|[^"{}[\],:\s]+|\s+/y;
function tokenAt(text: string, at: number): string {
  TOKEN.lastIndex = at;
  const [token] = TOKEN.exec(text) ?? [];
  if (token === undefined) throw new Error("the text is no whole JSON");
  return token;
}
const pastSpace = (text: string, at: number): number => text.length - text.slice(at).trimStart().length;
function endOfValue(text: string, from: number): number {
  let [at, depth] = [from, 0];
  do {
    const token = tokenAt(text, at);
    at += token.length;
    depth += token === "{" || token === "[" ? 1 : token === "}" || token === "]" ? -1 : 0;
  } while (depth > 0);
  return at;
}

interface Part {
  /** Null for an item of a list. */
  readonly name: string | null;
  readonly from: number;
  readonly value: Span;
}
/** The members of the object, or the items of the list, that begins at a place. */
function partsIn(text: string, holder: number): readonly Part[] {
  const parts: Part[] = [];
  const isNamed = text[holder] === "{";
  for (let at = pastSpace(text, holder + 1); text[at] !== "}" && text[at] !== "]";) {
    const name = isNamed ? tokenAt(text, at) : null;
    const from = name === null ? at : pastSpace(text, pastSpace(text, at + name.length) + 1);
    const end = endOfValue(text, from);
    parts.push({ name: name === null ? null : JSON.parse(name) as string, from: at, value: { from, end } });
    const next = pastSpace(text, end);
    at = text[next] === "," ? pastSpace(text, next + 1) : next;
  }
  return parts;
}
