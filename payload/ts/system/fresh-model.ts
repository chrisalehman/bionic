// The program that asks a fresh model one question, as the adapter says how it is started and read. What is asked goes in on its standard
// input, since a large change is longer than a command line may be.
import type { RawText } from "../core/calls.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { type Deadline, type NoAnswer, type NotRun, start } from "./start.ts";

export interface FreshModel {
  /** Its name, by which it is found on the path. */
  readonly program: string;
  /** What it is started with: to read the code in its folder, or to look at nothing. */
  readonly words: (looksAt: LooksAt) => readonly string[];
  /** A shell's command in the form in which the model knows one before it runs. */
  readonly asReported: (command: string) => string;
  /** What the model said, in what the program printed. Null where that is not what it prints. */
  readonly answerIn: (out: RawText) => RawText | null;
}
export type LooksAt = "code" | "nothing";

export async function askModel(model: FreshModel, question: RawText, { looksAt, folder, deadline }: { readonly looksAt: LooksAt; readonly folder: string; readonly deadline: Deadline }): Promise<Result<RawText, NotRun | NoAnswer>> {
  const ran = await start({ model: model.program }, model.words(looksAt), { folder, deadline, input: question });
  if (!ran.ok) return ran;
  const { code, out, err } = ran.value;
  if (code !== 0) return failed({ why: "refused", code, said: err });
  const answer = model.answerIn(out);
  return answer === null ? failed({ why: "not-understood", said: out }) : succeeded(answer);
}
