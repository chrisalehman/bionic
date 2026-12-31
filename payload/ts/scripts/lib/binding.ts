// payload/scripts/lib/binding.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsSets, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _bind_resolve(st: State, p: string): PrintsStatus {
  return unwritten("_bind_resolve");
}

export function bind_delivered(st: State, root: string, want: string): StatusOnly {
  return unwritten("bind_delivered");
}

export function bind_plan(st: State, root: string, sid: string, plan: string, act = ""): SetsStatus<"BIND_DELIVERED" | "BIND_REFUSAL" | "BIND_SESSION", 0 | 1 | 2> {
  return unwritten("bind_plan");
}

export function _bind_record(st: State, root: string, sid: string, plan: string): StatusOnly {
  return unwritten("_bind_record");
}

export function bind_sessions(st: State, plan: string, root = ""): PrintsStatus<number> {
  return unwritten("bind_sessions");
}

export function _bind_session_ids(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_bind_session_ids");
}

export function bind_record_session(st: State, plan: string, sid: string, act: string): SetsStatus<"BIND_SESSION", 0 | 1 | 2 | 3> {
  return unwritten("bind_record_session");
}

export function run_bind_lineage(st: State, plan: string, self: string): PrintsSets<"_RUN_LINEAGE" | "_RUN_LINEAGE_KEY"> {
  return unwritten("run_bind_lineage");
}

export function bind_holders(st: State, root: string, self: string, plan: string): SetsStatus<"BIND_HOLDERS"> {
  return unwritten("bind_holders");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
