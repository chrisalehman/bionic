// What a session is told as it opens, at its first prompt and again after a clear or a compaction, beside what a rule says.
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** Told with no run too: a choice may be put to the principal in any session. */
  readonly "decisions-go-through-the-skill": {};
  /** The run the session directs, or else the one it is told of first. */
  readonly "run-was-handed-on": { readonly run: string; readonly page: string; readonly active: boolean };
  /** The page is there. What its run rests on is there too, and cannot be read. */
  readonly "handoff-not-known": { readonly run: string; readonly page: string };
  /** One sentence for each part that is missing. */
  readonly "opening-not-whole": { readonly why: readonly string[] };
};
export const wordings: Wordings<Facts> = {
  "decisions-go-through-the-skill": () => "bionic: any decision or choice between approaches you put to the user goes through the bionic:decision skill — invoke it.",
  "run-was-handed-on": ({ run, page, active }) => `bionic: the run ${run} was handed on with the page ${page}. To go on from there, ${active ? "" : "first use bionic's main skill, then "}call bionic's tool run_resume, handoff ${page}.`,
  "handoff-not-known": ({ run, page }) => `bionic: the run ${run} was handed on with the page ${page}, and whether it can be gone on with is not known, because its record or its plan cannot be read. Restore read access to both, then call bionic's tool run_resume, handoff ${page}.`,
  "opening-not-whole": ({ why }) => `bionic: not all of what a session is told as it opens could be read, so there may be more than is said here: ${why.join("; ")}. Tell the principal before you go on with a run or start an agent.`,
};
