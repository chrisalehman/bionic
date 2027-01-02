// What git answers whoever gathers what a rule is asked about, and how long it is waited for.
import { askGit, type GitCommand } from "../system/git.ts";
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
