// A second opinion on a text of a run: whoever is to go on with the text has a fresh agent asked about it here, and goes by what the run's
// record then holds. Who asks the agent is handed in, so nothing here starts one.
import { consult } from "../core/consult.ts";
import { type Id, parseId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import type { RunState } from "../domain/run/types.ts";
import { type AskForOpinion, type GivenOpinionOnAText, type OpinionQuestion, type OpinionToAsk, type OpinionWanted, standingOpinion } from "../domain/steps/opinions.ts";
import { noOpinionWasGiven, objectionIsAnsweredBeforeACall, onlyAnObjectionIsKeptOver, opinionToAskFor } from "../domain/steps/question-rules.ts";
import { opinionsOn } from "../domain/steps/recorded-decisions.ts";
import { notKept } from "../formats/change.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { NOBODY_TO_ASK } from "../messages/phrases.ts";
import type { Called } from "./caller.ts";
import { addToRun } from "./runs.ts";

/** Nobody can be asked with this one, and it says so. What waits for an opinion goes on without one. */
export const noAsker: AskForOpinion = () => Promise.resolve({ result: "no-answer", reason: NOBODY_TO_ASK });

export interface TextToAskAbout extends Omit<OpinionWanted, "given"> {
  readonly of: OpinionQuestion["of"];
  /** Why the text stands as it is over an objection to it. Null where that is not said. */
  readonly keep: string | null;
  /** The texts to hand over, gathered only where somebody is asked. */
  readonly question: (wanted: Exclude<OpinionToAsk, { readonly ask: "nothing" }>) => Promise<OpinionQuestion>;
}
/** The opinion that stands on a text, and what the agent is told of it. With a refusal the text goes no further. */
export interface OpinionOnAText {
  readonly stands: GivenOpinionOnAText | null;
  readonly says: readonly (Refusal | AddedContext)[];
}

const GONE_ON_WITH = [objectionIsAnsweredBeforeACall, noOpinionWasGiven] as const;

/** An opinion has the id of the call it was asked at. A call asks for one. */
function opinionAt(call: Called["call"]): Id<"opinion"> {
  const id = parseId("opinion", call);
  if (!id.ok) throw new Error("the id of a call is no id of an opinion");
  return id.value;
}

/** Gives the fault where the run's record could not be added to. */
export async function secondOpinionOn(
  { of, documents, whole, keep, isKept, question }: TextToAskAbout,
  run: RunState,
  called: Pick<Called, "store" | "clock" | "over" | "call" | "caller">,
  ask: AskForOpinion,
): Promise<Result<OpinionOnAText, string>> {
  const add = async (entry: RunEntry["entry"]): Promise<string | null> => notKept(await addToRun(run.run, called.caller.session, entry, called, called.call));
  const goingOnWith = (stands: GivenOpinionOnAText): Result<OpinionOnAText, string> => succeeded({ stands, says: consult(GONE_ON_WITH, { of, stands }, [], "never") });

  const given = opinionsOn(of, run);
  if (keep !== null) {
    const stands = standingOpinion(given, documents);
    const says = consult([onlyAnObjectionIsKeptOver] as const, { of, stands }, [], "never");
    if (stands === null || says.length > 0) return succeeded({ stands, says });
    const fault = await add({ kind: "opinion-kept", opinion: stands.opinion, reason: keep });
    return fault === null ? goingOnWith({ ...stands, keptBecause: keep }) : failed(fault);
  }

  const wanted = opinionToAskFor.decide({ given, documents, whole, isKept });
  if (wanted.ask === "nothing") return goingOnWith(wanted.stands);
  const opinion = opinionAt(called.call);
  // The asking is kept before anyone is asked: an answer to a question the record does not hold would count for nothing.
  const unasked = await add({ kind: "opinion-asked", opinion, question: of, documents });
  if (unasked !== null) return failed(unasked);
  const { result, reason } = await ask(await question(wanted));
  const ungiven = await add({ kind: "opinion-given", opinion, result, reason, file: null });
  return ungiven === null ? goingOnWith({ opinion, documents, result, reason, keptBecause: null }) : failed(ungiven);
}
