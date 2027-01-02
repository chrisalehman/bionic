// What the tools on landings, the scorecard and the account of time say, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** For every report of a run. `why` names the file that could not be read. */
  readonly "report-not-made": { readonly run: string; readonly why: string };
  /** The first line of a report: none of its figures is of another run or of a later moment. */
  readonly "report-is-of": { readonly run: string; readonly until: string; readonly isOver: boolean };
  /** The two moments between which what was done by hand is counted. */
  readonly "by-hand-counted-between": {
    readonly since: string; readonly from: "named" | "approval" | "beginning";
    readonly until: string; readonly to: "named" | "end" | "now";
  };
  /** Tasks landed, and none of them has minutes in a plan that can be read. */
  readonly "work-not-held-to-the-plan": { readonly run: string };
};
const FROM: { readonly [From in Facts["by-hand-counted-between"]["from"]]: string } = { named: "", approval: ", when the plan was approved,", beginning: ", when the run began," };
const TO: { readonly [To in Facts["by-hand-counted-between"]["to"]]: string } = { named: "", end: ", when the run ended", now: ", which is now" };

export const wordings: Wordings<Facts> = {
  "report-not-made": ({ run, why }) =>
    `bionic: no report of ${run} was made, because not all that was recorded of it can be read: ${why}. What could be read would give wrong figures. Restore that file or access to it, then ask for the same again.`,
  "report-is-of": ({ run, until, isOver }) => (isOver ? `This is of the run ${run}, up to its end at ${until}.` : `This is of the run ${run}, which is open, up to now, ${until}.`),
  "by-hand-counted-between": ({ since, from, until, to }) => `What was done by hand is counted from ${since}${FROM[from]} to ${until}${TO[to]}.`,
  "work-not-held-to-the-plan": ({ run }) => `No task of ${run} that landed has minutes in a plan that can be read, so the time at work is held against nothing.`,
};
