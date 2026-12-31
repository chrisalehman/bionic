// payload/scripts/lib/scale.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function scale_cell(st: State, scale: string, col: string): PrintsStatus<number> {
  return unwritten("scale_cell");
}

export function scale_patrol(st: State, plan: string): Prints {
  return unwritten("scale_patrol");
}

export function scale_tier_awk(st: State): Prints {
  return unwritten("scale_tier_awk");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
