// What every tool that has git do something says where git did not.
/** Why git did nothing, and its own words or the settings it was kept back for. */
export type FaultOfGit = { readonly why: string; readonly said: string };

/** It begins no sentence and ends none. */
export const faultInWords = ({ why, said }: FaultOfGit): string => {
  if (why === "refused") return `git refused: ${said}`;
  if (why === "names-a-program") return `the project's own settings of git name a program that git would run: ${said}. bionic starts no such program. Take the setting out of the project, or the principal puts it into their own settings of git`;
  if (why === "on-a-condition") return `the project's settings of git include a file on a condition that may hold in the new worktree: ${said}. What that file says cannot be known before the worktree stands`;
  return `git was not asked or did not answer: ${why}${said === "" ? "" : `, ${said}`}`;
};
