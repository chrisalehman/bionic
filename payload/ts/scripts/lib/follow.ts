// payload/scripts/lib/follow.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _follow_lock(st: State, arg1: string): Prints {
  return unwritten("_follow_lock");
}

export function _follow_words(st: State, arg1: string): Prints {
  return unwritten("_follow_words");
}

export function _follow_command(st: State, root: string, commit: string): SetsStatus<"FOLLOW_CMD" | "FOLLOW_OWN"> {
  return unwritten("_follow_command");
}

export function follow_run_words(st: State, root: string): Prints {
  return unwritten("follow_run_words");
}

export function _follow_name(st: State, arg1: string): Prints {
  return unwritten("_follow_name");
}

export function _follow_unit(st: State, arg1: string, arg2: string): PrintsStatus {
  return unwritten("_follow_unit");
}

export function follow_whole(st: State, arg1: string): StatusOnly {
  return unwritten("follow_whole");
}

export function follow_result(st: State, plan: string, head: string, run_log = ""): PrintsSets<"FOLLOW_GOT" | "FOLLOW_TIMED_AT", 0 | 1 | 2> {
  return unwritten("follow_result");
}

export function _follow_events(st: State, arg1: string, arg2: string, rec = ""): PrintsStatus<number> {
  return unwritten("_follow_events");
}

export function follow_floor(st: State, plan: string, tree: string, suite: string, head: string): SetsStatus<"FOLLOW_BASE" | "FOLLOW_FLOOR", 0 | 1 | 2> {
  return unwritten("follow_floor");
}

export function follow_timed(st: State, arg1: string, arg2: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("follow_timed");
}

export function _follow_proof_at(st: State, plan: string, kind: string, head: string): PrintsSets<"FOLLOW_GOT" | "FOLLOW_TIMED_AT", 0 | 1 | 2> {
  return unwritten("_follow_proof_at");
}

export function _follow_proven_at(st: State, plan: string, root: string, head: string): SetsStatus<"FOLLOW_AT"> {
  return unwritten("_follow_proven_at");
}

export function _follow_timed_owed(st: State, root: string, F: string): StatusOnly<number> {
  return unwritten("_follow_timed_owed");
}

export function follow_timed_said(st: State, plan: string, root: string, head: string): PrintsStatus {
  return unwritten("follow_timed_said");
}

export function follow_hold(st: State, plan: string): SetsStatus<"_FILL_HOLD" | "_FILL_HOLD_PLAN"> {
  return unwritten("follow_hold");
}

export function _follow_hold_read(st: State, arg1: string): SetsStatus<"FOLLOW_BATCH" | "FOLLOW_DUE" | "FOLLOW_ENDED" | "FOLLOW_HOLD" | "FOLLOW_KIND" | "FOLLOW_OPEN" | "FOLLOW_STOOD" | "_FILL_BUILD"> {
  return unwritten("_follow_hold_read");
}

export function _follow_run_lives(st: State, plan: string): StatusOnly {
  return unwritten("_follow_run_lives");
}

export function _follow_stood(st: State, plan: string, root: string): SetsStatus<"FOLLOW_STOOD"> {
  return unwritten("_follow_stood");
}

export function _follow_open(st: State, plan: string): Sets<"FOLLOW_ENDED" | "FOLLOW_OPEN"> {
  return unwritten("_follow_open");
}

export function follow_rows(st: State, plan: string, task = ""): Sets<"FOLLOW_WORK"> {
  return unwritten("follow_rows");
}

export function follow_places(st: State, plan: string): SetsStatus<"FOLLOW_FREE"> {
  return unwritten("follow_places");
}

export function follow_places_said(st: State): Prints {
  return unwritten("follow_places_said");
}

export function follow_hold_said(st: State, arg1: string): Prints {
  return unwritten("follow_hold_said");
}

export function _follow_due(st: State, plan: string, root: string): PrintsSets<"FOLLOW_AT" | "FOLLOW_TIMED_AT", 0 | 1> {
  return unwritten("_follow_due");
}

export function _follow_clear(st: State, plan: string, run_log: string, head: string): SetsStatus<"FOLLOW_BUSY" | "FOLLOW_WAITS"> {
  return unwritten("_follow_clear");
}

export function follow_ensure(st: State, plan: string): SetsStatus<"FOLLOW_BUSY" | "FOLLOW_HEAD" | "FOLLOW_KIND" | "FOLLOW_WAITS"> {
  return unwritten("follow_ensure");
}

export async function follow_run(st: State & Voice, plan: string): Later<SetsStatus<"FOLLOW_RED" | "_FOLLOW_GATE" | "_FOLLOW_HELD" | "_FOLLOW_LT" | "_FOLLOW_RUN", 0 | 1 | 2>> {
  return unwritten("follow_run");
}

export async function _follow_end_run(st: State): Later<Sets<"_FOLLOW_RUN">> {
  return unwritten("_follow_end_run");
}

export async function _follow_drop(st: State): Later<Sets<"_FOLLOW_GATE" | "_FOLLOW_HELD" | "_FOLLOW_LT">> {
  return unwritten("_follow_drop");
}

export async function _follow_one(st: State & Voice, plan: string, rec: string, root: string, h: string, k: string): Later<SetsStatus<"FOLLOW_LOG" | "FOLLOW_RED", 0 | 1 | 2>> {
  return unwritten("_follow_one");
}

export function _follow_red(st: State, log: string, root: string, head: string): Prints {
  return unwritten("_follow_red");
}

export function _follow_alone(st: State, root: string, head: string, file: string): StatusOnly<number> {
  return unwritten("_follow_alone");
}

export function _follow_listed(st: State, root: string, head: string): PrintsStatus<number> {
  return unwritten("_follow_listed");
}

export function _follow_files(st: State, root: string, head: string): PrintsStatus {
  return unwritten("_follow_files");
}

export async function follow_breaks(st: State, plan: string, root: string, h: string, red_units: string, log: string): Later<PrintsStatus> {
  return unwritten("follow_breaks");
}

export function _follow_whole_said(st: State, plan: string, root: string, unit: string, head: string): Prints {
  return unwritten("_follow_whole_said");
}

export function follow_owed(st: State, plan: string, rec = "", debt = ""): PrintsStatus<number> {
  return unwritten("follow_owed");
}

export async function _follow_exec(st: State & Voice, tree: string, whole: string, out: string, note: string, seconds: string, root: string, head: string): Later<SetsStatus<"FOLLOW_RC">> {
  return unwritten("_follow_exec");
}

export async function _follow_ask(st: State): Later<SetsStatus<"_FOLLOW_GATE">> {
  return unwritten("_follow_ask");
}

export function follow_state(st: State, plan: string, root: string, head = ""): Prints {
  return unwritten("follow_state");
}

export function follow_proven(st: State, plan: string, root: string, head: string): Prints {
  return unwritten("follow_proven");
}

export function _follow_queued(st: State, lock: string): StatusOnly {
  return unwritten("_follow_queued");
}

export function _follow_running(st: State, arg1: string, arg2 = ""): Prints {
  return unwritten("_follow_running");
}

export function follow_said(st: State, plan: string, root: string): PrintsStatus {
  return unwritten("follow_said");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
