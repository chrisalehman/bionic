// What git answers whoever gathers what a rule is asked about, and how long it is waited for.
import { maskCommand } from "../core/mask.ts";
import { faultInWords, type FaultOfGit } from "../messages/fault-of-git.ts";
import { askGit, type GitCommand, type NotAnswered } from "../system/git.ts";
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

/** What it answers, for whoever can do nothing without it: where it did not, this throws with why, as a message says it. */
export async function toldByGit<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await askInTime(command);
  if (!answer.ok) throw new Error(faultInWords(faultOfGit(answer.error)));
  return answer.value;
}
