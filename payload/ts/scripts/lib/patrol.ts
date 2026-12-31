// payload/scripts/lib/patrol.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _patrol_clean(st: State, value: string, max: string): Prints {
  return unwritten("_patrol_clean");
}

export function patrol_live_sessions(st: State): Prints {
  return unwritten("patrol_live_sessions");
}

export function patrol_state_session_ids(st: State, root: string): Prints {
  return unwritten("patrol_state_session_ids");
}

export function patrol_per_start_files(st: State, root: string): Prints {
  return unwritten("patrol_per_start_files");
}

export function patrol_session_state_files(st: State, root: string, sid: string, arg3?: string): Prints {
  return unwritten("patrol_session_state_files");
}

export function patrol_live_session_ids(st: State): Prints {
  return unwritten("patrol_live_session_ids");
}

export function patrol_dead_sessions(st: State, root: string, ...args: string[]): Prints {
  return unwritten("patrol_dead_sessions");
}

export function patrol_rows_out(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("patrol_rows_out");
}

export function patrol_rows_out_stop(st: State, path: string): Prints {
  return unwritten("patrol_rows_out_stop");
}

export function patrol_rows_orphan(st: State, arg1 = "", arg2 = ""): PrintsStatus<number> {
  return unwritten("patrol_rows_orphan");
}

export function patrol_transcript(st: State, sid: string): PrintsStatus {
  return unwritten("patrol_transcript");
}

export async function _patrol_scan(st: State, t: string, since: string): Later<PrintsStatus<number>> {
  return unwritten("_patrol_scan");
}

export function patrol_interval(st: State, repo: string): Prints {
  return unwritten("patrol_interval");
}

export function patrol_window(st: State, repo: string, sid: string): Prints {
  return unwritten("patrol_window");
}

export function _patrol_mtime(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_patrol_mtime");
}

export function patrol_roster_state(st: State, repo: string, sid: string): Prints {
  return unwritten("patrol_roster_state");
}

export async function patrol_report(st: State): Later<Prints> {
  return unwritten("patrol_report");
}

export function tick_digest_path(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("tick_digest_path");
}

export function tick_digest_field(st: State, digest_file: string, key: string): Prints {
  return unwritten("tick_digest_field");
}

export function _patrol_claim(st: State, ask: (st: State, root: string, sid: string) => PrintsStatus<number>, root: string, sid: string, pid: string, f: string, head: string, ...lines: string[]): PrintsStatus<0 | 1 | 2> {
  return unwritten("_patrol_claim");
}

export function tick_run_path(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("tick_run_path");
}

export function _tick_run_read(st: State, record: string): SetsStatus<"_TR_PID" | "_TR_START"> {
  return unwritten("_tick_run_read");
}

export function tick_running(st: State, root = "", sid = ""): PrintsStatus {
  return unwritten("tick_running");
}

export function tick_run_claim(st: State, root: string, sid: string, pid: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("tick_run_claim");
}

export function tick_run_release(st: State, root: string, sid: string, pid: string): Acts {
  return unwritten("tick_run_release");
}

export function watch_key(st: State, KIND: string, subjects: string, fact: string): Prints {
  return unwritten("watch_key");
}

export function watch_answers_load(st: State, arg1: string): SetsStatus<"WATCH_ANSWERS" | "_WATCH_ANSWERS_OF", number> {
  return unwritten("watch_answers_load");
}

export function watch_answered(st: State, KIND: string, subjects: string, fact: string): SetsStatus<"WATCH_WHY"> {
  return unwritten("watch_answered");
}

export function watch_owe(st: State, list: string, KIND: string, subjects: string, act: string, f = "", held = ""): StatusOnly<0 | 3> {
  return unwritten("watch_owe");
}

export function watch_owed_list(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("watch_owed_list");
}

export function watch_note(st: State, root: string, sid: string, words: string): Acts {
  return unwritten("watch_note");
}

export function watch_notes(st: State, arg1: string, arg2: string): Prints {
  return unwritten("watch_notes");
}

export function watch_wake_line(st: State, owed_list: string, news: string, told = ""): PrintsStatus {
  return unwritten("watch_wake_line");
}

export function watch_record_path(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("watch_record_path");
}

export function _watch_read(st: State, record: string): SetsStatus<"_WR_AT" | "_WR_LOST" | "_WR_OWED" | "_WR_PASS_AT" | "_WR_PASS_IV" | "_WR_PASS_S" | "_WR_PID" | "_WR_SAID" | "_WR_START" | "_WR_STATE" | "_WR_WHY" | "_WR_WOKE"> {
  return unwritten("_watch_read");
}

