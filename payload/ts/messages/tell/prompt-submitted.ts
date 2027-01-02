// What the event at a submitted prompt says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** What was typed was recorded as the principal's own answer. `answer` is the whole reply, also where its short form was typed. */
  readonly "reply-recorded": { readonly answer: string };
  /** The same, for the principal. */
  readonly "reply-recorded-notice": { readonly answer: string };
  /** The same reply had been used up before. */
  readonly "reply-used-already": { readonly answer: string };
  /** What stands against it follows, each in its own words. */
  readonly "reply-refused": { readonly answer: string };
  readonly "reply-not-recorded": { readonly answer: string; readonly fault: string };
  /** For the principal, whether it was refused or could not be kept. */
  readonly "reply-not-recorded-notice": { readonly answer: string };
  /** What was typed could not be held against the questions that wait, so a reply among it was not seen. */
  readonly "prompt-not-read": { readonly fault: string };
  /** One part was not done: telling what stands in the run, taking the turn request away, noting this turn, or finding out whether it is the first. */
  readonly "prompt-not-whole": { readonly part: "stands" | "request" | "turn" | "first"; readonly fault: string };
};
const NOT_DONE: Readonly<Record<Facts["prompt-not-whole"]["part"], string>> = {
  stands: "what stands in the run could not be read at this prompt, so more may be due than is said here",
  request: "the request for a turn was not taken away, and while it stands no reply of the principal's is read",
  turn: "the start of this turn was not recorded, so a short reply of the principal's may not be read after it",
  first: "whether this session was told before what it hears as it opens is not known, so it is told that here",
};
export const wordings: Wordings<Facts> = {
  "reply-recorded": ({ answer }) => `bionic: this prompt is the principal's answer “${answer}”, and it is recorded under their name. Do not record it again. Go on by it.`,
  "reply-recorded-notice": ({ answer }) => `bionic recorded your answer: ${answer}`,
  "reply-used-already": ({ answer }) => `bionic: the answer “${answer}” was recorded before this prompt, so nothing more was recorded.`,
  "reply-refused": ({ answer }) => `bionic: this prompt is the principal's answer “${answer}”, and nothing was recorded from it. This is why:`,
  "reply-not-recorded": ({ answer, fault }) =>
    `bionic: this prompt is the principal's answer “${answer}”, and it could not be recorded: ${fault}. Nothing counts as answered. Make the call of the tool that records the answer: it asks the principal at the approval prompt.`,
  "reply-not-recorded-notice": ({ answer }) => `bionic did not record your answer “${answer}”. Claude is told why.`,
  "prompt-not-read": ({ fault }) =>
    `bionic: whether this prompt answers a question that waits could not be looked up: ${fault}. Nothing was recorded from it. If it is an answer, make the call of the tool that records it: it asks the principal at the approval prompt.`,
  "prompt-not-whole": ({ part, fault }) => `bionic: ${NOT_DONE[part]}: ${fault}.`,
};
