// payload/scripts/lib/alive.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function alive_run(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("alive_run");
}

export function alive_read(st: State, ...args: string[]): Sets<"ALIVE_READ"> {
  return unwritten("alive_read");
}

export function alive_seen(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("alive_seen");
}

export function alive_since(st: State, arg1: string): Prints {
  return unwritten("alive_since");
}

export function alive_shim(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("alive_shim");
}

export function _alive_records(st: State): Prints {
  return unwritten("_alive_records");
}

export function _alive_cli(st: State, file: string): SetsStatus<"_A_PID" | "_A_SID" | "_A_START"> {
  return unwritten("_alive_cli");
}

export function _alive_record(st: State, file: string): SetsStatus<"_A_CWD" | "_A_PID" | "_A_START"> {
  return unwritten("_alive_record");
}

export function _alive_find(st: State, sid: string): StatusOnly {
  return unwritten("_alive_find");
}

export function alive_holder(st: State, sid: string): PrintsStatus {
  return unwritten("alive_holder");
}

export function alive_current(st: State, pid: string): PrintsStatus {
  return unwritten("alive_current");
}

export function alive_session(st: State, sid: string): StatusOnly {
  return unwritten("alive_session");
}

export function alive_sessions(st: State): Prints {
  return unwritten("alive_sessions");
}

export function _alive_line(st: State, sid: string): Prints {
  return unwritten("_alive_line");
}

export function alive_note(st: State, sid: string): StatusOnly {
  return unwritten("alive_note");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
