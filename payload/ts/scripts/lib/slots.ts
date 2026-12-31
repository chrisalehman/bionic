// payload/scripts/lib/slots.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _slots_pid_read(st: State, dir: string): Sets<"_SLOTS_PID"> {
  return unwritten("_slots_pid_read");
}

export function _slots_pid_of(st: State, arg1: string): Prints {
  return unwritten("_slots_pid_of");
}

export function _slots_alive(st: State, pid: string): StatusOnly {
  return unwritten("_slots_alive");
}

export function _slots_since(st: State, pid: string): Prints {
  return unwritten("_slots_since");
}

export function _slots_live(st: State, pid: string, start: string): StatusOnly {
  return unwritten("_slots_live");
}

export function _slots_holds(st: State, dir: string, pid: string): StatusOnly {
  return unwritten("_slots_holds");
}

export function _slots_old(st: State, dir: string): StatusOnly {
  return unwritten("_slots_old");
}

export function _slots_state(st: State, dir: string): Prints {
  return unwritten("_slots_state");
}

export function _slots_claim(st: State, place: string, pid: string, what = ""): SetsStatus<"_SLOTS_SINCE" | "_SLOTS_SINCE_PID"> {
  return unwritten("_slots_claim");
}

export function _slots_drop(st: State, store: string, dir: string): Acts {
  return unwritten("_slots_drop");
}

export function _slots_lock_stale(st: State, lock: string, its_pid: string): StatusOnly {
  return unwritten("_slots_lock_stale");
}

export function _slots_steal(st: State, store: string, stale_pid: string): StatusOnly {
  return unwritten("_slots_steal");
}

export function _slots_lock(st: State, store: string): StatusOnly {
  return unwritten("_slots_lock");
}

export function _slots_reap(st: State, store: string, place: string): StatusOnly {
  return unwritten("_slots_reap");
}

export function _slots_take_one(st: State, store: string, place: string, pid: string, what: string): StatusOnly {
  return unwritten("_slots_take_one");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
