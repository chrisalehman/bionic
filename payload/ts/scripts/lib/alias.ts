// payload/scripts/lib/alias.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function alias_read(st: State, k: string, v: string): Sets<"ALIAS_TOKEN"> {
  return unwritten("alias_read");
}

export function alias_awk_norm(st: State, k: string, var_: string): Prints {
  return unwritten("alias_awk_norm");
}

export function _alias_gone_row(st: State, k: string, v: string): SetsStatus<"ALIAS_GONE_SAID"> {
  return unwritten("_alias_gone_row");
}

export function alias_gone(st: State, kind: string, value: string): StatusOnly {
  return unwritten("alias_gone");
}

export function alias_gone_text(st: State, k: string, text: string): SetsStatus<"ALIAS_GONE_SAID"> {
  return unwritten("alias_gone_text");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
