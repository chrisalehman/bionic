// One thing that is said, of whichever kind, for an answer that says several things in the order they are to be read.
import type { AddedContext, Refusal } from "../domain/declared.ts";
import type { FoundMessage } from "../domain/monitor/news-and-actions.ts";
import { type DeclaredMessage, wordingOfMessage } from "./message.ts";
import { wordingOfFound, wordingOfRule } from "./rule.ts";
import type { Wording } from "./wording.ts";

/** A message, what a rule said, or what a pass over the run found, which is marked, for it is told from a message by nothing else. */
export type Said = DeclaredMessage | Refusal | AddedContext | { readonly found: FoundMessage };

export const wordingOfSaid = (one: Said): Wording => ("found" in one ? wordingOfFound(one.found) : "rule" in one ? wordingOfRule(one) : wordingOfMessage(one));
