// payload/scripts/lib/shell.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function shell_rc_file(st: State): Prints {
  return unwritten("shell_rc_file");
}

export function bionic_rc_shell(st: State, rc = ""): Prints {
  return unwritten("bionic_rc_shell");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
