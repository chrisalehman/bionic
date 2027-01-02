// What the store holds of a run, gathered for whoever handles an event or a tool call, and the one way an entry of an event is added to
// it. It reads the files; what the entries add up to is the domain's to say.
import type { RunName, SessionId, ToolCallId } from "../core/ids.ts";
import type { Timestamp } from "../core/time.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import type { ReadingOfRun } from "../domain/run/rules.ts";
import { runOfCall } from "../domain/run/session.ts";
import { stateOf } from "../domain/run/state.ts";
import type { RunState, SeenRun } from "../domain/run/types.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { replyUse } from "../formats/claims/reply-use.ts";
import { type RunBegun, runBegun } from "../formats/claims/run-begun.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import { readBytes } from "../system/files.ts";
import { holds } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { failsOnUnread, idsKept, recordAt, tried, valueAt, valuesOf } from "./kept.ts";

/** A run that was read whole, with the moment of its last entry, or of its beginning where it has none yet. */
interface ReadRun {
  readonly state: RunState;
  readonly lastEntryAt: Timestamp;
}
async function readRun(run: RunName, store: Store): Promise<ReadRun | null> {
  const begun = await valueAt(runBegun, { run }, store, failsOnUnread);
  return begun === null ? null : readBegun(run, begun, store);
}
async function readBegun(run: RunName, begun: RunBegun, store: Store): Promise<ReadRun> {
  const entries = await recordAt(runRecord, { run }, store, failsOnUnread);
  const replies = entriesOfKind(entries, "reply-awaited").map(({ reply }) => reply);
  const replyUses = await valuesOf(replies, (reply) => valueAt(replyUse, { run, reply }, store, failsOnUnread));
  return { state: stateOf({ run, begun, entries, replyUses }), lastEntryAt: entries.at(-1)?.at ?? begun.at };
}

/**
 * The state of a run, for a rule to rest on, and null where no run of this name was begun in the project. A damaged line may be the very
 * one the rule would rest on, so with one there is none.
 */
export const runOf = async (run: RunName, store: Store): Promise<RunState | null> => (await readRun(run, store))?.state ?? null;

/** A run that is looked for, for whoever would take it up or go by it. One that is there and cannot be read is no missing one. */
export type FoundRun =
  | { readonly is: "none" }
  /** The plan is null where no file is there. Nothing is gone on with in a closed run, so there it is null also where it cannot be read. */
  | { readonly is: "read"; readonly run: RunState; readonly plan: WrittenDocument | null }
  /** Its record cannot be read, or the plan of it that is open. */
  | { readonly is: "not-read"; readonly reading: ReadingOfRun };

/** The run of this name. */
export async function runNamed(run: RunName, store: Store): Promise<FoundRun> {
  const begun = await tried(valueAt(runBegun, { run }, store, failsOnUnread));
  if (!begun.ok) return { is: "not-read", reading: { run, record: "not-read", plan: "not-read" } };
  return begun.value === null ? { is: "none" } : foundBegun(run, begun.value, store);
}

/**
 * The run that was begun for a plan, whichever session directs it. The plan is named by its resolved path. A run whose beginning cannot
 * be read is found for no plan, and `runsOf` tells of it: whoever begins one for a plan that has none asks there first.
 */
export async function runOfPlan(plan: string, store: Store): Promise<FoundRun> {
  const begun = await valuesOf(await idsKept(runBegun.place, store), (run) => valueAt(runBegun, { run }, store, () => {}));
  const [run, one] = [...begun].find(([, { plan: own }]) => holds(own, plan)) ?? [];
  return run === undefined || one === undefined ? { is: "none" } : foundBegun(run, one, store);
}

async function foundBegun(run: RunName, begun: RunBegun, store: Store): Promise<FoundRun> {
  const [kept, file] = await Promise.all([tried(readBegun(run, begun, store)), readBytes(begun.plan)]);
  const plan = readWrittenDocument(file);
  if (kept.ok && (plan.ok || kept.value.state.closed !== null)) return { is: "read", run: kept.value.state, plan: plan.ok && plan.value.found ? plan.value.value : null };
  return { is: "not-read", reading: { run, record: kept.ok ? "read" : "not-read", plan: !plan.ok ? "not-read" : plan.value.found ? "read" : "absent" } };
}

export interface RunsOfProject {
  /** Closed ones too, in the order of their names. */
  readonly runs: readonly SeenRun[];
  /** One sentence for each that could not be read whole, or one that says why none could be listed. Whether such a run is open is not known. */
  readonly unread: readonly string[];
}
/** A run that was left damaged holds up none of the others: it is told of, and the rest are given. */
export async function runsOf(store: Store): Promise<RunsOfProject> {
  const names = await tried(idsKept(runBegun.place, store));
  if (!names.ok) return { runs: [], unread: [names.error] };
  const all = await Promise.all(names.value.map((run) => tried(readRun(run, store))));
  return {
    runs: all.flatMap((one) => (one.ok && one.value !== null ? [{ ...one.value.state, lastEntryAt: one.value.lastEntryAt }] : [])),
    unread: all.flatMap((one) => (one.ok ? [] : [one.error])),
  };
}

/**
 * The open run a call is made in, and null where there is none. It throws where that is not known. An agent's is the one it was started
 * for. An agent that no entry names a run for is held to the run its session directs: what it does would otherwise be judged by nobody.
 */
export async function openRunOfCall({ session, plan }: Pick<SessionState, "session" | "plan">, entry: Pick<AgentEntry, "run"> | null, store: Store): Promise<RunState | null> {
  const open = async (run: RunName): Promise<RunState | null> => { const state = await runOf(run, store); return state?.closed === null ? state : null; };
  if (entry !== null && entry.run !== null) return open(entry.run);
  const { runs, unread } = await runsOf(store);
  const own = runOfCall({ by: "session", session, last: plan?.run ?? null, runs });
  if (own.found === "several") throw new Error(`the session directs more than one open run: ${own.runs.join(", ")}`);
  if (own.found === "none" && unread[0] !== undefined) throw new Error(`whether the session directs a run is not known: ${unread[0]}`);
  return own.found === "one" ? open(own.run) : null;
}

/** Adds an entry that nobody overrode to the run's record for a session, by the tool call that led to it where there is one. */
export const addToRun = (run: RunName, session: SessionId, entry: RunEntry["entry"], working: Working, call: ToolCallId | null = null): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(runRecord, { run }, { ...by, session, call, override: null, entry }));
