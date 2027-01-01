// What bionic says at a call of any tool, whichever it is, before the tool does anything.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /**
   * `takes` is each way to call the tool, with an argument that may be left out in brackets. `unread` names those of its arguments that
   * came with a value they cannot have. What came is not repeated, and neither is a name the tool does not have.
   */
  readonly "tool-arguments-unread": { readonly tool: string; readonly takes: readonly string[]; readonly unread: readonly string[] };
  readonly "tool-not-built": { readonly tool: string };
};
export const wordings: Wordings<Facts> = {
  "tool-arguments-unread": ({ tool, takes, unread }) => [
    `bionic: ${tool} did nothing, because its arguments are not those it takes.`,
    ...(unread.length > 0 ? [`It cannot take what came as ${unread.join(", ")}.`] : []),
    `It takes ${takes.map((one) => (one === "" ? "none" : one)).join("; or ")}.`,
    ...(takes.some((one) => one.includes("[")) ? ["What stands in brackets may be left out."] : []),
    "Call it again so.",
  ].join(" "),
  "tool-not-built": ({ tool }) => `bionic: ${tool} did nothing, because it is not built yet.`,
};
