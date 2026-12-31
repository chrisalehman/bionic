// payload/scripts/lib/env.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function env_default(st: State, key: string): PrintsStatus {
  return unwritten("env_default");
}

export function _env_valid_key(st: State, key: string): StatusOnly {
  return unwritten("_env_valid_key");
}

export function env_get(st: State, key: string): PrintsStatus {
  return unwritten("env_get");
}

export function env_set(st: State, key: string, value: string): StatusOnly {
  return unwritten("env_set");
}

export function env_unset(st: State, key = ""): StatusOnly {
  return unwritten("env_unset");
}

export function env_live(st: State, key: string): PrintsStatus {
  return unwritten("env_live");
}

export function rc_file(st: State): PrintsStatus {
  return unwritten("rc_file");
}

export function rc_default(st: State, item: string): PrintsStatus {
  return unwritten("rc_default");
}

export function rc_earlier(st: State, item: string, n: string): PrintsStatus {
  return unwritten("rc_earlier");
}

export function rc_state(st: State, item: string): PrintsStatus {
  return unwritten("rc_state");
}

export function rc_block_range(st: State): Prints {
  return unwritten("rc_block_range");
}

export function rc_removable(st: State, item: string): StatusOnly {
  return unwritten("rc_removable");
}

export function rc_set(st: State, item: string): StatusOnly<0 | 1 | 2 | 3 | 4 | 5> {
  return unwritten("rc_set");
}

export function rc_unset(st: State, item = ""): StatusOnly<0 | 1 | 2 | 3 | 4 | 5> {
  return unwritten("rc_unset");
}

export function principles_file(st: State): Prints {
  return unwritten("principles_file");
}

export function principles_text_file(st: State): Prints {
  return unwritten("principles_text_file");
}

export function principles_text(st: State): PrintsStatus<0 | 1 | 2> {
  return unwritten("principles_text");
}

export function principles_where(st: State): Prints {
  return unwritten("principles_where");
}

export function principles_state(st: State): Prints {
  return unwritten("principles_state");
}

export function principles_diff(st: State): PrintsStatus {
  return unwritten("principles_diff");
}

export function principles_set(st: State): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("principles_set");
}

export function principles_unset_deletes(st: State): StatusOnly {
  return unwritten("principles_unset_deletes");
}

export function principles_unset(st: State): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("principles_unset");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
