// The rule of joining: what the rules of one event said becomes one outcome, in words. The harness runs one entry for an event, so it
// never joins answers of bionic's by a rule of its own.
import { type Wording } from "../messages/wording.ts";
import { wordingOfMessage } from "../messages/message.ts";
import { wordingOfRule } from "../messages/rule.ts";
import type { FullAnswer, PermissionAnswer } from "./handler.ts";

/** What goes back to the harness. The adapter writes it in the harness's fields. */
export interface Outcome {
  /** "none" says neither yes nor no: the harness goes on as it would without bionic. */
  readonly decision: "refused" | "asked" | "allowed" | "none";
  /** One for each refusal, or for each question, in the order of the rules. */
  readonly reasons: readonly Wording[];
  readonly context: readonly Wording[];
  readonly raisedTimeLimitMs: number | null;
  readonly notice: Wording | null;
}

export const NOTHING: Outcome = { decision: "none", reasons: [], context: [], raisedTimeLimitMs: null, notice: null };

const SILENT: FullAnswer = { refusals: [], questions: [], context: [], messages: [], raisedTimeLimitMs: null, notice: null };

/**
 * Any refusal refuses, and every refusal is told. It takes the questions and the change with it, for there is nothing left to permit
 * or to change. Where nothing refuses, any question asks. The added context and the notice go out in every case.
 */
export function joined(answer: FullAnswer | PermissionAnswer): Outcome {
  if (answer === "allowed") return { ...NOTHING, decision: "allowed" };
  const { refusals, questions, context, messages, raisedTimeLimitMs, notice } = { ...SILENT, ...answer };
  const said = {
    context: [...context.map((one) => wordingOfRule(one)), ...messages.map((one) => wordingOfMessage(one))],
    notice: notice === null ? null : wordingOfMessage(notice),
  };
  if (refusals.length > 0) return { ...said, decision: "refused", reasons: refusals.map((one) => wordingOfRule(one)), raisedTimeLimitMs: null };
  return { ...said, decision: questions.length > 0 ? "asked" : "none", reasons: questions.map((one) => wordingOfRule(one)), raisedTimeLimitMs };
}
