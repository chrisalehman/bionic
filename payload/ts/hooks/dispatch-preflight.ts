// hooks/dispatch-preflight.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _jq(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_jq");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1: string): Ends {
  return unwritten("loader_fail_closed");
}

export function dp_stops(st: State): PrintsStatus {
  return unwritten("dp_stops");
}

export function dp_message(st: State): Acts {
  return unwritten("dp_message");
}

/** Can end the program with 0, 2. */
export function dp_deadline_hit(st: State & Voice): Ends {
  return unwritten("dp_deadline_hit");
}

export function dp_deadline_stop(st: State): Acts {
  return unwritten("dp_deadline_stop");
}

export function attested(st: State): StatusOnly {
  return unwritten("attested");
}

/** Can end the program with 0, 2. */
export function dp_probe(st: State & Voice): Sets<"PROBE_OUT" | "PROBE_SCRIPT" | "PROBE_ST"> {
  return unwritten("dp_probe");
}

export function dp_clean(st: State, value: string, max_chars: string): Prints {
  return unwritten("dp_clean");
}

export function is_agent_context(st: State): StatusOnly {
  return unwritten("is_agent_context");
}

export function _rf_key(st: State, key: string): PrintsSets<"_v"> {
  return unwritten("_rf_key");
}

export function dp_rendered_twins(st: State, arg1: string, files: string, root: string): Prints {
  return unwritten("dp_rendered_twins");
}

export function add_absent(st: State, arg1: string): Sets<"ABSENT"> {
  return unwritten("add_absent");
}

export function dp_row_reader(st: State): Sets<"DP_BOUND_REC" | "DP_BOUND_ROW" | "DP_NAME_AMBIG_SAY" | "DP_NAME_ROW" | "DP_NAME_ROWS"> {
  return unwritten("dp_row_reader");
}

export function dp_tree_of(st: State, t: string): PrintsStatus {
  return unwritten("dp_tree_of");
}

export function dp_live_writer(st: State): PrintsSets<"DP_BOUND_TREE" | "DP_LIVE_SID" | "DP_LIVE_WRITER"> {
  return unwritten("dp_live_writer");
}

export function warn(st: State, arg1: string): Acts {
  return unwritten("warn");
}

export function prune_stale_rosters(st: State): Acts {
  return unwritten("prune_stale_rosters");
}

export function resolve_in_repo(st: State, p: string): Prints {
  return unwritten("resolve_in_repo");
}

export function dp_prototype_confine(st: State): Acts {
  return unwritten("dp_prototype_confine");
}

export function dp_tell_admitted(st: State): Prints {
  return unwritten("dp_tell_admitted");
}

export function owning_row_for(st: State, deliverable_path: string): Prints {
  return unwritten("owning_row_for");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
