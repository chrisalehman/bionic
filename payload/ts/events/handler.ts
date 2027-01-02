// What the handler of a listed event is given and what it may answer. An event that cannot carry a kind of answer has no place for it
// in its type, so a question or a refusal that the harness would drop fails the compiler.
import type { Call } from "../core/calls.ts";
import type { EventAnswer } from "../domain/declared.ts";
import type { FoundMessage } from "../domain/monitor/news-and-actions.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import type { Said } from "../messages/said.ts";
import type { Working } from "../operations/apply.ts";
import type { EventInput, EventName, TABLE } from "./table.ts";

/** What the rules said, and beside it what goes out as added context after the rules' own: first what was found, then the messages that are no rule's. */
export interface FullAnswer extends EventAnswer<DeclaredMessage> {
  /**
   * What an operation says that has an order of its own, of whichever kind. It goes out as added context before everything else. A refusal
   * in it says what that operation did not do, and refuses nothing of the event.
   */
  readonly says?: readonly Said[];
  /** News and actions of the run, in the order they are told. Each has the words of the rule that found it. */
  readonly found: readonly FoundMessage[];
  readonly messages: readonly DeclaredMessage[];
}
/**
 * A handler's answer that says nothing, in rules and messages, for a handler to add to. `NOTHING` of `event-result.ts` is what is made of it:
 * the joined outcome, in words, which a core also gives when no handler was asked.
 */
export const SILENT = { refusals: [], questions: [], says: [], context: [], found: [], messages: [], raisedTimeLimitMs: null, notice: null } as const satisfies FullAnswer;
interface AsksNothing {
  readonly questions: readonly never[];
  readonly raisedTimeLimitMs: null;
}
interface RefusesNothing {
  readonly refusals: readonly never[];
}
/** The one answer that may say yes, by the grant. A refusal denies the request, and with neither the question stays the principal's. */
export type RequestAnswer = "allow" | Pick<FullAnswer, "refusals">;

type AnswerOn<On> =
  On extends "shell-command" ? FullAnswer
  : On extends Call["kind"] | "tool" ? FullAnswer & { readonly raisedTimeLimitMs: null }
  : On extends "command-page" | "turn-end" | "agent-turn-end" ? FullAnswer & AsksNothing
  : On extends "permission-request" ? RequestAnswer
  : FullAnswer & AsksNothing & RefusesNothing;
type Answers = { readonly [Name in EventName]: AnswerOn<(typeof TABLE)[Name]["on"]> };
export type AnswerTo<Name extends EventName> = Answers[Name];

/**
 * What a handler is given beside its input: the clock and the project's store, and `over`, which is aborted at the deadline and when the
 * answer is no longer wanted. The handler then stops what it started and applies nothing more.
 */
export interface Course<Answer> extends Working {
  /** The moment, in the clock's `passed`, by which the answer is given without the handler. */
  readonly deadline: number;
  /** Told as soon as the rules have decided a refusal: it stands whatever becomes of the rest of the handler's work. */
  readonly refused: (answer: Answer) => void;
}

/** What a handler answers until it is written: a guardrail then refuses, and any other event says nothing. */
export type NotBuilt = "not-built";

export type Handler<Name extends EventName> = (input: EventInput<Name>, course: Course<AnswerTo<Name>>) => Promise<AnswerTo<Name> | NotBuilt>;
export type Handlers = { readonly [Name in EventName]: Handler<Name> };
