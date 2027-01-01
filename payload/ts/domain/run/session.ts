// Which run a call belongs to, and what a session is told of the project's open runs. A run is found from what the records name and from
// nothing else: never from the folder a session works in, and never by which record is the newest.
import type { RunName, SessionId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import { DAY, secondsOf } from "../../core/time.ts";
import type { CallBy, DirectedRun, OpenRun, OpenRunsSeen, RunOfCall } from "./types.ts";

/** Of several runs none is chosen. They are listed by their names, so that their order says nothing of them. */
function oneOf(runs: readonly RunName[]): RunOfCall {
  const [first, ...others] = runs;
  if (first === undefined) return { found: "none" };
  return others.length === 0 ? { found: "one", run: first } : { found: "several", runs: runs.toSorted(byBytes) };
}

/** The open runs a session directs. It is one at most, but where the records say otherwise that is seen and not hidden. */
export const openRunsOf = (session: SessionId, runs: readonly DirectedRun[]): readonly RunName[] =>
  runs.filter(({ orchestrator, closed }) => orchestrator === session && closed === null).map(({ run }) => run);

/**
 * An agent's call is never given its session's run: the session may have taken up another since the agent began. A session whose run is
 * closed keeps it until it takes up another, so that it is not handed a run somebody else directs.
 */
export function runOfCall(call: CallBy): RunOfCall {
  if (call.by === "agent") return oneOf(call.entryRun === null ? [] : [call.entryRun]);
  const { session, last, runs } = call;
  const open = openRunsOf(session, runs);
  if (open.length > 0) return oneOf(open);
  return oneOf(runs.filter(({ run, orchestrator }) => orchestrator === session && run === last).map(({ run }) => run));
}

/** What a tool that only reads is asked about. */
export interface Reading {
  /** The run it was given. Null where it was given none. */
  readonly named: RunName | null;
  /** The caller's own. */
  readonly own: RunOfCall;
  /** The open runs of the project. */
  readonly open: readonly RunName[];
}
export function runOfReading({ named, own, open }: Reading): RunOfCall {
  if (named !== null) return { found: "one", run: named };
  return own.found === "none" ? oneOf(open) : own;
}

/** How many runs are named to a session, so that the list stays one a person reads through. */
const MOST_NAMED = 8;
/** A run in which nothing was recorded for longer is only counted. */
const QUIET_AFTER = 7 * DAY;

function latestFirst(a: OpenRun, b: OpenRun): number {
  const later = secondsOf(b.lastEntryAt) - secondsOf(a.lastEntryAt);
  return later === 0 ? byBytes(a.run, b.run) : later;
}

type Told = { readonly active: boolean; readonly open: number; readonly named: readonly string[]; readonly held: readonly string[] };
/** What a session that directs no open run is told. Null where it directs one, and where none is open. */
export function openRunsTold({ session, active, runs, living, now }: OpenRunsSeen): Told | null {
  if (runs.length === 0 || runs.some(({ orchestrator }) => orchestrator === session)) return null;
  const named = runs
    .filter(({ lastEntryAt }) => runs.length === 1 || secondsOf(now) - secondsOf(lastEntryAt) <= QUIET_AFTER)
    .toSorted(latestFirst)
    .slice(0, MOST_NAMED);
  const held = named.filter(({ orchestrator }) => orchestrator !== null && living.has(orchestrator));
  return { active, open: runs.length, named: named.map(({ run }) => run), held: held.map(({ run }) => run) };
}
