// What the tools on evidence say, beside what a rule says. The tools on criteria say the first too.
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "evidence-not-judged": { readonly fault: string };
};
export const wordings: Wordings<Facts> = {
  "evidence-not-judged": ({ fault }) => `bionic: nothing was done, because what this rests on could not be read: ${fault}. Mend that, then ask again.`,
};
