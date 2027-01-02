// What the tools on worktrees say, beside what a rule says.
import { shellWord } from "../../core/text/shell-word.ts";
import type { Wordings } from "../wording.ts";

/** Why git did nothing, and its own words or the settings it was kept back for. */
type OfGit = { readonly why: string; readonly said: string };
export type Facts = {
  /** The agent and the task are empty where it is for none. */
  readonly "worktree-created": { readonly path: string; readonly branch: string; readonly base: string; readonly agent: string; readonly task: string };
  readonly "worktrees-not-passed-over": { readonly folder: string; readonly list: string; readonly why: string };
  readonly "worktree-has-no-place": { readonly parent: string; readonly path: string; readonly why: string };
  /** The path is empty where git gave no answer before a place was sought. */
  readonly "worktree-not-created": OfGit & { readonly path: string; readonly branch: string };
  readonly "worktree-not-recorded": { readonly path: string; readonly branch: string; readonly why: string };
  /** The agent it was given to before is empty where there was none. */
  readonly "worktree-assigned": { readonly path: string; readonly agent: string; readonly before: string };
  readonly "worktree-not-assigned": { readonly path: string; readonly agent: string; readonly why: string };
  /** The branch is empty where a commit was checked out and none of its branches. */
  readonly "worktree-removed": { readonly path: string; readonly branch: string };
  readonly "worktree-not-removed": OfGit & { readonly path: string };
};

const ofGit = ({ why, said }: OfGit): string => {
  if (why === "refused") return `git refused: ${said}`;
  if (why === "names-a-program") return `the project's own settings of git name a program that git would run: ${said}. bionic starts no such program. Take the setting out of the project, or the principal puts it into their own settings of git`;
  if (why === "on-a-condition") return `the project's settings of git include a file on a condition that may hold in the new worktree: ${said}. What that file says cannot be known before the worktree stands`;
  return `git was not asked or did not answer: ${why}${said === "" ? "" : `, ${said}`}`;
};

export const wordings: Wordings<Facts> = {
  "worktree-created": ({ path, branch, base, agent, task }) => `bionic: the worktree ${path} stands, on the new branch ${branch} from ${base}. ${agent === ""
    ? "It is given to no agent yet, so no agent may write in it. `worktree assign` gives it to one."
    : `It is ${agent}'s${task === "" ? "" : `, for the task ${task}`}: of the agents only that one writes in it.`}`,
  "worktrees-not-passed-over": ({ folder, list, why }) =>
    `bionic: git now shows ${folder} as a change of the main checkout, because the line that tells it to pass over that folder could not be added to ${list}: ${why}. Add the line /${folder}/ there.`,
  "worktree-has-no-place": ({ parent, path, why }) => `bionic: no worktree was made, because none can be put in ${parent}: ${why}, at ${path}. Name a folder that is there and is no link, or none, and it goes where the worktrees of the project are kept.`,
  "worktree-not-created": ({ path, branch, ...git }) => `bionic: no worktree was made${path === "" ? "" : ` at ${path}`} on the branch ${branch}. ${upper(ofGit(git))}.`,
  "worktree-not-recorded": ({ path, branch, why }) =>
    `bionic: git made the worktree ${path} on the branch ${branch}, and whose it is could not be recorded: ${why}. So no agent may work in it. Mend the cause, take both away again with \`git worktree remove ${shellWord(path)}\` and \`git branch -d ${shellWord(branch)}\`, and make the worktree again.`,
  "worktree-assigned": ({ path, agent, before }) =>
    `bionic: the worktree ${path} is ${agent}'s now${before === "" || before === agent ? "" : `, and ${before} may no longer write in it`}. An agent works in the worktree it was started for: one that is at work already gets no other by this.`,
  "worktree-not-assigned": ({ path, agent, why }) => `bionic: the worktree ${path} was not given to ${agent}, because that could not be recorded: ${why}. Mend the cause and make this call again.`,
  "worktree-removed": ({ path, branch }) => `bionic: the worktree ${path} is removed. ${branch === "" ? "It had a commit checked out and no branch." : `Its branch ${branch} is kept, with every commit on it.`}`,
  "worktree-not-removed": ({ path, ...git }) => `bionic: the worktree ${path} was not removed. ${upper(ofGit(git))}.`,
};
const upper = (text: string): string => text.charAt(0).toUpperCase() + text.slice(1);
