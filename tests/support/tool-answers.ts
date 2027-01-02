// What a test of a tool calls it by and compares its answer with: a call through the stub to the plugin as it ships, and the words of
// bionic's own messages and rules.
import { expect, test } from "bun:test";
import { chmodSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type DeclaredMessage, type FactsByMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { Called, Caller } from "../stub/claude-code.ts";
import { keptAt } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import type { Arguments } from "./sample-calls.ts";
import { ALONE, before, inSession, OF_PAYMENTS, PAYMENTS, turnedAway, twoRuns, type TwoRuns } from "./two-runs.ts";
import { valueOf } from "./value-of.ts";

export const message = <Name extends keyof FactsByMessage>(name: Name, facts: FactsByMessage[Name]): string => wordingOfMessage<Name>({ message: name, facts });
export const ruled = <Name extends keyof FactsByRule>(rule: Name, facts: FactsByRule[Name]): string => wordingOfRule({ rule, facts });

/** A rule with what it refuses for, and its words. */
export type RuleSaid = { readonly [Name in keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[keyof FactsByRule];
export const ruleSays = <Name extends keyof FactsByRule>([rule, facts]: readonly [Name, FactsByRule[Name]]): string => ruled(rule, facts);
export const says = ({ message: name, facts }: DeclaredMessage): string => message(name, facts);

/** The result of a call that was refused by these rules, and of one that did its work. */
export const refused = (...said: readonly RuleSaid[]) => ({ failed: true, text: said.map(ruleSays).join("\n\n") });
export const did = (...said: readonly string[]) => ({ failed: false, text: said.join("\n\n") });

/** What a tool answers, and whether that is a failure: its words, one part after the other. */
export type Answer = readonly [words: string, failed: boolean];
export const done = (...words: readonly string[]): Answer => [words.join("\n\n"), false];
export const not = (...words: readonly string[]): Answer => [words.join("\n\n"), true];

/** A call, and the answer to the question before it where one is asked. */
export const call = (claude: Caller, tool: ToolName, given: Arguments = {}, answers: "person-yes" | "person-no" = "person-yes"): Promise<Called> => claude.call(`${OWN_TOOL}${tool}`, given, { answers });
/** A tool may refuse its call before the principal is asked about it, and then that is its answer, in the same words. */
export const answerOf = ({ before: { decision, reasons }, result: { text, failed } }: Called): Answer => (decision === "refused" ? not(...reasons) : [text, failed]);
export const answer = async (claude: Caller, tool: ToolName, given: Arguments = {}): Promise<Answer> => answerOf(await call(claude, tool, given));
/** The offer to have a refusal let through once, which comes after its words. */
const OFFER = /\n\nTo have it let through once, ask the user with bionic's tool override_request, key (([a-z-]+)\.[0-9a-f]{12})\.$/;
/** An answer without that offer, with the key the offer gives and the rule it is for. Both are empty where nothing was offered. */
export function offered([words, failed]: Answer): { readonly answer: Answer; readonly key: string; readonly rule: string } {
  const [, key = "", rule = ""] = OFFER.exec(words) ?? [];
  return { answer: [words.replace(OFFER, ""), failed], key, rule };
}
/** A call, and its answer without that offer. */
export async function callLessTheOffer(claude: Caller, tool: ToolName, given: Arguments = {}): Promise<Called> {
  const { result, ...called } = await call(claude, tool, given);
  const { answer: [text] } = offered([result.text, result.failed]);
  return { ...called, result: { ...result, text } };
}
/** A call that is refused, and then the principal's yes to have that very call let through once. Gives the rule it was refused by. */
export async function letThrough(claude: Caller, tool: ToolName, given: Arguments = {}): Promise<string> {
  const { key, rule } = offered(await answer(claude, tool, given));
  await call(claude, "override_request", { key });
  return rule;
}

/** The same call in two cores, one started after the other was ended. */
export async function twice(where: World, of: string, tool: ToolName, given: Arguments = {}): Promise<readonly [Answer, Answer]> {
  const once = async (): Promise<Answer> => { await using claude = inSession(where, of); return await answer(claude, tool, given); };
  return [await once(), await once()];
}

export type Entry = RunEntry["entry"];
export type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
/** What a yes at the prompt of this call is recorded with. */
export const atPrompt = (of: string) => ({ how: "permission-prompt", call: idOf("tool-call", of) }) as const;
/** The entries of these kinds in a run's record, in its order. */
export const entriesIn = <Kind extends Entry["kind"]>(where: World, run: string, ...kinds: readonly Kind[]): readonly Of<Kind>[] =>
  valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(where, runRecord.place, { run }))) })).entries
    .map(({ entry }) => entry).filter((entry): entry is Of<Kind> => kinds.some((kind) => kind === entry.kind));

/** A tool of the orchestrator's alone is refused to a session that directs no run and to an agent of the run, before anything is done. */
export async function expectOnlyTheOrchestrator({ where, agents: [agent] }: TwoRuns, tool: ToolName, given: Arguments): Promise<void> {
  await using alone = inSession(where, ALONE);
  await using own = inSession(where, OF_PAYMENTS);
  for (const [claude, by, who] of [[alone, "another-session", null], [own, "agent", agent ?? null]] as const) {
    const { heard } = await before(claude, tool, given, who);
    expect([by, heard.decision, heard.reasons]).toEqual([by, "refused", [turnedAway(tool, by)]]);
  }
}

export interface ChangesARun {
  readonly tool: ToolName;
  readonly given: Arguments;
  /** What the run's record holds that the call is about. */
  readonly standing: readonly Entry[];
  /** The entries of the kind the tool adds. */
  readonly added: (where: World) => readonly unknown[];
  /** What the tool says where it could not add one, and why. */
  readonly isSaid: (fault: string) => string;
}
/** What a tool that adds to an open run answers where there is none to go on with, or its record cannot be written. */
export function testRunsThatCannotGoOn({ tool, given, standing, added, isSaid }: ChangesARun): void {
  test("nothing is recorded in a run that is closed or whose plan is gone, nor where its record cannot be written, and each is said", async () => {
    const { where } = twoRuns(standing);
    const [plan, record] = [join(where.project, `${PAYMENTS}.plan.md`), keptAt(where, runRecord.place, { run: PAYMENTS })];
    const held = added(where).length;
    await using claude = inSession(where, OF_PAYMENTS);
    chmodSync(record, 0o400);
    const [words, failed] = await answer(claude, tool, given);
    expect([failed, words.startsWith(isSaid("").slice(0, 40)), words.includes("EACCES")]).toEqual([true, true, true]);
    chmodSync(record, 0o600);
    unlinkSync(plan);
    expect(await answer(claude, tool, given)).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "read", plan: "absent" })));
    writeFileSync(plan, "# A plan\n");
    expect(added(where)).toHaveLength(held);

    const closed = twoRuns([...standing, [at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using late = inSession(closed.where, OF_PAYMENTS);
    expect(await answer(late, tool, given)).toEqual(not(ruled("call-has-an-open-run", { why: "closed", runs: [PAYMENTS] })));
    expect(added(closed.where)).toHaveLength(held);
  });
}
