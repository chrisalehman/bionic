// What the tool that asks for an override says, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "override-was-given": { readonly commit: string };
  readonly "override-not-recorded": { readonly fault: string };
};
export const wordings: Wordings<Facts> = {
  "override-was-given": ({ commit }) =>
    `bionic: the user lets it through once. Do the very same again, in this session and while the working branch stands at ${short(commit)}: one that differs in a word, or comes later than that, is refused as before.`,
  "override-not-recorded": ({ fault }) => `bionic: it could not be made sure that the user's yes was recorded: ${fault}. Try the action again: where it is still refused, ask anew.`,
};
