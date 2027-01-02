// What the event at a submitted prompt says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** What was typed could not be held against the questions that wait, so a reply among it was not seen. */
  readonly "prompt-not-read": { readonly fault: string };
  /** Each fault says which part was not done. */
  readonly "prompt-not-whole": { readonly faults: readonly string[] };
};
export const wordings: Wordings<Facts> = {
  "prompt-not-read": ({ fault }) =>
    `bionic: whether this prompt answers a question that waits could not be looked up: ${fault}. Nothing was recorded from it. If it is an answer, make the call of the tool that records it: it asks the principal at the approval prompt.`,
  "prompt-not-whole": ({ faults }) => `bionic: not all that is done at a prompt was done, so more may stand in the run than is said here: ${faults.join("; ")}.`,
};
