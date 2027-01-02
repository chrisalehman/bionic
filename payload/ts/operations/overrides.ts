// What lets a refused action go on: an override the principal gave for these very refusals. It is looked for and used in one way for a
// shell command and for a call of a tool, and what is refused is kept in one way, for the tool that asks for an override shows what was kept.
import { consult } from "../core/consult.ts";
import type { Id, RunName, SessionId, ToolCallId } from "../core/ids.ts";
import { maskCommand, type MaskedText } from "../core/mask.ts";
import { type Result, succeeded } from "../core/result.ts";
import { digestOfValue } from "../core/text/digest.ts";
import { type AddedContext, allRules, type Refusal } from "../domain/declared.ts";
import { keyOf, overrideIsOffered, overrideStands, overrideWaitsForItsUseToBeKept } from "../domain/permissions/override.ts";
import type { Action, CalledTool, Override, OverrideKey } from "../domain/permissions/types.ts";
import { addEntry, claimName, notKept } from "../formats/change.ts";
import { overrideUse } from "../formats/claims/override-use.ts";
import { runRecord } from "../formats/records/run-record.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { wordingToKeep } from "../messages/tell/before-shell-command.ts";
import type { Store } from "../system/store.ts";
import type { Working } from "./apply.ts";
import { type BeforeAsking, byThisCore, type CallToCome, type Said, type ToolAnswer, type ToolToCome } from "./caller.ts";
import { headWhereKnown } from "./git-answers.ts";
import { failsOnUnread, recordAt, tried, valueAt, valuesOf } from "./kept.ts";
import { type RunUnderWay, runUnderWay } from "./run-read.ts";
import { openRunNamed } from "./runs.ts";
import { addToSession } from "./sessions.ts";
import { planUnderWay } from "./step-facts.ts";

/** One thing that was asked for, and by whom. */
export interface RefusedAction {
  readonly action: Action;
  /** As the principal is shown it, and as the record names it. */
  readonly shown: MaskedText;
  readonly session: SessionId;
  readonly call: ToolCallId;
  /** The open run it was asked for in. Null where there is none, or where it is not known, and then nothing lets it go on. */
  readonly run: RunUnderWay | null;
}
type Key = OverrideKey<Refusal["rule"]>;
export interface PastRefusals {
  /** Null where one of the refusals may not be passed. */
  readonly key: Key | null;
  /** Those an override opened: all of them, or none. */
  readonly opened: readonly Refusal[];
  /** Those the action is refused with. */
  readonly standing: readonly Refusal[];
}

/** The commit an override holds at: where the run's working branch stands. Null where there is none, or where it cannot be read. */
export async function commitOfOverrides(under: RunUnderWay): Promise<Id<"commit"> | null> {
  const { plan: { header: { workingBranch } } } = await planUnderWay(under);
  return headWhereKnown(under.begun.project, workingBranch);
}

/** What some refusals are known by, and the override that stands for them. */
interface StandingOverride {
  /** Null where one of the refusals may not be passed. */
  readonly key: Key | null;
  /** Null where none stands. */
  readonly override: Override | null;
}
/** The override that stands for these refusals and was not used yet. `rules` are the ones they came from. */
export async function overrideFor(refusals: readonly Refusal[], rules: Parameters<typeof keyOf>[1], { action, session, run: under }: Pick<RefusedAction, "action" | "session" | "run">, store: Store): Promise<StandingOverride> {
  const key = keyOf(refusals, rules, action);
  if (key === null || under === null || under.run.overrides.length === 0) return { key, override: null };
  const commit = await commitOfOverrides(under);
  const given = (await recordAt(runRecord, { run: under.run.run }, store, failsOnUnread)).flatMap(({ at, session: by, entry }) => (entry.kind === "override-given" ? [{ ...entry, at, session: by }] : []));
  const uses = await valuesOf(given.map(({ direction }) => direction.call), (call) => valueAt(overrideUse, { "tool-call": call }, store, failsOnUnread));
  return { key, override: overrideStands.decide({ overrides: given.map((one) => ({ ...one, used: uses.get(one.direction.call) ?? null })), key, session, commit, isDryRun: false }) };
}

const USE = [overrideWaitsForItsUseToBeKept] as const;
/** Uses up the override that stands for these refusals, where one does. Without its use kept it opens nothing. */
export async function passedBy(refusals: readonly Refusal[], { key, override }: StandingOverride, of: RefusedAction, working: Working): Promise<PastRefusals> {
  if (key === null || override === null) return { key, opened: [], standing: refusals };
  const { session, call, shown } = of;
  const claimed = await byThisCore(working, (by) => claimName(overrideUse, { "tool-call": override.direction.call }, { ...by, session, call, key }));
  const entry = { kind: "action-let-through", action: "override", object: shown } as const;
  const changes = claimed.gave !== "done" ? [claimed] : [claimed, await byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call, override: key, entry }))];
  const notUsed = consult(USE, { changes }, [], "never");
  return notUsed.length > 0 ? { key, opened: [], standing: [...refusals, ...notUsed] } : { key, opened: refusals, standing: [] };
}

