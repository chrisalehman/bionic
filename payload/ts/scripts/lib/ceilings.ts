// payload/scripts/lib/ceilings.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, SetsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function sc_deadline(st: State, key: string): SetsStatus<"SC_S"> {
  return unwritten("sc_deadline");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
