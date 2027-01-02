// What the event at a submitted prompt says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** What was typed was recorded as the principal's own answer. `answer` is the whole reply, also where its short form was typed. */
  readonly "reply-recorded": { readonly answer: string };
  /** The same, for the principal. */
  readonly "reply-recorded-notice": { readonly answer: string };
  /** The same reply had been used up before. */
  readonly "reply-used-already": { readonly answer: string };
  readonly "reply-not-recorded": { readonly answer: string; readonly fault: string };
  /** For the principal, whether it was refused or could not be kept. */
  readonly "reply-not-recorded-notice": { readonly answer: string };
  /** What was typed could not be held against the questions that wait, so a reply among it was not seen. */
  readonly "prompt-not-read": { readonly fault: string };
  /** Why each part was not done, and empty where it was: the turn request, the note of this turn, and what stands in the run. */
  readonly "prompt-not-whole": { readonly request: string; readonly turn: string; readonly stands: string };
};
export const wordings: Wordings<Facts> = {
  "reply-recorded": ({ answer }) => `bionic: this prompt is the principal's answer “${answer}”, and it is recorded under their name. Do not record it again. Go on by it.`,
  "reply-recorded-notice": ({ answer }) => `bionic recorded your answer: ${answer}`,
  "reply-used-already": ({ answer }) => `bionic: the answer “${answer}” was recorded before this prompt, so nothing more was recorded.`,
  "reply-not-recorded": ({ answer, fault }) =>
    `bionic: this prompt is the principal's answer “${answer}”, and it could not be recorded: ${fault}. Nothing counts as answered. Make the call of the tool that records the answer: it asks the principal at the approval prompt.`,
  "reply-not-recorded-notice": ({ answer }) => `bionic did not record your answer “${answer}”. Claude is told why.`,
  "prompt-not-read": ({ fault }) =>
    `bionic: whether this prompt answers a question that waits could not be looked up: ${fault}. Nothing was recorded from it. If it is an answer, make the call of the tool that records it: it asks the principal at the approval prompt.`,
  "prompt-not-whole": ({ request, turn, stands }) => {
    const parts = [
      ...(stands === "" ? [] : [`What stands in the run could not be read, so more may be due than is said here: ${stands}.`]), ...(request === "" ? [] : [`The request for this turn was not taken away: ${request}.`]),
      ...(turn === "" ? [] : [`The start of this turn was not recorded: ${turn}.`]),
    ];
    return `bionic: not all that is done at a prompt was done. ${parts.join(" ")}`;
  },
};
