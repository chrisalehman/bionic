// payload/scripts/lib/keys.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function keys_state_ok(st: State, state: string): StatusOnly {
  return unwritten("keys_state_ok");
}

export function keys_at(st: State, log: string): SetsStatus<"_KEYS_FILE"> {
  return unwritten("keys_at");
}

export function keys_read(st: State, file: string): SetsStatus<"KEYS_STATE" | "KEYS_STEP" | "_KEYS_SEEN"> {
  return unwritten("keys_read");
}

export function keys_split(st: State, arg1: string): SetsStatus<"KEYS_STATE" | "KEYS_STEP"> {
  return unwritten("keys_split");
}

export function keys_write(st: State, step: string, state: string): StatusOnly {
  return unwritten("keys_write");
}

export function keys_lock(st: State): StatusOnly {
  return unwritten("keys_lock");
}

export function keys_unlock(st: State): Acts {
  return unwritten("keys_unlock");
}

export function keys_mend(st: State, step: string, state: string): SetsStatus<"_KEYS_SEEN"> {
  return unwritten("keys_mend");
}

export function keys_apply(st: State, lines_put: string): StatusOnly {
  return unwritten("keys_apply");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
