// The table from a rule's name to its wording. Each module of the domain has one file of it under `rules/`, where a rule of that
// module without a wording fails the compiler, so that the writers of two modules never write one file.
import type { Message } from "../core/rule.ts";
import { paragraphs } from "../core/text/paragraphs.ts";
import type { FactsByRule, Question, RuleName } from "../domain/declared.ts";
import { wordings as admission } from "./rules/admission.ts";
import { wordings as agents } from "./rules/agents.ts";
import { wordings as closeOut } from "./rules/close-out.ts";
import { wordings as evidence } from "./rules/evidence.ts";
import { wordings as install } from "./rules/install.ts";
import { wordings as landing } from "./rules/landing.ts";
import { wordings as monitor } from "./rules/monitor.ts";
import { wordings as permissions } from "./rules/permissions.ts";
import { wordings as plan } from "./rules/plan.ts";
import { wordings as report } from "./rules/report.ts";
import { wordings as run } from "./rules/run.ts";
import { wordings as shellCommand } from "./rules/shell-command.ts";
import { wordings as steps } from "./rules/steps.ts";
import { type Table, type Wording, wording } from "./wording.ts";

const table: Table<FactsByRule> = {
  ...shellCommand, ...plan, ...run, ...agents, ...evidence, ...admission, ...steps, ...landing, ...permissions, ...install, ...report, ...monitor, ...closeOut,
};

/** The words of what a rule said. */
export const wordingOfRule = <Name extends RuleName>({ rule, facts }: { readonly rule: Name; readonly facts: FactsByRule[Name] }): Wording => wording(table[rule](facts));
/** The words of what a pass over the run found, which has the name and the facts of the rule that found it. */
export const wordingOfFound = <Name extends RuleName>({ message, facts }: Message<Name, FactsByRule[Name]>): Wording => wordingOfRule({ rule: message, facts });
/** Whether the words the principal was asked in hold this question as it stands now: a yes is to what was shown. */
export const isAskedIn = (asked: string, question: Question): boolean => asked.includes(wordingOfRule(question));
/** The words of what the principal is asked at once. */
export const wordingOfQuestions = (questions: readonly Question[]): Wording => wording(paragraphs(questions.map((one) => wordingOfRule(one))));
