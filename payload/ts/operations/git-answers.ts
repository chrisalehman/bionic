// What git answers whoever gathers what a rule is asked about, and how long it is waited for.
import { maskCommand } from "../core/mask.ts";
import { type Result, succeeded } from "../core/result.ts";
import { faultInWords, type FaultOfGit } from "../messages/fault-of-git.ts";
import { askGit, type Commit, COMMANDS, type GitCommand, type NotAnswered, REMOTE } from "../system/git.ts";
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

/** Why it did not, as a message says it. What git prints may hold a secret, such as the password in an address. */
export function faultOfGit(error: NotAnswered): FaultOfGit {
  const { why } = error;
  if ("settings" in error) return { why, said: error.settings.map(({ name, file }) => `${name} in ${file}`).join(", ") };
  return { why, said: "said" in error ? maskCommand(error.said) : "path" in error ? error.path : "" };
}

/** For whoever has no use for a refusal: git refused and git could not be asked both end the work here, and it throws with which it was, as a message says it. */
export async function toldByGit<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await askInTime(command);
  if (!answer.ok) throw new Error(faultInWords(faultOfGit(answer.error)));
  return answer.value;
}

/** What it answers, where a refusal is an answer too, and is null: what is asked about may be gone. That it could not be asked is given back, for a tool to put into words. */
export async function askOrFault<Gives>(command: GitCommand<Gives>): Promise<Result<Gives | null, NotAnswered>> {
  const answer = await askInTime(command);
  return !answer.ok && answer.error.why === "refused" ? succeeded(null) : answer;
}
/** For whoever asks whether a thing is there: null is git's refusal, which is its answer that it is not. Where git could not be asked nothing is known, so it throws. */
export async function askOrThrow<Gives>(command: GitCommand<Gives>): Promise<Gives | null> {
  const answer = await askOrFault(command);
  if (answer.ok) return answer.value;
  throw new Error(`no answer of git in ${command.folder}: ${answer.error.why}`);
}

/** Where a branch of this repository stands. Null where none is named, and where it has no commit. It fails where git does not say. */
export const headOfBranch = async (main: string, branch: string | null): Promise<Result<Commit | null, NotAnswered>> =>
  (branch === null ? succeeded(null) : askInTime(COMMANDS.commitAt(main, { name: `refs/heads/${branch}` })));
/** The same for whoever goes on alike where git does not say: that is null too. */
export async function headWhereKnown(main: string, branch: string | null): Promise<Commit | null> {
  const head = await headOfBranch(main, branch);
  return head.ok ? head.value : null;
}

interface Integration {
  readonly branch: string;
  /**
   * What counts where the project has an `origin` and its branch was never fetched. The merge of a release is done once it stands there for
   * everybody, so the local branch says nothing of it: `not-known`. A merge into the working branch is git's own whichever copy of the branch
   * it took in, so for that the local one counts: `the-local-branch`.
   */
  readonly neverFetched: "not-known" | "the-local-branch";
}
/** The commit at which the branch stands that a release goes to, as it was last fetched. A project without an `origin` has the local one alone. Null where the one that counts is not there. It throws where git does not say. */
export async function tipOfIntegration(main: string, { branch, neverFetched }: Integration): Promise<Commit | null> {
  const at = (start: string): Promise<Commit | null> => toldByGit(COMMANDS.commitAt(main, { name: `${start}/${branch}` }));
  const fetched = await at(`refs/remotes/${REMOTE}`);
  if (neverFetched === "the-local-branch") return fetched ?? at("refs/heads");
  return (await toldByGit(COMMANDS.remoteAddress(main, { remote: REMOTE }))) === null ? at("refs/heads") : fetched;
}
