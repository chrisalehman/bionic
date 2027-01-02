// What the tools on landings say, beside what a rule says.
import type { Wordings } from "../wording.ts";

/** Why git did nothing, and its own words or the settings it was kept back for. */
type OfGit = { readonly why: string; readonly said: string };
export type Facts = {
  readonly "landing-git-not-answered": OfGit;
  readonly "landing-not-recorded": { readonly what: string; readonly why: string };
  readonly "landing-checks-set": { readonly commit: string; readonly hasCheck: boolean };
  /** The tasks that wait still. */
  readonly "landing-withdrawn": { readonly task: string; readonly queue: readonly string[] };
  /** The reason the record gives for a task the principal had taken out of the queue. */
  readonly "landing-taken-back": {};
};

const ofGit = ({ why, said }: OfGit): string => {
  if (why === "refused") return `git refused: ${said}`;
  if (why === "names-a-program") return `the project's own settings of git name a program that git would run: ${said}. bionic starts no such program. Take the setting out of the project, or the principal puts it into their own settings of git`;
  if (why === "on-a-condition") return `the project's settings of git include a file on a condition that may hold in the new worktree: ${said}. What that file says cannot be known before the worktree stands`;
  return `git was not asked or did not answer: ${why}${said === "" ? "" : `, ${said}`}`;
};

export const wordings: Wordings<Facts> = {
  "landing-git-not-answered": (git) => `bionic: nothing was landed or changed, because ${ofGit(git)}.`,
  "landing-not-recorded": ({ what, why }) => `bionic: ${what} could not be written into the run's record: ${why}. Mend the cause and make this call again.`,
  "landing-checks-set": ({ commit, hasCheck }) =>
    `bionic: every landing and the release are judged from now on by the checks as the commit ${commit} holds them.${hasCheck ? "" : " The project has no release check yet, so none is read from it. Name one in the project's configuration as “release-check:”."}`,
  "landing-withdrawn": ({ task, queue }) =>
    `bionic: ${task} is out of the landing queue and does not land. Its worktree and its branch stay as they are, and it may be said ready again. ${queue.length === 0 ? "No task of this run waits to land." : `These wait to land: ${queue.join(", ")}.`}`,
  "landing-taken-back": () => "The principal had it taken out of the landing queue.",
};
