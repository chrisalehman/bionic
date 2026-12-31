// hooks/execution-recorder.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _jq(st: State, arg1: string): Prints {
  return unwritten("_jq");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function roster_sh_load(st: State): Sets<"_ROSTER_SH_LOADED"> {
  return unwritten("roster_sh_load");
}

export function launch_for_agent(st: State, aid: string, last = ""): Prints {
  return unwritten("launch_for_agent");
}

export function start_pushed(st: State, questions: string, on = ""): Prints {
  return unwritten("start_pushed");
}

export function pushed_onto(st: State, placing_row: string): Prints {
  return unwritten("pushed_onto");
}

export function push_string(st: State, input: string, arg1: string, arg2 = ""): PrintsStatus<number> {
  return unwritten("push_string");
}

export function deliver_context(st: State, name: string, arg2: string, arg3: string): PrintsStatus<number> {
  return unwritten("deliver_context");
}

export function name_join_row(st: State, name: string): Prints {
  return unwritten("name_join_row");
}

export function start_clock_path(st: State): PrintsStatus {
  return unwritten("start_clock_path");
}

export function start_clock_sweep(st: State): Acts {
  return unwritten("start_clock_sweep");
}

export function clock_share(st: State, reading: string): StatusOnly {
  return unwritten("clock_share");
}

export function start_clock(st: State): Sets<"START_NOW"> {
  return unwritten("start_clock");
}

export function type_join_candidates(st: State, subagent_type: string): Prints {
  return unwritten("type_join_candidates");
}

export function launch_claim(st: State, tool_use_id: string): Acts {
  return unwritten("launch_claim");
}

export function type_join_pick(st: State, subagent_type: string): Prints {
  return unwritten("type_join_pick");
}

export function unchecked_start_record(st: State, candidate_rows: string): Acts {
  return unwritten("unchecked_start_record");
}

export function scratch_line(st: State): Prints {
  return unwritten("scratch_line");
}

export function start_instructions(st: State): Sets<"START_IN" | "START_IN_Q"> {
  return unwritten("start_instructions");
}

export function deliver_terms(st: State): PrintsSets<"TERMS_DELIVERED", number> {
  return unwritten("deliver_terms");
}

export function deliver_instructions(st: State): PrintsSets<"TERMS_DELIVERED", number> {
  return unwritten("deliver_instructions");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
