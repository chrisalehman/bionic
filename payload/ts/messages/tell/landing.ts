// What the tools on landings say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import { faultInWords, type FaultOfGit } from "../fault-of-git.ts";
import type { Wordings } from "../wording.ts";

/** The kinds of entry these tools add. */
type RecordedByALanding = "task-started" | "task-ready" | "landing-prepared" | "landed" | "landing-returned" | "manual-action" | "setting-chosen" | "opinion-given" | "landing-objected-to";
const RECORDED: { readonly [Kind in RecordedByALanding]: (task: string) => string } = {
  "task-started": (task) => `that the work on ${task} was begun`,
  "task-ready": (task) => `that ${task} is ready to land`,
  "landing-prepared": (task) => `which commit ${task} is to land with`,
  "landed": (task) => `that ${task} landed`,
  "landing-returned": (task) => `that ${task} left the landing queue`,
  "manual-action": () => "why the task was landed by hand",
  "setting-chosen": () => "the commit the checks are read from",
  "opinion-given": (task) => `the second opinion on the change of ${task}`,
  "landing-objected-to": (task) => `that ${task} landed over the objection to it`,
};
export type Facts = {
  readonly "landing-git-not-answered": FaultOfGit;
  readonly "landing-configuration-not-read": { readonly file: string };
  /** The task is empty where the entry is of none. */
  readonly "landing-not-recorded": { readonly kind: RecordedByALanding; readonly task: string; readonly why: string };
  /** The tasks that wait still, and the folders it was made in that could not be removed, where it is known which there are. */
  readonly "landing-landed": { readonly task: string; readonly branch: string; readonly commit: string; readonly how: "queue" | "by-hand"; readonly queue: readonly string[]; readonly left: readonly string[]; readonly isLeftKnown: boolean };
  readonly "landing-recorded": { readonly task: string; readonly record: string; readonly branch: string; readonly commit: string };
  readonly "landing-checks-set": { readonly commit: string; readonly hasCheck: boolean };
  /** As of one that landed. */
  readonly "landing-withdrawn": { readonly task: string; readonly queue: readonly string[]; readonly left: readonly string[]; readonly isLeftKnown: boolean };
};

const waiting = (queue: readonly string[]): string => (queue.length === 0 ? "No task of this run waits to land." : `These wait to land: ${queue.join(", ")}.`);

const staying = (left: readonly string[], isLeftKnown: boolean): string =>
  !isLeftKnown ? " Whether a folder it was merged in still stands could not be read." : left.length === 0 ? "" : ` What it was merged in was changed since and stays too, for somebody to look at: ${left.join(", ")}.`;

export const wordings: Wordings<Facts> = {
  "landing-git-not-answered": (git) => `bionic: nothing was landed or changed, because ${faultInWords(git)}.`,
  "landing-configuration-not-read": ({ file }) => `bionic: nothing was landed or changed, because the project's configuration, ${file}, cannot be read, so whether a landing needs a check is not known. Make this call again once it can be read.`,
  "landing-not-recorded": ({ kind, task, why }) => `bionic: ${RECORDED[kind](task)} could not be written into the run's record: ${why}. Mend the cause and make this call again.`,
  "landing-landed": ({ task, branch, commit, how, queue, left, isLeftKnown }) =>
    `bionic: ${task} landed${how === "by-hand" ? " by hand" : ""}: ${branch} holds it with the commit ${short(commit)}. Its own worktree stays until it is removed. ${waiting(queue)}${staying(left, isLeftKnown)}`,
  "landing-recorded": ({ task, record, branch, commit }) => `bionic: ${task} landed by its record ${record}, at the head of ${branch}, ${short(commit)}.`,
  "landing-checks-set": ({ commit, hasCheck }) =>
    `bionic: every landing and the release are judged from now on by the checks as the commit ${commit} holds them.${hasCheck ? "" : " The project has no release check yet, so none is read from it. Name one in the project's configuration as “release-check:”."}`,
  "landing-withdrawn": ({ task, queue, left, isLeftKnown }) =>
    `bionic: ${task} is out of the landing queue and does not land. Its worktree and its branch stay as they are, and it may be said ready again. ${waiting(queue)}${staying(left, isLeftKnown)}`,
};
