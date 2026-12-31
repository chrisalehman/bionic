// payload/scripts/lib/english.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function english_list(st: State, cap: string, ...args: string[]): Prints {
  return unwritten("english_list");
}

export function english_plural(st: State, n: string, singular: string, plural: string): Prints {
  return unwritten("english_plural");
}

export function english_noun(st: State, n: string, singular: string, plural: string): Prints {
  return unwritten("english_noun");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
