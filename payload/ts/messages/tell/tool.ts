// What bionic says at a call of any tool, whichever it is, before the tool does anything.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** `takes` names each argument the tool's line declares. What came instead is not repeated. */
  readonly "tool-arguments-unread": { readonly tool: string; readonly takes: readonly string[] };
};
export const wordings: Wordings<Facts> = {
  "tool-arguments-unread": ({ tool, takes }) => `bionic: ${tool} did nothing, because its arguments are not those it takes. It takes ${takes.length === 0 ? "none" : takes.join(", ")}. Call it again so.`,
};
