// What git answers whoever gathers what a rule is asked about, and how long it is waited for.
import { askGit, type Commit, COMMANDS, type GitCommand } from "../system/git.ts";
import { deadlineIn } from "../system/signals.ts";

/** The longest one command of git's is waited for. */
const ANSWER_MS = 20_000;

/** For whoever does one thing where git refused and another where it could not be asked. */
export const askInTime = <Gives>(command: GitCommand<Gives>): ReturnType<typeof askGit<Gives>> => askGit(command, deadlineIn(ANSWER_MS));

/** What git answered. Null where it refused or could not be asked. */
export async function ask<Gives>(command: GitCommand<Gives>): Promise<Gives | null> {
  const answer = await askInTime(command);
  return answer.ok ? answer.value : null;
}

/** For whoever has no use for a refusal: git refused and git could not be asked both end the work here, and it throws. */
export async function toldByGit<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await askInTime(command);
  if (!answer.ok) throw new Error(`no answer of git in ${command.folder}: ${answer.error.why}`);
  return answer.value;
}

/** What git answered whoever may not go on without it. Null where it refused, which is an answer too. Where it could not be asked nothing is known, so it throws. */
export async function askOrThrow<Gives>(command: GitCommand<Gives>): Promise<Gives | null> {
  const answer = await askInTime(command);
  if (answer.ok) return answer.value;
  if (answer.error.why === "refused") return null;
  throw new Error(`no answer of git in ${command.folder}: ${answer.error.why}`);
}

/** The commit a branch of this repository is at. Null where none is named, where there is none of this name, or where git does not say. */
export const headOfBranch = async (main: string, branch: string | null): Promise<Commit | null> => (branch === null ? null : ask(COMMANDS.commitAt(main, { name: `refs/heads/${branch}` })));

interface Integration {
  readonly branch: string;
  /**
   * What counts where the project has an `origin` and its branch was never fetched. The merge of a release is done once it stands there for
   * everybody, so the local branch says nothing of it: `not-known`. A merge into the working branch is git's own whichever copy of the branch
   * it took in, so for that the local one counts: `the-local-branch`.
   */
  readonly neverFetched: "not-known" | "the-local-branch";
}
/** The commit at which the branch stands that a release goes to, as it was last fetched. A project without an `origin` has the local one alone. Null where git does not say. */
export async function tipOfIntegration(main: string, { branch, neverFetched }: Integration): Promise<Commit | null> {
  const at = (start: string): Promise<Commit | null> => ask(COMMANDS.commitAt(main, { name: `${start}/${branch}` }));
  const fetched = await at("refs/remotes/origin");
  if (neverFetched === "the-local-branch") return fetched ?? at("refs/heads");
  const remote = await askInTime(COMMANDS.remoteAddress(main, { remote: "origin" }));
  return !remote.ok ? null : remote.value === null ? at("refs/heads") : fetched;
}
