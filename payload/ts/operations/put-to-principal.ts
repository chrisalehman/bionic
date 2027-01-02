// A question put to the principal that they may answer with a reply they type. The run's record keeps the two texts a tool prints for it,
// for the reply counts only once both stood in front of them: so the record and the answer of the tool have them from one value here.
import { type Id, parseId, type RunName } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { type Digest, digestOf, digestOfValue } from "../core/text/digest.ts";
import type { RunQuestion } from "../domain/run/types.ts";
import { notKept } from "../formats/change.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Called, Said } from "./caller.ts";
import { addToRun } from "./runs.ts";
import { sessionOf } from "./sessions.ts";

export interface ToPut {
  /** One that is put again has the name it had, and so takes the place of the one before. */
  readonly question: RunQuestion["question"];
  /** Null where the record knows nothing more of it. */
  readonly about: RunQuestion["about"];
  /** The one line by which a list names it. */
  readonly words: string;
  /** Of every document and value the question names. */
  readonly digest: Digest;
  /** What the principal may type, each in its long form. Empty where only the prompt of a call takes their answer: no reply then waits. */
  readonly replies: readonly string[];
  /** All that is asked, each line whole. */
  readonly sentence: string;
  /** The last line, which says what to reply. */
  readonly replyLine: string;
}

/** The name of the question for an approval. A plan may give an approval a name that no id admits, and that one goes by its digest. */
export function questionOfApproval(of: string): RunQuestion["question"] {
  const own = parseId("open-question", `approval-${of}`);
  return own.ok ? own.value : named("open-question", `approval-${digestOf(of)}`);
}
/** What is bound to one commit has this digest. */
export const digestOfCommit = (commit: Id<"commit">): Digest => digestOfValue({ commit });

/** An id of a form of the program's own, which has to be one. */
export function named<const Kind extends string>(kind: Kind, text: string): Id<Kind> {
  const id = parseId(kind, text);
  if (!id.ok) throw new Error(`${text} is no name for one ${kind}`);
  return id.value;
}

/**
 * Keeps the question as open and the reply as waited for, and gives what the tool then prints: what the agent is to do with the two
 * texts, and each text by itself. Where no typed reply is taken its caller says what to do with them. Gives why where either could not be kept, and then nothing is to be shown. A call puts one question.
 */
export async function putToPrincipal({ question, about, words, digest, replies, sentence, replyLine }: ToPut, run: RunName, called: Pick<Called, "store" | "clock" | "over" | "call" | "caller">): Promise<Result<readonly Said[], string>> {
  const { call, caller: { session }, store } = called;
  const add = async (entry: RunEntry["entry"]): Promise<string | null> => notKept(await addToRun(run, session, entry, called, call));
  // Between two turns no message can have shown it, so then no short reply is taken: none counts for a turn that did not end last.
  const turn = (await sessionOf(session, store)).turn ?? 0;
  const isTyped = replies.length > 0;
  const fault = await add({ kind: "open-question-asked", question, words, about })
    ?? (isTyped ? await add({ kind: "reply-awaited", reply: named("reply", call), turn, digest, replies, sentence, replyLine }) : null);
  if (fault !== null) return failed(fault);
  return succeeded([...(isTyped ? [{ message: "question-to-show", facts: {} } as const] : []), { message: "question-sentence", facts: { sentence } }, { message: "question-reply-line", facts: { replyLine } }]);
}
