// What a fresh model answered, as the question asks for it: one object of JSON. They are a model's own words, so prose, a fence or a second
// object may stand around it. It is read and never written.
import { type Json, jsonLine } from "../../core/text/json.ts";
import { isObject } from "../shape.ts";

export interface ModelAnswer {
  readonly ok: boolean;
  /** Empty where it gives none. A list of reasons is one text. */
  readonly reason: string;
  /** The places in the code that it looked at, each as it writes it, and whether what was proposed builds the same again. */
  readonly searched: readonly { readonly nearest: string; readonly same: boolean }[];
}

type Members = { readonly [member: string]: Json };
const isMembers = (one: Json): one is Members => isObject(one);
function valueOf(text: string): Json {
  try {
    return JSON.parse(text) as Json;
  } catch {
    return null;
  }
}
const inWords = (reason: Json): string => (typeof reason === "string" ? reason : reason === null ? "" : jsonLine(reason));

/** The last object whose `ok` is yes or no, and the whole of it: one that stands inside another is not it. Null where there is none. */
export function modelAnswerIn(words: string): ModelAnswer | null {
  const [begins = [], ends = []] = [/\{/g, /\}/g].map((sign) => Array.from(words.matchAll(sign), ({ index }) => index));
  for (const end of ends.toReversed()) {
    for (const begin of begins.filter((one) => one < end)) {
      const found = valueOf(words.slice(begin, end + 1));
      if (!isMembers(found) || typeof found["ok"] !== "boolean") continue;
      const searched: Json = found["searched"] ?? null;
      return {
        ok: found["ok"], reason: inWords(found["reason"] ?? null),
        searched: Array.isArray(searched) ? searched.flatMap((one: Json) => (isMembers(one) && typeof one["nearest"] === "string" ? [{ nearest: one["nearest"], same: one["same"] === true }] : [])) : [],
      };
    }
  }
  return null;
}
