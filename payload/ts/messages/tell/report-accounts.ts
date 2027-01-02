// What the tools on landings, the scorecard and the account of time say, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** For every report of a run. `why` names the file that could not be read. */
  readonly "report-not-made": { readonly run: string; readonly why: string };
};
export const wordings: Wordings<Facts> = {
  "report-not-made": ({ run, why }) =>
    `bionic: no report of ${run} was made, because not all that was recorded of it can be read: ${why}. What could be read would give wrong figures. Restore that file or access to it, then ask for the same again.`,
};
