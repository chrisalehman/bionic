// What the event before a skill starts says, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** For the principal: the reason a skill is refused for goes to Claude alone. */
  readonly "skill-not-loaded": { readonly page: string; readonly why: string };
};
export const wordings: Wordings<Facts> = {
  "skill-not-loaded": ({ page, why }) => `bionic: ${page} was not loaded and bionic's rules do not hold in this session, because it could not be recorded as active: ${why}. Mend that, then use ${page} again.`,
};
