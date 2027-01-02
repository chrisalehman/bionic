// A decision, a ruling and a second opinion as the run's record keeps them, in the form in which the rules on them take them.
import type { Plan } from "../plan/types.ts";
import type { Putting, RunState } from "../run/types.ts";
import type { RunAtAStart } from "../admission/start-order.ts";
import type { PutAs } from "./decision-rules.ts";
import { type Answer, type DecisionToPut, type Grant, type GrantOf, type Ruling, whatARulingDoes } from "./decisions.ts";
import type { GivenOpinionOnAText, OpinionQuestion } from "./opinions.ts";

type Whole = NonNullable<Putting["whole"]>;
type Shown<One> = One extends object ? Omit<One, "answer"> : never;
/** What one answer grants, with what the record keeps of what the principal was shown of it. */
export type KeptGrant<A extends Answer> = Shown<Whole["grants"][number]> & { readonly answer: A };
/** The grant alone. */
function grantOf<A extends Answer>(grant: KeptGrant<A>): GrantOf<A> {
  const { answer } = grant;
  switch (grant.what) {
    case "approval": return { what: "approval", answer, approval: grant.approval, words: grant.words };
    case "allowance": return { what: "allowance", answer, allowance: grant.allowance, to: grant.to };
    case "plan": case "release-over": return { what: grant.what, answer };
    case "cause": return { what: "cause", answer, cause: grant.cause, resolution: grant.resolution };
  }
}
export const grantsIn = ({ whole }: Pick<Putting, "whole">): readonly Grant[] => (whole?.grants ?? []).map((one) => grantOf<Answer>(one));

/** The decision in all its words, put so many times with this one counted. Null where the record keeps its title and its options alone. */
export function decisionIn(put: Pick<Putting, "question" | "whole">, round: number): DecisionToPut | null {
  const { question, whole } = put;
  if (whole === null) return null;
  const { undoing, undoingWhy, principle, facts, why, changed } = whole;
  const words = { title: question, round, undoing, undoingWhy, principle, facts, why, changed };
  return whole.form === "options"
    ? { ...words, form: "options", measures: whole.measures, options: whole.options, recommends: whole.recommends, grants: whole.grants.map((one) => grantOf<number>(one)) }
    : { ...words, form: "yes-or-no", yes: whole.yes, no: whole.no, recommends: whole.recommends, grants: whole.grants.map((one) => grantOf<"yes" | "no">(one)) };
}
export const putAs = ({ options }: Pick<Putting, "options">): PutAs => (options.length > 0 ? { form: "options", options: options.length } : { form: "yes-or-no" });

/** The answer that words are. Null where they are none. */
function answerIn(words: string): Answer | null {
  if (words === "yes" || words === "no") return words;
  return /^[1-9][0-9]*$/.test(words) ? Number(words) : null;
}
/** How a decision was settled since it was put. Null while it is open. An entry that does not say how holds the words alone. */
export function rulingIn({ ruled }: Pick<Putting, "ruled">): Ruling | null {
  if (ruled === null) return null;
  const { settled, ruling, direction } = ruled;
  switch (settled?.how) {
    case "own": return { by: "orchestrator", rule: settled.rule };
    case "option": return { by: "principal", answer: settled.option };
    case "yes-or-no": return { by: "principal", answer: settled.answer };
    case "rejected": return { by: "principal", rejects: settled.words };
    case undefined: {
      if (direction === null) return { by: "orchestrator", rule: ruling };
      const answer = answerIn(ruling);
      return answer === null ? { by: "principal", rejects: ruling } : { by: "principal", answer };
    }
  }
}
/** Whether the principal sent the question back as wrongly asked. */
export function isRejected(put: Pick<Putting, "ruled">): boolean {
  const ruling = rulingIn(put);
  return ruling !== null && "rejects" in ruling;
}

/**
 * The decisions that keep tasks of the plan from starting, each with those it was put to hold. It holds them while it is open, and also
 * once the principal said no to it or sent it back: the work that rested on a yes has none.
 */
export const decisionsThatHold = ({ decisions }: Pick<RunState, "decisions">, { tasks }: { readonly tasks: Pick<Plan["tasks"], "keys"> }): RunAtAStart["decisions"] => [...decisions.values()].flatMap((put) => {
  const ruling = rulingIn(put);
  const holds = [...tasks.keys()].filter((task) => put.whole?.holds.includes(task) === true);
  return holds.length > 0 && (ruling === null || whatARulingDoes(put.decision, ruling, []).declines) ? [{ decision: put.decision, holds }] : [];
});

const RESULTS = ["agrees", "objects", "no-answer"] as const satisfies readonly GivenOpinionOnAText["result"][];
/**
 * The opinions that came back on texts of one kind, in their order. One that was asked for and never came is no answer to go by. A result
 * that is none of the three may be an objection, so nothing is made of it.
 */
export function opinionsOn(of: OpinionQuestion["of"], { opinions }: Pick<RunState, "opinions">): readonly GivenOpinionOnAText[] {
  return opinions.flatMap(({ asked, given, kept }) => {
    if (asked.question !== of || given === null) return [];
    const result = RESULTS.find((word) => word === given.result);
    if (result === undefined) throw new Error(`the second opinion ${asked.opinion} came to ${given.result}, which is no result there is`);
    return [{ opinion: asked.opinion, documents: asked.documents, result, reason: given.reason ?? "", keptBecause: kept?.reason ?? null }];
  });
}
