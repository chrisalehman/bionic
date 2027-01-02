// What the guardrail on an agent start says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** The agent by its name, and what kept the record from being written. */
  readonly "message-not-recorded": { readonly agent: string; readonly fault: string };
};
export const wordings: Wordings<Facts> = {
  "message-not-recorded": ({ agent, fault }) =>
    `bionic: the message goes to ${agent}, and it could not be made sure that it was recorded as an instruction: ${fault}. So a commit or a landing of ${agent} may not wait until it has read the message.`,
};
