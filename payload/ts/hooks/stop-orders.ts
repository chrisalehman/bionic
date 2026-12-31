// hooks/stop-orders.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function say(st: State, arg1: string): Prints {
  return unwritten("say");
}

export function die(st: State, arg1: string): Acts {
  return unwritten("die");
}

/** Can end the program with 2. */
export function usage(st: State, arg1: string): Ends {
  return unwritten("usage");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function stopped_row_of(st: State, name: string): SetsStatus<"_SR_ID" | "_SR_PLAN"> {
  return unwritten("stopped_row_of");
}

export function stopped_row_back(st: State, name: string): PrintsStatus {
  return unwritten("stopped_row_back");
}

export function own_transcript(st: State): PrintsStatus {
  return unwritten("own_transcript");
}

/** Can end the program with 2. */
export function orders_open(st: State): Sets<"_at"> {
  return unwritten("orders_open");
}

export function fold_roster(st: State): Sets<"ROSTER_NAMES" | "ROSTER_ROWS"> {
  return unwritten("fold_roster");
}

export function roster_row_for(st: State, want: string): Prints {
  return unwritten("roster_row_for");
}

export function stop_address(st: State, row: string, name: string): Prints {
  return unwritten("stop_address");
}

export function read_panel(st: State): Sets<"_live_ok"> {
  return unwritten("read_panel");
}

export function stop_recorded(st: State, name: string): StatusOnly {
  return unwritten("stop_recorded");
}

export function stopped_verdict(st: State, name: string): Sets<"_detail" | "_line" | "_state"> {
  return unwritten("stopped_verdict");
}

export function _is_live(st: State, name: string): StatusOnly<number> {
  return unwritten("_is_live");
}

export function order_spellings(st: State, target: string): Prints {
  return unwritten("order_spellings");
}

export function _mark_of(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_mark_of");
}

export function _land_row_tree(st: State, name: string, verdict_state: string): Sets<"_landed" | "_tbr" | "_tree"> {
  return unwritten("_land_row_tree");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