export function _watch_write(st: State, f: string, tmp_prefix: string, ...args: string[]): StatusOnly {
  return unwritten("_watch_write");
}

export function watch_state(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("watch_state");
}

export function _watch_carry(st: State): Sets<"_WC"> {
  return unwritten("_watch_carry");
}

export function watch_claim(st: State, root: string, sid: string, pid: string): PrintsSets<"_WC" | "_WR_LOST" | "_WR_PASS_AT" | "_WR_PASS_IV" | "_WR_PASS_S", 0 | 1 | 2> {
  return unwritten("watch_claim");
}

export function _watch_holder(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("_watch_holder");
}

export function watch_poke(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("watch_poke");
}

export function watch_holds(st: State, root: string, sid: string, pid: string): StatusOnly {
  return unwritten("watch_holds");
}

export function watch_rest(st: State, root: string, sid: string, pid: string, why: string): SetsStatus<"_WR_LOST" | "_WR_WOKE"> {
  return unwritten("watch_rest");
}

export function watch_join_left(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("watch_join_left");
}

export function watch_mend(st: State, root: string, sid: string): StatusOnly {
  return unwritten("watch_mend");
}

export function watch_wait(st: State, root: string, sid: string, pid: string, arg4: string): SetsStatus<"_WR_WAIT"> {
  return unwritten("watch_wait");
}

export function watch_pass(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string, arg6: string): SetsStatus<"_WR_PASS_AT" | "_WR_PASS_IV" | "_WR_PASS_S"> {
  return unwritten("watch_pass");
}

export function watch_pass_age(st: State, arg1: string, arg2: string): PrintsStatus {
  return unwritten("watch_pass_age");
}

export function watch_fails(st: State, root: string, sid: string, pid: string, arg4 = ""): PrintsSets<"_WR_FAILS", 0 | 1> {
  return unwritten("watch_fails");
}

export function _watch_keep(st: State, root: string, sid: string, pid: string, same = ""): StatusOnly {
  return unwritten("_watch_keep");
}

export function watch_turn_end(st: State, root: string, sid: string, epoch: string): StatusOnly {
  return unwritten("watch_turn_end");
}

export function repeat_gap(st: State, g: string, max: string, n: string): Prints {
  return unwritten("repeat_gap");
}

export function watch_parts(st: State, key: string): Sets<"_WP"> {
  return unwritten("watch_parts");
}

export function watch_owed(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string, arg6 = ""): SetsStatus<"WATCH_LEFT" | "WATCH_TOLD"> {
  return unwritten("watch_owed");
}

export function watch_phone(st: State, OWED_ROOT: string, OWED_SID: string, title: string, body: string): StatusOnly<0 | 1 | 2> {
  return unwritten("watch_phone");
}

export function watch_witness(st: State, root: string, sid: string, pid: string): Prints {
  return unwritten("watch_witness");
}

export function watch_lost(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("watch_lost");
}

export function watch_lost_said(st: State, root: string, sid: string, pid: string): StatusOnly {
  return unwritten("watch_lost_said");
}

export function _watch_set(st: State, record: string, sid: string, key: string, value: string): StatusOnly {
  return unwritten("_watch_set");
}

export function restart_used(st: State, plan: string, ...args: string[]): Prints {
  return unwritten("restart_used");
}

export function _restart_roles(st: State, plan: string): Prints {
  return unwritten("_restart_roles");
}

export function restart_read(st: State, root: string, sid: string): SetsStatus<"RESTART_AGENTS" | "RESTART_AT" | "RESTART_FILES" | "RESTART_STATE" | "RESTART_TOLD"> {
  return unwritten("restart_read");
}

export function restart_write(st: State, root: string, sid: string, held = "", agents = "", files = "", told = ""): StatusOnly {
  return unwritten("restart_write");
}

export function restart_changed(st: State, arg1: string): Prints {
  return unwritten("restart_changed");
}

export function restart_sheet_line(st: State, root: string, sid: string): Prints {
  return unwritten("restart_sheet_line");
}

export function watch_relay_dir(st: State, cli_pid: string): PrintsStatus {
  return unwritten("watch_relay_dir");
}

export function watch_relay_pid(st: State, cli_pid: string): PrintsStatus {
  return unwritten("watch_relay_pid");
}

export function watch_relay_hand(st: State, cli_pid: string, line: string): StatusOnly {
  return unwritten("watch_relay_hand");
}

export async function watch_relay(st: State & Voice, cli_pid: string): Later<SetsStatus<"_WRL_S">> {
  return unwritten("watch_relay");
}

export function watch_verdict(st: State, arg1: string, arg2: string, at: string, tr: string): PrintsStatus {
  return unwritten("watch_verdict");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
