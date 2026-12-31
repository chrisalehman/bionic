// payload/scripts/one-reader-check.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Later, Prints, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function names_found(st: State, ...args: string[]): Prints {
  return unwritten("names_found");
}

export function names_standing(st: State): Prints {
  return unwritten("names_standing");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
