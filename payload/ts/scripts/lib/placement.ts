// payload/scripts/lib/placement.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function cmd_place(st: State, arg1: string, arg2: string, arg3 = ""): PrintsStatus<number> {
  return unwritten("cmd_place");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
