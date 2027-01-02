// The program with three rules declared in it, one that refuses, one that asks and one that tells, each worded by the one fact it has.
// It is a copy in the run's own folder, so that no test of how an answer is made rests on which rules the program holds.
import { cpSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { answerEntrance } from "../../payload/ts/claude-code/events-in.ts";
import type { AddedContext, Question, Refusal } from "../../payload/ts/domain/declared.ts";
import type { answerEvent } from "../../payload/ts/events/answering.ts";
import type { FullAnswer } from "../../payload/ts/events/handler.ts";
import type { joined } from "../../payload/ts/events/joining.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";

// What asks a rule of this module by its name still finds it.
const RULES = `import { asks, refuses, tells } from "../../core/rule.ts";
export * from "./rules-as-shipped.ts";
const decide = (input: { readonly says: string }): { readonly says: string } => input;
export const rules = [
  refuses({ name: "planted-refusal", decides: "Planted.", appliesTo: "shell-command", override: "never", measuredAfresh: [], decide }),
  asks({ name: "planted-question", decides: "Planted.", appliesTo: "shell-command", decide }),
  tells({ name: "planted-context", decides: "Planted.", appliesTo: "shell-command", decide }),
] as const;
`;
const WORDINGS = `import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/run/rules.ts";
import type { Wordings } from "../wording.ts";
export const wordings: Wordings<FactsIn<typeof rules>> = {
  "planted-refusal": ({ says }) => says,
  "planted-question": ({ says }) => says,
  "planted-context": ({ says }) => says,
};
`;

interface Program {
  readonly joined: typeof joined;
  readonly answerEvent: typeof answerEvent;
  readonly answerEntrance: typeof answerEntrance;
}
const isProgram = (found: Readonly<Record<string, unknown>>): found is Readonly<Record<string, unknown>> & Program =>
  ["joined", "answerEvent", "answerEntrance"].every((name) => typeof found[name] === "function");

/** Writes a copy of the program in which the module `run` declares these rules and no other, and gives the copy's folder. */
export function planted(rules: string, wordings: string): string {
  const root = join(realpathSync(mkdtempSync(join(tmpdir(), "planted-"))), "ts");
  cpSync(join(ROOT, "payload/ts"), root, { recursive: true });
  cpSync(join(root, "domain/run/rules.ts"), join(root, "domain/run/rules-as-shipped.ts"));
  writeFileSync(join(root, "domain/run/rules.ts"), rules);
  writeFileSync(join(root, "messages/rules/run.ts"), wordings);
  return root;
}

/** The functions of a copy with the three rules. */
export async function plantedProgram(): Promise<Program> {
  const root = planted(RULES, WORDINGS);
  const found: Record<string, unknown> = {};
  for (const path of ["events/joining.ts", "events/answering.ts", "claude-code/events-in.ts"]) {
    const held: unknown = await import(join(root, path));
    Object.assign(found, held);
  }
  if (!isProgram(found)) throw new Error("the copy lacks a function");
  return found;
}

const said = (rule: string, says: string, words: readonly string[]): string => JSON.stringify(words.map((one) => ({ rule, says, facts: { says: one } })));
/** What a rule of the copy said, once for each text. */
export const refusals = (...words: readonly string[]): readonly Refusal[] => JSON.parse(said("planted-refusal", "refuse", words)) as readonly Refusal[];
export const questions = (...words: readonly string[]): readonly Question[] => JSON.parse(said("planted-question", "ask", words)) as readonly Question[];
export const context = (...words: readonly string[]): readonly AddedContext[] => JSON.parse(said("planted-context", "tell", words)) as readonly AddedContext[];

/** An answer that says nothing, to add to. */
export const SILENT = { refusals: [], questions: [], context: [], found: [], messages: [], raisedTimeLimitMs: null, notice: null } as const satisfies FullAnswer;
