// payload/scripts/lib/prose.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function prose_list(st: State, tree: string): Prints {
  return unwritten("prose_list");
}

export function _prose_home(st: State, h: string, top: string, tree: string): Prints {
  return unwritten("_prose_home");
}

export function prose_path(st: State, p: string, rest: string): StatusOnly {
  return unwritten("prose_path");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
