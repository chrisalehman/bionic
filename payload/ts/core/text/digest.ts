import { createHash } from "node:crypto";
import { type Id, parseId } from "../ids.ts";
import { type Json, jsonLine } from "./json.ts";
import { byBytes } from "./order.ts";

/** A SHA-256 in hexadecimal. It is an id, since a copy of a document is named by it. */
export type Digest = Id<"digest">;

/**
 * The digest of a document: of its bytes, or of its text, which gives the same. Half of a character is no UTF-8 and would be
 * taken for the sign of a lost character; it is given three bytes no sound text has, so that two texts never share a digest.
 */
export function digestOf(content: string | Uint8Array): Digest {
  const hash = createHash("sha256");
  if (typeof content !== "string") hash.update(content);
  else {
    for (const part of content.split(/(\p{Surrogate})/u)) {
      if (part.isWellFormed()) hash.update(part, "utf8");
      else hash.update(String.fromCharCode(0xed, 0x80 | ((part.charCodeAt(0) >> 6) & 0x3f), 0x80 | (part.charCodeAt(0) & 0x3f)), "latin1");
    }
  }
  const named = parseId("digest", hash.digest("hex"));
  if (!named.ok) throw new Error("a digest is no id");
  return named.value;
}

/** The digest of a value that is no document, such as a refusal's facts. The order its members were written in does not count. */
export const digestOfValue = (value: Json): Digest => digestOf(jsonLine(inOrder(value)));

const isList = (value: Json): value is readonly Json[] => Array.isArray(value);
function inOrder(value: Json): Json {
  if (value === null || typeof value !== "object") return value;
  if (isList(value)) return value.map(inOrder);
  return Object.fromEntries(Object.entries(value).sort(([a], [b]) => byBytes(a, b)).map(([name, one]) => [name, inOrder(one)]));
}
