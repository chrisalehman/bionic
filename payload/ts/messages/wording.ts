// A wording: the words made from a name and its facts, for a person or for Claude. Only this folder makes one, as an answer leaves
// the program, so what decides never holds words, and who sends an answer cannot send words of its own.
import type { FactsShape } from "../core/rule.ts";

declare const worded: unique symbol;
/** It is text wherever text is asked, and no other text is it. */
export type Wording = string & { readonly [worded]: true };

const saysSomething = (text: string): text is Wording => text.trim() !== "";

/** An answer with no words would leave its reader to guess, so a wording that says nothing is a fault of the program, and it throws. */
export function wording(text: string): Wording {
  if (!saysSomething(text)) throw new Error("a wording says nothing");
  return text;
}

/** A table of wordings: for each name one function of exactly that name's facts. */
export type Table<Facts> = { readonly [Name in keyof Facts]: (facts: Facts[Name]) => string };
/** One file's part of a table. Where the file has no name to word it may hold no wording, which an object type without members would let pass. */
export type Wordings<Facts extends Readonly<Record<string, FactsShape>>> = [keyof Facts] extends [never] ? { readonly [name: string]: never } : Table<Facts>;
