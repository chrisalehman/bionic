// How long an answer comes to, for whoever has to keep it under a limit. Only this folder may look at a wording, so it gives the number.
import { paragraphs } from "../core/text/paragraphs.ts";
import { type Said, wordingOfSaid } from "./said.ts";

/**
 * The longest text an event gives out, in UTF-16 units, as Claude Code counts. It hands on a text of up to 10,000, and of a longer one a
 * part, which would read as if it were the whole.
 */
export const LONGEST_TEXT = 9500;
/** The length of the one text these go out in. */
export const lengthOfMessages = (says: readonly Said[]): number => paragraphs(says.map((one) => wordingOfSaid(one))).length;
