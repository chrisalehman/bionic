// The conditions of a step all together, as a person or a report is shown them: which the step has, and how each stands.
import { conditionRules } from "./condition-rules.ts";
import type { StepCondition } from "./types.ts";

type InputOf<Rule> = Rule extends { readonly isAsked: (input: infer Input) => boolean } ? Input : never;
type AllOf<Union> = (Union extends unknown ? (one: Union) => void : never) extends (all: infer Whole) => void ? Whole : never;
/** Everything the conditions of a step are read from. */
export type FactsOfAStep = AllOf<InputOf<(typeof conditionRules)[number]>>;

/** What nobody could read. It is refused like what is not met, and said apart from it. */
const NOT_KNOWN: ReadonlySet<unknown> = new Set(["not-known", "not-read"]);

export const conditionsOf = (facts: FactsOfAStep): readonly StepCondition[] =>
  conditionRules.filter(({ isAsked }) => isAsked(facts)).map((rule) => {
    const said = rule.consult(facts);
    const state = said === null ? "met" : "why" in said.facts && NOT_KNOWN.has(said.facts.why) ? "not-known" : "not-met";
    return { name: rule.name, step: facts.step, before: facts.before, state };
  });
