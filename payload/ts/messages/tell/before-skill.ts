// What is said as bionic's main skill is used, by the event before a skill and by the one at a typed page, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** For the principal: the reason a skill is refused for goes to Claude alone. */
  readonly "skill-not-loaded": { readonly page: string; readonly why: string };
  /** One sentence for each run that could not be read. */
  readonly "runs-not-read": { readonly runs: readonly string[] };
};
/** More of them would push what else is said out of sight. */
const MOST_NAMED = 8;
export const wordings: Wordings<Facts> = {
  "skill-not-loaded": ({ page, why }) => `bionic: ${page} was not loaded and bionic's rules do not hold in this session, because it could not be recorded as active: ${why}. Mend that, then use ${page} again.`,
  "runs-not-read": ({ runs }) =>
    `bionic: not every run of this project could be read, so more may be open than is said here: ${runs.slice(0, MOST_NAMED).join("; ")}${runs.length > MOST_NAMED ? `; and ${runs.length - MOST_NAMED} more` : ""}. Tell the principal before you begin a run or resume one.`,
};
