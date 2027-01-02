// What the store holds of a run, gathered for whoever handles an event or a tool call, and the one way an entry is added to
// it. It reads the files; what the entries add up to is the domain's to say.
import { consult } from "../core/consult.ts";
import type { RunName, SessionId, ToolCallId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Timestamp } from "../core/time.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { callHasAnOpenRun, namedRunIsOfTheProject, type ReadingOfRun, runCanBeRead } from "../domain/run/rules.ts";
import { openAmong, runOfCall } from "../domain/run/session.ts";
import { type RunFacts, stateOf } from "../domain/run/state.ts";
import type { RunState, SeenRun } from "../domain/run/types.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { replyUse } from "../formats/claims/reply-use.ts";
import { type RunBegun, runBegun } from "../formats/claims/run-begun.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readBytes } from "../system/files.ts";
import { holds } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { Working } from "./apply.ts";
import { byThisCore, type Called, openedIn, type ToolAnswer } from "./caller.ts";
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
  const facts = await factsOf(run, begun, store);
  return { state: stateOf(facts), lastEntryAt: facts.entries.at(-1)?.at ?? begun.at };
}
/** All that is kept of a run that was begun. Its state is worked out from this and nothing else. */
export async function factsOf(run: RunName, begun: RunBegun, store: Store): Promise<RunFacts> {
  const entries = await recordAt(runRecord, { run }, store, failsOnUnread);
  const replies = entriesOfKind(entries, "reply-awaited").map(({ reply }) => reply);
  return { run, begun, entries, replyUses: await valuesOf(replies, (reply) => valueAt(replyUse, { run, reply }, store, failsOnUnread)) };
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

/** The run a call of a tool that only reads is about, which may be closed. Where it is none that can be told of, what the tool answers. */
export async function runAskedAbout({ caller: { run }, store }: Pick<Called, "caller" | "store">): Promise<Result<Extract<FoundRun, { readonly is: "read" }>, ToolAnswer>> {
  const found = run === null ? null : await runNamed(run, store);
  if (found?.is === "read") return succeeded(found);
  if (found?.is === "not-read") return failed({ did: false, says: consult([runCanBeRead] as const, found.reading, [], "never") });
  const { runs, unread } = await runsOf(store);
  const open = openAmong(runs);
  // One that was there as the event before the call looked, and is gone.
  if (run !== null) return failed({ did: false, says: consult([namedRunIsOfTheProject] as const, { named: run, isOfProject: false, open }, [], "never") });
  return failed({ did: false, says: [{ message: "run-not-named", facts: { open } }, ...toldOfUnread(unread)] });
}

/** An open run that can be gone on with. */
export interface OpenRun {
  readonly run: RunState;
  readonly plan: WrittenDocument;
}
/** What of a run cannot be read. Null for one that can be gone on with, for one that is closed, whose plan nobody reads any more, and where there is none. */
export function whatIsUnread(found: FoundRun): ReadingOfRun | null {
  if (found.is === "not-read") return found.reading;
  return found.is === "read" && found.run.closed === null && found.plan === null ? { run: found.run.run, record: "read", plan: "absent" } : null;
}
/** The open run a tool's call is for, as the event before the call found it and as it stands now. Where there is none to go on with, what the tool answers. */
export async function openRunOf({ caller: { run: of }, store }: Pick<Called, "caller" | "store">): Promise<Result<OpenRun, ToolAnswer>> {
  const found: FoundRun = of === null ? { is: "none" } : await runNamed(of, store);
  const [run, plan] = found.is === "read" ? [found.run, found.plan] : [null, null];
  const unread = whatIsUnread(found);
  const says = unread === null
    ? consult([callHasAnOpenRun] as const, { of: of === null ? { found: "none" } : { found: "one", run: of }, runs: run === null ? [] : [run] }, [], "never")
    : consult([runCanBeRead] as const, unread, [], "never");
  return says.length > 0 || run === null || plan === null ? failed({ did: false, says }) : succeeded({ run, plan });
}

const READ = [runCanBeRead] as const;
/** What a tool answers that needs the plan of a run where that file is gone. */
export const planIsGone = (run: RunName, called: Pick<Called, "opened">): ToolAnswer =>
  ({ did: false, says: consult(READ, { run, record: "read", plan: "absent" }, openedIn(READ, called), "never") });

export interface RunsOfProject {
  /** Closed ones too, in the order of their names. */
  readonly runs: readonly SeenRun[];
  /** One sentence for each that could not be read whole, or one that says why none could be listed. Whether such a run is open is not known. */
  readonly unread: readonly string[];
}
/** What is said of those that could not be read, and nothing where each was. */
export const toldOfUnread = (unread: RunsOfProject["unread"]): readonly DeclaredMessage[] => (unread.length === 0 ? [] : [{ message: "runs-not-read", facts: { runs: unread } }]);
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

/** The run of this name while it is open. Null for one that is closed or not there. It throws where its record cannot be read. */
export async function openRunNamed(run: RunName, store: Store): Promise<RunState | null> {
  const state = await runOf(run, store);
  return state?.closed === null ? state : null;
}
/**
 * The open run a call is made in, and null where there is none. It throws where that is not known. An agent's is the one it was started
 * for. An agent that no entry names a run for is held to the run its session directs: what it does would otherwise be judged by nobody.
 */
export async function openRunOfCall({ session, plan }: Pick<SessionState, "session" | "plan">, entry: Pick<AgentEntry, "run"> | null, store: Store): Promise<RunState | null> {
  if (entry !== null && entry.run !== null) return openRunNamed(entry.run, store);
  const { runs, unread } = await runsOf(store);
  const own = runOfCall({ by: "session", session, last: plan?.run ?? null, runs });
  if (own.found === "several") throw new Error(`the session directs more than one open run: ${own.runs.join(", ")}`);
  if (own.found === "none" && unread[0] !== undefined) throw new Error(`whether the session directs a run is not known: ${unread[0]}`);
  return own.found === "one" ? openRunNamed(own.run, store) : null;
}

/** Adds an entry that nobody overrode to the run's record for a session, by the tool call that led to it where there is one. */
export const addToRun = (run: RunName, session: SessionId, entry: RunEntry["entry"], working: Working, call: ToolCallId | null = null): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(runRecord, { run }, { ...by, session, call, override: null, entry }));
