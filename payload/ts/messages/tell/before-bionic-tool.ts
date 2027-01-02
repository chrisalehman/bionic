// What the event before one of bionic's own tools says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "caller-not-told": { readonly tool: string; readonly why: string };
};
export const wordings: Wordings<Facts> = {
  "caller-not-told": ({ tool, why }) =>
    `bionic: who calls ${tool} cannot be told, because what is kept of this session cannot be read whole: ${why}. Until that is mended only the tools that anyone may call are carried out here. Tell the user.`,
};
