// payload/scripts/lib/log.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function log_append(st: State, ev: string, given: { readonly LOG_AT?: string; readonly RUN_LOG?: string } = {}, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("log_append");
}

export function _log_put(st: State, ...args: string[]): StatusOnly<number> {
  return unwritten("_log_put");
}

export function _log_put_line(st: State, arg1: string, arg2: string): StatusOnly<number> {
  return unwritten("_log_put_line");
}

export function _log_copy_place(st: State, log: string): SetsStatus<"_LC_COPY" | "_LC_HOME" | "_LC_LOG"> {
  return unwritten("_log_copy_place");
}

export function log_copy_take(st: State, plan: string, log: string): StatusOnly {
  return unwritten("log_copy_take");
}

export function _log_copy_record(st: State, plan: string): StatusOnly {
  return unwritten("_log_copy_record");
}

export function log_home(st: State, plan: string): PrintsStatus {
  return unwritten("log_home");
}

export function log_publish(st: State, plan: string): StatusOnly {
  return unwritten("log_publish");
}

export function log_file(st: State, log: string): SetsStatus<"LOG_STALE" | "_LOG_FILE", 0 | 1 | 3> {
  return unwritten("log_file");
}

export function _log_stale(st: State, log: string, copy: string): SetsStatus<"LOG_STALE"> {
  return unwritten("_log_stale");
}

export function _log_taken(st: State, arg1: string): StatusOnly<number> {
  return unwritten("_log_taken");
}

export function log_moved_say(st: State, plan: string): PrintsStatus {
  return unwritten("log_moved_say");
}

export function _log_copy_put(st: State, copy: string, line: string): StatusOnly<number> {
  return unwritten("_log_copy_put");
}

export function _log_bytes(st: State, arg1: string): Sets<"_LB"> {
  return unwritten("_log_bytes");
}

export function log_newer(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("log_newer");
}

export function log_count_bytes(st: State, arg1: string, arg2: string): Acts {
  return unwritten("log_count_bytes");
}

export function log_copy_of(st: State, plan: string): SetsStatus<"LOG_COPY_LOG" | "LOG_COPY_REC", 0 | 1 | 2> {
  return unwritten("log_copy_of");
}

export function log_copy_drop(st: State, plan: string): SetsStatus<"LOG_COPY_REC", number> {
  return unwritten("log_copy_drop");
}

export function _log_moved(st: State): Acts {
  return unwritten("_log_moved");
}

export function _log_plan(st: State, log: string): SetsStatus<"_LOG_PLAN"> {
  return unwritten("_log_plan");
}

export function _log_reader(st: State): StatusOnly {
  return unwritten("_log_reader");
}

export function _log_open(st: State, plan: string): StatusOnly {
  return unwritten("_log_open");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
