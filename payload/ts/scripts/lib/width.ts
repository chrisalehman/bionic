// payload/scripts/lib/width.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, Sets } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _bionic_cols_into(st: State, s: string): Sets<"BIONIC_COLS"> {
  return unwritten("_bionic_cols_into");
}

export function bionic_cols(st: State, string: string): Prints {
  return unwritten("bionic_cols");
}

export function bionic_chars(st: State, arg1: string): Prints {
  return unwritten("bionic_chars");
}

export function _bionic_char_into(st: State, string: string): Sets<"BIONIC_CH" | "BIONIC_REST"> {
  return unwritten("_bionic_char_into");
}

export function bionic_trunc(st: State, s: string, max: string): Prints {
  return unwritten("bionic_trunc");
}

export function bionic_line(st: State, prefix: string, tail: string, keep = ""): Prints {
  return unwritten("bionic_line");
}

export function _bionic_head_cols(st: State, s: string, max: string): Sets<"BIONIC_HEAD" | "BIONIC_TAIL"> {
  return unwritten("_bionic_head_cols");
}

export function bionic_wrap(st: State, s = "", max = ""): Prints {
  return unwritten("bionic_wrap");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
