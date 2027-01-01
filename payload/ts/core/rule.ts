// A rule is one thing bionic decides, as one value: made once, in the module of its subject, by one of the four makers here.
// What a rule says is its name and its facts. It holds no words: a wording is made from it as the answer leaves the program.
import type { Call } from "./calls.ts";

export type FactValue = string | number | boolean | readonly string[];
/** A bound for type parameters. A rule's facts are a type alias: an interface does not pass it. */
export type FactsShape = { readonly [fact: string]: FactValue };

/** What a rule decides on: one of the five calls, a use of a tool of bionic's own, another event, or the monitor's pass. */
export type AppliesTo =
  | Call["kind"]
  | "tool"
  | "tool-call-ended" | "shell-command-failed"
  | "agent-started" | "session-started"
  | "prompt" | "command-page"
  | "permission-request"
  | "turn-end" | "agent-turn-end"
  | "monitor";

export type Spoken = "refuse" | "ask" | "tell";
export type Override = "allowed" | "never";

/** What a rule said about one input. */
export interface Said<Name extends string, Says extends Spoken, Facts extends FactsShape> {
  readonly rule: Name;
  readonly says: Says;
  readonly facts: Facts;
}

/** Anything else there is to say, by a name of its own. */
export interface Message<Name extends string, Facts extends FactsShape> {
  readonly message: Name;
  readonly facts: Facts;
}

interface Declared<Name extends string> {
  readonly name: Name;
  /** One sentence, which the printed list of rules shows. */
  readonly decides: string;
  readonly appliesTo: AppliesTo;
}

interface Deciding<Name extends string, Input, Facts extends FactsShape> extends Declared<Name> {
  /** Null where the rule has nothing to say about the input. */
  readonly decide: (input: Input) => Facts | null;
}

interface Refusing<Name extends string, Input, Facts extends FactsShape> extends Deciding<Name, Input, Facts> {
  readonly override: Override;
  /** The facts that may differ at the next try of the same action. The key of an override leaves them out. */
  readonly measuredAfresh: readonly (keyof Facts & string)[];
}

interface Speaking<Name extends string, Says extends Spoken, Input, Facts extends FactsShape> {
  readonly says: Says;
  readonly consult: (input: Input) => Said<Name, Says, Facts> | null;
}

export type RefusingRule<Name extends string, Input, Facts extends FactsShape> = Refusing<Name, Input, Facts> & Speaking<Name, "refuse", Input, Facts>;
export type AskingRule<Name extends string, Input, Facts extends FactsShape> = Deciding<Name, Input, Facts> & Speaking<Name, "ask", Input, Facts>;
export type TellingRule<Name extends string, Input, Facts extends FactsShape> = Deciding<Name, Input, Facts> & Speaking<Name, "tell", Input, Facts>;

/** A rule that says nothing to anyone: it chooses, and the operation does what it chose. */
export interface ChoosingRule<Name extends string, Input, Choice> extends Declared<Name> {
  readonly says: "nothing";
  readonly decide: (input: Input) => Choice;
}

/** What a list of rules holds: any rule that says something about this input. */
export interface ConsultedRule<Input> {
  readonly name: string;
  readonly says: Spoken;
  /** Only a refusal has it: a question is answered and a telling heard, so neither is overridden. */
  readonly override?: Override;
  readonly measuredAfresh?: readonly string[];
  readonly consult: (input: Input) => Said<string, Spoken, FactsShape> | null;
}

/** What makes a refusal the same one again: its facts, less those its rule marks as measured afresh. */
export const stableFacts = ({ measuredAfresh = [] }: Pick<ConsultedRule<never>, "name" | "measuredAfresh">, facts: FactsShape): FactsShape =>
  Object.fromEntries(Object.entries(facts).filter(([fact]) => !measuredAfresh.includes(fact)));

function speaking<Name extends string, Says extends Spoken, Input, Facts extends FactsShape>(rule: Deciding<Name, Input, Facts>, says: Says): Speaking<Name, Says, Input, Facts> {
  return {
    says,
    consult: (input) => {
      const facts = rule.decide(input);
      return facts === null ? null : { rule: rule.name, says, facts };
    },
  };
}

/** A rule that stops the action. */
export function refuses<const Name extends string, Input, Facts extends FactsShape>(rule: Refusing<Name, Input, Facts>): RefusingRule<Name, Input, Facts> {
  return { ...rule, ...speaking(rule, "refuse") };
}

/** A rule that puts the action to the principal. */
export function asks<const Name extends string, Input, Facts extends FactsShape>(rule: Deciding<Name, Input, Facts>): AskingRule<Name, Input, Facts> {
  return { ...rule, ...speaking(rule, "ask") };
}

/** A rule that lets the action go on and adds what the agent should know. */
export function tells<const Name extends string, Input, Facts extends FactsShape>(rule: Deciding<Name, Input, Facts>): TellingRule<Name, Input, Facts> {
  return { ...rule, ...speaking(rule, "tell") };
}

export function chooses<const Name extends string, Input, Choice>(rule: Omit<ChoosingRule<Name, Input, Choice>, "says">): ChoosingRule<Name, Input, Choice> {
  return { ...rule, says: "nothing" };
}
