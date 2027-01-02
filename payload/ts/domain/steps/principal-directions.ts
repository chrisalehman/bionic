// What the principal types, held against the questions that wait for them: whether a question stood in front of them, and whether a prompt
// is a reply to one. A reply is the whole prompt and nothing else, so no sentence that only holds one is taken for it.
import type { AgentId, SessionId } from "../../core/ids.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import { bodyOf } from "../../formats/documents/written-document.ts";
import type { RunQuestion, WaitingReply } from "../run/types.ts";
import type { TypedReply } from "./types.ts";

// ---- whether the question stood in front of the principal

/** Every line of a text, without the spaces at its end, which no screen shows. */
const linesOf = (text: string): readonly string[] => bodyOf(text).lines.map((one) => one.text.replace(/ +$/, ""));
/** Where the part, from this line of the whole on, first stands as one run of lines: the line after it. Null where it stands nowhere. */
function pastRun(whole: readonly string[], part: readonly string[], from: number): number | null {
  const at = whole.findIndex((_, start) => start >= from && part.every((line, index) => whole[start + index] === line));
  return at < 0 ? null : at + part.length;
}

/** What a tool printed of a question, to the letter, and the last message of the turn that was to show it. */
export interface ShownText extends Pick<WaitingReply, "sentence" | "replyLine"> {
  /** Null where the end of the turn brought none. */
  readonly lastMessage: string | null;
}
/**
 * The sentence, and after it the line that says what to reply, each whole and letter for letter. A word left out, a mark before a line or
 * a line with more on it may make another question of it, so none of these counts. An empty text would be found in every message.
 */
export function wasShown({ lastMessage, sentence, replyLine }: ShownText): boolean {
  if (lastMessage === null || isBlank(sentence) || isBlank(replyLine)) return false;
  const message = linesOf(lastMessage);
  const after = pastRun(message, linesOf(sentence), 0);
  return after !== null && pastRun(message, linesOf(replyLine), after) !== null;
}

// ---- whether a prompt is a reply

/** What Claude Code's process says of how it was started, each as it was written and null where it says nothing. */
export interface StartOfProcess {
  /** The entry it was started by, such as `cli`. */
  readonly startedAs: string | null;
  readonly attended: string | null;
  /** It was started from a shell of another session, and may then have that session's answers to the other two. */
  readonly isInsideAnother: boolean;
}
/** Each entry a program starts it by begins with `sdk`. Where anything speaks against a person, or nothing for one, there is none: a question is then asked at the prompt of a call. */
export const isAttendedBy = ({ startedAs, attended, isInsideAnother }: StartOfProcess): boolean =>
  startedAs !== null && !startedAs.startsWith("sdk") && attended !== "0" && !isInsideAnother;

export interface SubmittedPrompt {
  readonly text: string;
  readonly session: SessionId;
  /** Null where no agent of the session sent it. */
  readonly agent: AgentId | null;
  /** Whether a person sits at the process it was submitted in. */
  readonly isAttended: boolean;
  /** When bionic last asked for a turn of its own in this session and the request was not yet taken away. Null where there is none. */
  readonly turnRequestedAt: Timestamp | null;
  readonly now: Timestamp;
}
/** A waiting reply, and the session in which its question was put. */
export interface PutReply extends Pick<WaitingReply, "reply" | "turn" | "replies" | "shown" | "used"> {
  readonly session: SessionId;
}
export interface PromptInRun {
  readonly prompt: SubmittedPrompt;
  /** Null where the session has no run. */
  readonly orchestrator: SessionId | null;
  /** The turn of the session that ended last. Null before the first. */
  readonly endedTurn: number | null;
  /** In the order of the run's record. */
  readonly waiting: readonly PutReply[];
  /** What each open question that waits for the principal is about, those a waiting reply answers among them. */
  readonly questions: readonly RunQuestion["about"][];
  /** What a person types to call each page that begins or resumes a run, such as `/bionic:resume`. */
  readonly pages: readonly string[];
}

