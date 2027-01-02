// Which run a call belongs to, and what a session is told of the project's open runs. A run is found from what the records name and from
// nothing else: never from the folder a session works in, and never by which record is the newest.
import type { RunName, SessionId } from "../../core/ids.ts";
import { byBytes } from "../../core/text/order.ts";
import { DAY, secondsOf } from "../../core/time.ts";
import type { Step } from "../plan/types.ts";
import type { CallBy, DirectedRun, RunOfCall, RunsSeen, SeenRun } from "./types.ts";

/** Of several runs none is chosen. They are listed by their names, so that their order says nothing of them. */
function oneOf(runs: readonly RunName[]): RunOfCall {
  const [first, ...others] = runs;
  if (first === undefined) return { found: "none" };
  return others.length === 0 ? { found: "one", run: first } : { found: "several", runs: runs.toSorted(byBytes) };
}

/** The open ones among the runs of a project, whoever directs them. */
export const openAmong = (runs: readonly Pick<DirectedRun, "run" | "closed">[]): readonly RunName[] => runs.filter(({ closed }) => closed === null).map(({ run }) => run);
/** The open runs a session directs. It is one at most, but where the records say otherwise that is seen and not hidden. */
export const openRunsOf = (session: SessionId, runs: readonly DirectedRun[]): readonly RunName[] =>
  openAmong(runs.filter(({ orchestrator }) => orchestrator === session));

/**
 * The call of an agent that has an entry is never given its session's run: the session may have taken up another since the agent began. A
 * session whose run is closed keeps it until it takes up another, so that it is not handed a run somebody else directs.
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

/** What a session is told of the open run it directs. The step is of that run, and null where the run could not be read. */
export interface OwnRun {
  readonly session: SessionId;
  readonly runs: readonly DirectedRun[];
  readonly step: Step | null;
}
type OwnTold = { readonly directs: "one"; readonly run: string; readonly step: Step | "not-known" } | { readonly directs: "several"; readonly runs: readonly string[] };
/** Null where it directs no open run. Then, and only then, it is told of the project's open runs. */
export function ownRunTold({ session, runs, step }: OwnRun): OwnTold | null {
  const own = oneOf(openRunsOf(session, runs));
  if (own.found === "none") return null;
  return own.found === "one" ? { directs: "one", run: own.run, step: step ?? "not-known" } : { directs: "several", runs: own.runs };
}

/** How many runs are named to a session, so that the list stays one a person reads through. */
const MOST_NAMED = 8;
/** A run in which nothing was recorded for longer is only counted. */
const QUIET_AFTER = 7 * DAY;

function latestFirst(a: SeenRun, b: SeenRun): number {
  const later = secondsOf(b.lastEntryAt) - secondsOf(a.lastEntryAt);
  return later === 0 ? byBytes(a.run, b.run) : later;
}

type Told = { readonly active: boolean; readonly open: number; readonly named: readonly string[]; readonly held: readonly string[] };
/** What a session that directs no open run is told. Null where it directs one, and where none is open. */
export function openRunsTold({ session, active, runs, living, now }: RunsSeen): Told | null {
  const open = runs.filter(({ closed }) => closed === null);
  if (open.length === 0 || openRunsOf(session, runs).length > 0) return null;
  const named = open
    .filter(({ lastEntryAt }) => open.length === 1 || secondsOf(now) - secondsOf(lastEntryAt) <= QUIET_AFTER)
    .toSorted(latestFirst)
    .slice(0, MOST_NAMED);
  const held = named.filter(({ orchestrator }) => orchestrator !== null && living.has(orchestrator));
  return { active, open: open.length, named: named.map(({ run }) => run), held: held.map(({ run }) => run) };
}
