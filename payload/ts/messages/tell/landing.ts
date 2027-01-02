// What the tools on landings say, beside what a rule says.
import { faultInWords, type FaultOfGit } from "../fault-of-git.ts";
import type { Wordings } from "../wording.ts";

/** The kinds of entry these tools add. */
type RecordedByALanding = "landed" | "landing-returned" | "setting-chosen";
const RECORDED: { readonly [Kind in RecordedByALanding]: (task: string) => string } = {
  "landed": (task) => `that ${task} landed`,
  "landing-returned": (task) => `that ${task} left the landing queue`,
  "setting-chosen": () => "the commit the checks are read from",
};
export type Facts = {
  readonly "landing-git-not-answered": FaultOfGit;
  /** The task is empty where the entry is of none. */
  readonly "landing-not-recorded": { readonly kind: RecordedByALanding; readonly task: string; readonly why: string };
  readonly "landing-checks-set": { readonly commit: string; readonly hasCheck: boolean };
  /** The tasks that wait still. */
  readonly "landing-withdrawn": { readonly task: string; readonly queue: readonly string[] };
};

export const wordings: Wordings<Facts> = {
  "landing-git-not-answered": (git) => `bionic: nothing was landed or changed, because ${faultInWords(git)}.`,
  "landing-not-recorded": ({ kind, task, why }) => `bionic: ${RECORDED[kind](task)} could not be written into the run's record: ${why}. Mend the cause and make this call again.`,
  "landing-checks-set": ({ commit, hasCheck }) =>
    `bionic: every landing and the release are judged from now on by the checks as the commit ${commit} holds them.${hasCheck ? "" : " The project has no release check yet, so none is read from it. Name one in the project's configuration as “release-check:”."}`,
  "landing-withdrawn": ({ task, queue }) =>
    `bionic: ${task} is out of the landing queue and does not land. Its worktree and its branch stay as they are, and it may be said ready again. ${queue.length === 0 ? "No task of this run waits to land." : `These wait to land: ${queue.join(", ")}.`}`,
};
