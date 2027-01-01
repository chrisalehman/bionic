// Every rule of bionic's, and what follows from them for the compiler: the names, the facts of each, and the answers they make up. It
// stands after the thirteen modules and imports them all.
import type { Call } from "../core/calls.ts";
import type { SaidIn } from "../core/consult.ts";
import type { ConsultedRule, FactsShape, Message } from "../core/rule.ts";
import { rules as admission } from "./admission/rules.ts";
import { rules as agents } from "./agents/rules.ts";
import { rules as closeOut } from "./close-out/rules.ts";
import { rules as evidence } from "./evidence/rules.ts";
import { rules as install } from "./install/rules.ts";
import { rules as landing } from "./landing/rules.ts";
import { rules as monitor } from "./monitor/rules.ts";
import { rules as permissions } from "./permissions/rules.ts";
import { rules as plan } from "./plan/rules.ts";
import { rules as report } from "./report/rules.ts";
import { rules as run } from "./run/rules.ts";
import { rules as shellCommand } from "./shell-command/rules.ts";
import { rules as steps } from "./steps/rules.ts";

/** In the order of the modules, which decides nothing: the order rules are asked in belongs to the list of each tool and each event. */
export const allRules = [
  ...shellCommand, ...plan, ...run, ...agents, ...evidence, ...admission, ...steps,
  ...landing, ...permissions, ...install, ...report, ...monitor, ...closeOut,
] as const;

/** What the rules of a list say. A rule that only chooses says nothing, so it is not among them. */
type SaidBy<Rules extends readonly unknown[]> = SaidIn<readonly Extract<Rules[number], ConsultedRule<never>>[]>;
/** The facts of each rule of a list that says something, by the rule's name. */
export type FactsIn<Rules extends readonly unknown[]> = { readonly [One in SaidBy<Rules> as One["rule"]]: One["facts"] };

export type FactsByRule = FactsIn<typeof allRules>;
/** The name of a rule that says something. */
export type RuleName = keyof FactsByRule;

type Anything = SaidBy<typeof allRules>;
export type Refusal = Extract<Anything, { readonly says: "refuse" }>;
export type Question = Extract<Anything, { readonly says: "ask" }>;
export type AddedContext = Extract<Anything, { readonly says: "tell" }>;

/**
 * What an event is answered with. It has no "allow": no rule of bionic's gives Claude Code's own yes. The event of no call has `never`
 * for its call, and one that gives no notice `never` for that. Each of the three lists is worded by itself: with some thousand rules
 * the compiler refuses an array that joins them, as too many kinds to compare.
 */
export interface EventAnswer<Of extends Call, Notice extends Message<string, FactsShape>> {
  /** With any of them the action is refused. */
  readonly refusals: readonly Refusal[];
  /** Where there is no refusal, any of them puts the action to the principal. */
  readonly questions: readonly Question[];
  /** It goes out in every case. */
  readonly context: readonly AddedContext[];
  /** The call as it is to run in place of the one that came. A refusal drops it. */
  readonly rewrite: Of | null;
  readonly notice: Notice | null;
}
