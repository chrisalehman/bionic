// What the handler of a listed event is given and what it may answer. An event that cannot carry a kind of answer has no place for it
// in its type, so a question or a refusal that the harness would drop fails the compiler.
import type { Call } from "../core/calls.ts";
import type { EventAnswer } from "../domain/declared.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import type { Clock } from "../system/clock.ts";
import type { EventInput, EventName, TABLE } from "./table.ts";

/** What the rules said, and beside it the messages that are no rule's, which go out as added context after the rules' own. */
export interface FullAnswer extends EventAnswer<DeclaredMessage> {
  readonly messages: readonly DeclaredMessage[];
}
interface AsksNothing {
  readonly questions: readonly never[];
  readonly raisedTimeLimitMs: null;
}
interface RefusesNothing {
  readonly refusals: readonly never[];
}
/** The one answer that may say yes, by the grant. A refusal denies the request, and with neither the question stays the principal's. */
export type PermissionAnswer = "allowed" | Pick<FullAnswer, "refusals">;

type AnswerOn<On> =
  On extends "shell-command" ? FullAnswer
  : On extends Call["kind"] | "tool" ? FullAnswer & { readonly raisedTimeLimitMs: null }
  : On extends "command-page" | "turn-end" | "agent-turn-end" ? FullAnswer & AsksNothing
  : On extends "permission-request" ? PermissionAnswer
  : FullAnswer & AsksNothing & RefusesNothing;
type Answers = { readonly [Name in EventName]: AnswerOn<(typeof TABLE)[Name]["on"]> };
export type AnswerTo<Name extends EventName> = Answers[Name];

/** What a handler is given beside its input. */
export interface Course<Answer> {
  readonly clock: Clock;
  /** The moment, in the clock's `passed`, by which the answer is given without the handler. */
  readonly deadline: number;
  /** Aborted at the deadline, and when the answer is no longer wanted. The handler then stops what it started and applies nothing more. */
  readonly over: AbortSignal;
  /** Told as soon as the rules have decided a refusal: it stands whatever becomes of the rest of the handler's work. */
  readonly refused: (answer: Answer) => void;
}

/** What a handler answers until it is written: a guardrail then refuses, and any other event says nothing. */
export type NotBuilt = "not-built";

export type Handler<Name extends EventName> = (input: EventInput<Name>, course: Course<AnswerTo<Name>>) => Promise<AnswerTo<Name> | NotBuilt>;
export type Handlers = { readonly [Name in EventName]: Handler<Name> };
