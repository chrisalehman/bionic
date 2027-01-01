// The one way a list of rules is asked about an input.
import type { ConsultedRule, Override } from "./rule.ts";

export type NamesIn<Rules extends readonly ConsultedRule<never>[]> = Rules[number]["name"];
export type SaidIn<Rules extends readonly ConsultedRule<never>[]> = NonNullable<ReturnType<Rules[number]["consult"]>>;

/** A list's rules seen as one type. It is what lets `consult` give back the exact facts of each rule of a mixed list. */
interface RuleOf<Input, Name extends string, Said> {
  readonly name: Name;
  readonly override?: Override;
  readonly consult: (input: Input) => Said | null;
}

/**
 * What the rules said about the input, in the list's order.
 *
 * `opened` names the refusals the principal let through: such a rule is not asked. A name opens nothing where its rule allows
 * no override, so a wrong set can never silence a rule that may not be passed.
 *
 * Only a refusal can end the list early. A question never does, since a later rule may refuse what it would ask about.
 */
export function consult<Input, const Rules extends readonly ConsultedRule<Input>[]>(
  rules: Rules & readonly RuleOf<Input, NamesIn<Rules>, SaidIn<Rules>>[],
  input: Input,
  opened: ReadonlySet<NamesIn<Rules>>,
  stop: "never" | "at-first-refusal",
): readonly SaidIn<Rules>[] {
  const list: readonly RuleOf<Input, NamesIn<Rules>, SaidIn<Rules>>[] = rules;
  const all: SaidIn<Rules>[] = [];
  for (const rule of list) {
    if (rule.override === "allowed" && opened.has(rule.name)) continue;
    const said = rule.consult(input);
    if (said === null) continue;
    all.push(said);
    if (stop === "at-first-refusal" && said.says === "refuse") break;
  }
  return all;
}
