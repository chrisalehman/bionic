// The rule of joining: what the rules of one event said becomes one outcome, in words. The harness runs one entry for an event, so it
// never joins answers of bionic's by a rule of its own.
import { wordingOfMessage } from "../messages/message.ts";
import { wordingOfFound, wordingOfRule } from "../messages/rule.ts";
import { wordingOfSaid } from "../messages/said.ts";
import { type FullAnswer, type RequestAnswer, SILENT } from "./handler.ts";
import { type EventResult, NOTHING } from "./event-result.ts";

export { type EventResult, NOTHING };

/**
 * Any refusal refuses, and every refusal is told. It takes the questions and the change with it, for there is nothing left to permit
 * or to change. Where nothing refuses, any question asks. The added context and the notice go out in every case.
 */
export function joined(answer: FullAnswer | RequestAnswer): EventResult {
  if (answer === "allow") return { ...NOTHING, decision: "allowed" };
  const { refusals, questions, says, context, found, messages, raisedTimeLimitMs, notice } = { ...SILENT, ...answer };
  const said = {
    context: [...says.map((one) => wordingOfSaid(one)), ...context.map((one) => wordingOfRule(one)), ...found.map((one) => wordingOfFound(one)), ...messages.map((one) => wordingOfMessage(one))],
    notice: notice === null ? null : wordingOfMessage(notice),
  };
  if (refusals.length > 0) return { ...said, decision: "refused", reasons: refusals.map((one) => wordingOfRule(one)), raisedTimeLimitMs: null };
  return { ...said, decision: questions.length > 0 ? "asked" : "none", reasons: questions.map((one) => wordingOfRule(one)), raisedTimeLimitMs };
}
