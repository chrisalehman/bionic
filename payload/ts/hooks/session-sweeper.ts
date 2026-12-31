// hooks/session-sweeper.sh as a module.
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

export function claims_live(st: State, pat: string): StatusOnly<number> {
  return unwritten("claims_live");
}

export function clean(st: State, value: string): Prints {
  return unwritten("clean");
}

export function abs_path(st: State, path: string): Prints {
  return unwritten("abs_path");
}

export function ledger_write(st: State, line: string): Acts {
  return unwritten("ledger_write");
}

export function ledger_count(st: State, pattern: string): Prints {
  return unwritten("ledger_count");
}

export function read_acked(st: State): Sets<"ACKED_COUNT" | "ACKED_READ"> {
  return unwritten("read_acked");
}

export function ack_stamp_of(st: State, name: string): Prints {
  return unwritten("ack_stamp_of");
}

export function row_acked(st: State, row_name: string): StatusOnly {
  return unwritten("row_acked");
}

export function roster_names(st: State): Prints {
  return unwritten("roster_names");
}

export function landing_conjunct(st: State, raw: string, le: string, liso: string): SetsStatus<"CONJUNCT"> {
  return unwritten("landing_conjunct");
}

export function row_still_live(st: State, claims: string, prog: string, cadence: string, launched: string, roster_row: string): SetsStatus<"LIVE_REASON"> {
  return unwritten("row_still_live");
}

export function row_turn_ended(st: State, arg1: string): SetsStatus<"TURN_ENDS" | "TURN_ENDS_READ"> {
  return unwritten("row_turn_ended");
}

export function transcript_of(st: State, session_id: string): Prints {
  return unwritten("transcript_of");
}

export function transcript_events(st: State, transcript: string): Prints {
  return unwritten("transcript_events");
}

export function read_own_events(st: State): Sets<"EVENTS_OWN" | "EVENTS_OWN_FOUND"> {
  return unwritten("read_own_events");
}

export function read_followups(st: State): Sets<"FOLLOWUP_OPEN"> {
  return unwritten("read_followups");
}

export function verdict_followup(st: State, roster_row: string): Sets<"VERDICT_DETAIL"> {
  return unwritten("verdict_followup");
}

export function row_said(st: State, row: string, le: string, liso: string): SetsStatus<"SAID", 0 | 1 | 2> {
  return unwritten("row_said");
}

export function verdict_row(st: State, row: string): Sets<"VERDICT_CAUSE" | "VERDICT_DETAIL" | "VERDICT_STATE"> {
  return unwritten("verdict_row");
}

export function latest_rows(st: State): Prints {
  return unwritten("latest_rows");
}

export function row_for_name(st: State, _want: string): PrintsStatus {
  return unwritten("row_for_name");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
