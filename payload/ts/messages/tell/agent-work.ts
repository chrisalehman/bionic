// What the tools on an agent's start and its work say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "agents-not-read": { readonly sessions: readonly string[] };
};
export const wordings: Wordings<Facts> = {
  "agents-not-read": ({ sessions }) => `bionic: the records of ${counted(sessions.length, "session")} could not be read whole (${sessions.join(", ")}), so there may be an agent of theirs that is not named here.`,
};
