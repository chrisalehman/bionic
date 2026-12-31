// payload/scripts/lib/jit.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _jit_fix_line(st: State, name: string): Prints {
  return unwritten("_jit_fix_line");
}

export function jit_check(st: State, name = ""): PrintsStatus {
  return unwritten("jit_check");
}

/** Reads standard input. */
export function jit_offer(st: State & Voice, name = "", route = "", capability = "", degrade = ""): StatusOnly {
  return unwritten("jit_offer");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
