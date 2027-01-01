// How long an answer comes to, for whoever has to keep it under a limit. Only this folder may look at a wording, so it gives the number.
import { paragraphs } from "../core/text/paragraphs.ts";
import { type DeclaredMessage, wordingOfMessage } from "./message.ts";

/** In UTF-16 units, as Claude Code counts: the length of the one text these messages go out in. */
export const lengthOfMessages = (messages: readonly DeclaredMessage[]): number => paragraphs(messages.map((one) => wordingOfMessage(one))).length;