// ---- what stays refused

const OFFER = [overrideIsOffered] as const;
/** Keeps what was refused, and gives the way to have it let through, which rests on that. */
export async function keptAsRefused(refusals: readonly Refusal[], key: Key | null, { shown, session, call, run }: RefusedAction, working: Working): Promise<readonly AddedContext[]> {
  const kept = await addToSession(session, { kind: "refused", rules: refusals.map(({ rule }) => rule), key, action: shown, said: refusals.map((one) => wordingToKeep(one)) }, working, call);
  return consult(OFFER, { key: notKept(kept) === null ? key : null, hasRun: run !== null, isDryRun: false }, [], "never");
}

// ---- a call of a tool

/** A tool may be refused by any of them. */
const REFUSING: Parameters<typeof keyOf>[1] = allRules.filter((rule): rule is Extract<typeof rule, { readonly says: "refuse" }> => rule.says === "refuse");

/** A call of a tool as an override knows it. Every argument counts, in whichever order they were given, and the folder, from which a path in them is read. */
async function callToPass({ tool, shown }: Pick<CalledTool, "tool" | "shown">, { call, folder, caller: { session, run }, store }: CallToCome): Promise<RefusedAction> {
  const under = run === null ? succeeded(null) : await tried(openRunUnderWay(run, session, store));
  return { action: { kind: "tool", digest: digestOfValue({ tool, given: shown.toSorted(), folder }) }, shown: maskCommand({ raw: [tool, ...shown].join("\n") }), session, call, run: under.ok ? under.value : null };
}
async function openRunUnderWay(name: RunName, session: SessionId, store: Store): Promise<RunUnderWay | null> {
  const run = await openRunNamed(name, store);
  return run === null ? null : runUnderWay(run, session, store);
}

/** A refusal is kept only for the override it may be passed by, and there is none outside a run. */
const offered = async (refusals: readonly Refusal[], key: Key | null, of: RefusedAction, working: Working): Promise<readonly AddedContext[]> => (key === null || of.run === null ? [] : keptAsRefused(refusals, key, of, working));

/** What a tool says before the principal is asked about a call of it, with the override counted that stands for what it refuses. The call itself uses that up. */
export async function saidBefore(tool: ToolToCome, call: CallToCome): Promise<BeforeAsking & { readonly context: readonly AddedContext[] }> {
  const first = await tool.beforeQuestion(tool, call);
  if (first.refusals.length === 0) return { ...first, context: [] };
  const of = await callToPass(tool, call);
  const { key, override } = await overrideFor(first.refusals, REFUSING, of, call.store);
  const said = override === null ? first : await tool.beforeQuestion(tool, { ...call, opened: first.refusals });
  if (said.refusals.length === 0) return { ...said, context: [] };
  return { ...said, shows: [], context: await offered(said.refusals, override === null ? key : keyOf(said.refusals, REFUSING, of.action), of, call) };
}

/** Whether what a tool says is why it did nothing. */
const isRefusal = (one: Said): one is Refusal => "rule" in one && one.says === "refuse";
const refusalsIn = ({ did, says }: ToolAnswer): readonly Refusal[] => (did ? [] : says.filter(isRefusal));
/** The refusals a call would meet, by what its tool judged of it. The event before the call asks for them, so that no yes is asked for what the tool then refuses. */
export const refusalsMet = (judged: Result<unknown, ToolAnswer>): readonly Refusal[] => (judged.ok ? [] : refusalsIn(judged.error));
/**
 * What a tool answers, with the override counted that stands for what it refused: the tool is then asked once more, with those refusals
 * opened. So a tool that is refused has changed nothing before it says so. What is refused after that has a key of its own.
 */
export async function answeredPast(tool: Pick<CalledTool, "tool" | "shown">, call: CallToCome, answer: (opened: readonly Refusal[]) => Promise<ToolAnswer>): Promise<ToolAnswer> {
  const first = await answer([]);
  const refused = refusalsIn(first);
  if (refused.length === 0) return first;
  const of = await callToPass(tool, call);
  const { key, opened, standing } = await passedBy(refused, await overrideFor(refused, REFUSING, of, call.store), of, call);
  if (opened.length === 0) return { did: false, says: [...first.says, ...standing.slice(refused.length), ...await offered(refused, key, of, call)] };
  const second = await answer(opened);
  const left = refusalsIn(second);
  return left.length === 0 ? second : { did: false, says: [...second.says, ...await offered(left, keyOf(left, REFUSING, of.action), of, call)] };
}
