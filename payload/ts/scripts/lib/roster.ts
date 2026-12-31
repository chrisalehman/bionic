// payload/scripts/lib/roster.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { Filter, Handed, State } from "../../state.ts";

export function role_is_readonly(st: State, want: string): StatusOnly {
  return unwritten("role_is_readonly");
}

export function roster_writer_names(st: State, input: string | undefined, f: string): Prints {
  return unwritten("roster_writer_names");
}

export function roster_header(st: State): Prints {
  return unwritten("roster_header");
}

export function roster_row(st: State, ...args: string[]): PrintsStatus<0 | 2> {
  return unwritten("roster_row");
}

export function live_ids_of_name(st: State, name: string): Prints {
  return unwritten("live_ids_of_name");
}

export function roster_row_for_id(st: State, f: string, id: string): PrintsStatus<number> {
  return unwritten("roster_row_for_id");
}

export function roster_open_names(st: State, f: string, ledger: string, sid = ""): Prints {
  return unwritten("roster_open_names");
}

export function roster_patrol_orders(st: State, f: string, sid: string): Prints {
  return unwritten("roster_patrol_orders");
}

export function roster_slot_holders(st: State, f: string, ack_ledger: string, sid: string, orders_file: string, stops: string, panel = ""): Prints {
  return unwritten("roster_slot_holders");
}

export function roster_slot_writers(st: State, ...args: string[]): Prints {
  return unwritten("roster_slot_writers");
}

export function roster_open_counts(st: State, input: string): Prints {
  return unwritten("roster_open_counts");
}

export function roster_mark_landed(st: State, f: string, name: string, c: string, at: string): StatusOnly<0 | 1 | 2> {
  return unwritten("roster_mark_landed");
}

export function roster_mark_run(st: State, f: string, name: string, log: string, ...args: string[]): StatusOnly<number> {
  return unwritten("roster_mark_run");
}

export function roster_landed(st: State, f: string, name: string): PrintsStatus<number> {
  return unwritten("roster_landed");
}

export function roster_turn_ends(st: State, f: string): Prints {
  return unwritten("roster_turn_ends");
}

export function roster_sessions_with_name(st: State, dir: string, name: string): Prints {
  return unwritten("roster_sessions_with_name");
}

export function roster_path(st: State, arg1: string, arg2: string): Prints {
  return unwritten("roster_path");
}

export function roster_state_dir(st: State, root: string, who: string): SetsStatus<"STATE_DIR"> {
  return unwritten("roster_state_dir");
}

export function roster_dispatch_event(st: State, r: string, cancel = ""): Acts {
  return unwritten("roster_dispatch_event");
}

export function roster_ack_ledger(st: State, f: string): Prints {
  return unwritten("roster_ack_ledger");
}

export function ruling_pending_flag(st: State, f: string): PrintsStatus {
  return unwritten("ruling_pending_flag");
}

export function ruling_clean(st: State, t: string): Prints {
  return unwritten("ruling_clean");
}

export function opinion_read(st: State, plan: string, sum: string): SetsStatus<"HELD_ANSWER" | "HELD_BUILT" | "HELD_COST" | "HELD_ID" | "HELD_KEPT" | "HELD_REASON" | "HELD_SEARCHED" | "HELD_SECS", 0 | 1 | 2> {
  return unwritten("opinion_read");
}

export async function opinion_held(st: State, plan: string, sum: string, kept: string, ask: Handed, ...args: string[]): Later<SetsStatus<"HELD_ANSWER" | "HELD_BUILT" | "HELD_ID" | "HELD_REASON", 0 | 1 | 2 | 3>> {
  return unwritten("opinion_held");
}

export async function ruling_call(st: State, plan: string, w: string, text: string, ...args: string[]): Later<PrintsStatus<0 | 1 | 2>> {
  return unwritten("ruling_call");
}

export function _call_refused(st: State, arg1: string): Acts {
  return unwritten("_call_refused");
}

export function calls_since(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("calls_since");
}

export function diagnoses(st: State, plan: string): PrintsStatus<number> {
  return unwritten("diagnoses");
}

export function _ruling_ones(st: State, plan: string, program: Filter): PrintsStatus<number> {
  return unwritten("_ruling_ones");
}

export function ruling_grant(st: State, f: string, w: string, ...args: string[]): PrintsStatus {
  return unwritten("ruling_grant");
}

export function ruling_message(st: State, f: string, w: string, text: string): PrintsStatus<0 | 1 | 3> {
  return unwritten("ruling_message");
}

export async function ruling_record(st: State, f: string, w: string, text: string, ...args: string[]): Later<PrintsStatus<0 | 1 | 2 | 3>> {
  return unwritten("ruling_record");
}

export function _ruling_writer(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("_ruling_writer");
}

export function _ruling_raise(st: State, roster: string, writer: string): Acts {
  return unwritten("_ruling_raise");
}

export function _ruling_run(st: State, f: string, writer: string): SetsStatus<"_RULING_PLAN" | "_RULING_ROW"> {
  return unwritten("_ruling_run");
}

export function _ruling_put(st: State, f: string, w: string, arg3: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("_ruling_put");
}

export function _ruling_log(st: State, arg1: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("_ruling_log");
}

export function _ruling_ev(st: State, plan: string, ...args: string[]): SetsStatus<"RUN_LOG", 0 | 1 | 2> {
  return unwritten("_ruling_ev");
}

export function ruling_stamp(st: State, f: string, id: string, w: string, ...args: string[]): StatusOnly {
  return unwritten("ruling_stamp");
}

export function ruling_page_close(st: State, f: string, id: string): Acts {
  return unwritten("ruling_page_close");
}

export function ruling_flag_settle(st: State, roster: string): Acts {
  return unwritten("ruling_flag_settle");
}

export function ruling_fold(st: State, f: string, writer = ""): PrintsStatus<number> {
  return unwritten("ruling_fold");
}

export function ruling_adopt(st: State, from: string, own: string, w: string): StatusOnly {
  return unwritten("ruling_adopt");
}

export function ruling_render(st: State, id: string, text: string): Prints {
  return unwritten("ruling_render");
}

export function ruling_push_claim(st: State, roster: string, id: string, writer: string, call: string): StatusOnly {
  return unwritten("ruling_push_claim");
}

export function ruling_take_unread(st: State, roster: string, writer: string, by: string): Prints {
  return unwritten("ruling_take_unread");
}

export function ruling_unread(st: State, roster: string, writer: string): Prints {
  return unwritten("ruling_unread");
}

export function _ruling_unread(st: State, f: string, w: string, by: string): Prints {
  return unwritten("_ruling_unread");
}

export function ruling_unread_refusal(st: State, writer: string, arg2: string): StatusOnly<0 | 2> {
  return unwritten("ruling_unread_refusal");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
