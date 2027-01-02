// What the tools on approvals say, beside what a rule says, and how every tool prints a question for the principal.
import type { Wordings } from "../wording.ts";

export type Facts = {
  // The two texts of a question stand in the answer to the letter, each by itself, for they are looked for so in what the principal is shown.
  readonly "question-to-show": {};
  readonly "question-sentence": { readonly sentence: string };
  readonly "question-reply-line": { readonly replyLine: string };
};

export const wordings: Wordings<Facts> = {
  "question-to-show": () =>
    "bionic: this is now asked, and nothing is settled by it yet. End your turn with a message that tells the principal what they need to know to answer, in plain words, and then holds the two texts below to the letter, each whole and on lines of its own, the reply line last. A reply counts only where both were shown so.",
  "question-sentence": ({ sentence }) => sentence,
  "question-reply-line": ({ replyLine }) => replyLine,
};
