// What the store holds of a run, gathered for whoever handles an event or a tool call, and the one way an entry of an event is added to
// it. It reads the files; what the entries add up to is the domain's to say.
import type { RunName, SessionId } from "../core/ids.ts";
import type { Timestamp } from "../core/time.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import { runOfCall } from "../domain/run/session.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { stateOf } from "../domain/run/state.ts";
import type { RunState, SeenRun } from "../domain/run/types.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { replyUse } from "../formats/claims/reply-use.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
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
  if (begun === null) return null;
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

/** The run that was begun for a plan, whichever session directs it. */
export async function runOfPlan(plan: string, store: Store): Promise<RunState | null> {
  const begun = await valuesOf(await idsKept(runBegun.place, store), (run) => valueAt(runBegun, { run }, store, failsOnUnread));
  const [run] = [...begun].find(([, one]) => holds(one.plan, plan)) ?? [];
  return run === undefined ? null : runOf(run, store);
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
  const own = runOfCall({ by: "main-thread", session, last: plan?.run ?? null, runs });
  if (own.found === "several") throw new Error(`the session directs more than one open run: ${own.runs.join(", ")}`);
  if (own.found === "none" && unread[0] !== undefined) throw new Error(`whether the session directs a run is not known: ${unread[0]}`);
  return own.found === "one" ? open(own.run) : null;
}

/** Adds an entry to the run's record for a session, of what no tool call led to and nobody overrode. */
export const addToRun = (run: RunName, session: SessionId, entry: RunEntry["entry"], working: Working): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(runRecord, { run }, { ...by, session, call: null, override: null, entry }));