/** So many seconds a request for a turn counts. An older one was lost, and would keep every reply from being read. */
const REQUEST_COUNTS = 120;
/** A prompt may be the principal's own only where a person sits at the process, no agent sent it and bionic asked for no turn that it may be. */
function mayBeThePrincipals({ agent, isAttended, turnRequestedAt, now }: SubmittedPrompt): boolean {
  const age = turnRequestedAt === null ? null : secondsOf(now) - secondsOf(turnRequestedAt);
  return agent === null && isAttended && (age === null || age < 0 || age > REQUEST_COUNTS);
}

interface Form {
  readonly long: string;
  /** What is left where only one question waits, such as `2` of `D7: 2` and `approve` of `approve release`. */
  readonly short: string;
  /** What it is about, which a later question about the same takes the place of. Null where the form names nothing. */
  readonly of: string | null;
}
function formOf(reply: string): Form {
  const long = reply.toLowerCase();
  const [, decision, answer] = /^(d[1-9][0-9]*): (.+)$/s.exec(long) ?? [];
  if (decision !== undefined && answer !== undefined) return { long, short: answer, of: decision };
  return /^approve ./s.test(long) ? { long, short: "approve", of: long } : { long, short: long, of: null };
}
/** What the principal may approve, by the name they know it by: `step2`, `plan`, `release`. */
interface Approvable {
  readonly of: string;
}
/** The reply that approves it, in its long form. It is printed, waited for and looked up by this one text. */
export const replyThatApproves = ({ of }: Approvable): string => `approve ${of}`;
/** What an open question is about, as the form of a reply to it names that. Null where no form does. */
function namedBy(about: RunQuestion["about"]): string | null {
  switch (about?.is) {
    case "decision": return about.decision.toLowerCase();
    case "approval": return replyThatApproves({ of: about.approval }).toLowerCase();
    default: return null;
  }
}
interface Waiting extends PutReply {
  readonly forms: readonly Form[];
}
const isAbout = ({ forms }: Waiting, of: string | null): boolean => of !== null && forms.some((form) => form.of === of);

/** The reply a text is, by the one question it answers. Null where it is none, or where it does not say which of several. */
function replyIn(said: string, { prompt: { session }, endedTurn, waiting, questions }: PromptInRun): { readonly to: Waiting; readonly answer: string } | null {
  const all = waiting.map((one) => ({ ...one, forms: one.replies.map(formOf) }));
  // A question that was put again is answered in its last form alone, and once that was answered the earlier one is over too.
  const open = all.filter((one, at) => one.used === null && !all.slice(at + 1).some((later) => one.forms.some(({ of }) => isAbout(later, of))));
  const typed = said.toLowerCase();
  const answer = (to: Waiting, is: (form: Form) => boolean) => {
    const at = to.forms.findIndex(is);
    const long = to.replies[at];
    return long === undefined ? [] : [{ to, answer: long }];
  };
  const [named] = open.flatMap((one) => answer(one, ({ long, of }) => of !== null && long === typed));
  if (named !== undefined) return named;
  const [only] = open;
  // A short form names nothing, so it counts only where it can be to one question alone, and that one was the last thing said.
  if (only === undefined || open.length > 1 || questions.some((about) => !isAbout(only, namedBy(about))) || only.session !== session || only.turn !== endedTurn) return null;
  return answer(only, ({ short }) => short === typed)[0] ?? null;
}

/** The one line break the prompt ends with is no part of what was typed. Nothing else is taken off. */
const LAST_LINE_BREAK = /(?:\r\n|\r|\n)$/;
const isCallOf = (said: string, page: string): boolean => said.startsWith(page) && /^(?:\s|$)/.test(said.slice(page.length));

/** What a prompt is to the questions that wait and to the pages a person may call. The case of a reply's letters does not count. */
export function readPrompt(asked: PromptInRun): TypedReply {
  const { prompt, orchestrator, pages } = asked;
  const said = prompt.text.replace(LAST_LINE_BREAK, "");
  if (!mayBeThePrincipals(prompt)) return { fits: "nothing" };
  if (pages.some((page) => isCallOf(said, page))) return { fits: "typed-command", said };
  const found = orchestrator === prompt.session ? replyIn(said, asked) : null;
  if (found === null) return { fits: "nothing" };
  const { to: { reply, shown }, answer } = found;
  return shown ? { fits: "waiting-reply", reply, said, answer } : { fits: "reply-not-shown", reply, answer };
}
