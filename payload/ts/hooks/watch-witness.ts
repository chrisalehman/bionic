// hooks/watch-witness.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Later, Prints, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function w_phone(st: State, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("w_phone");
}

export function w_saw(st: State): Prints {
  return unwritten("w_saw");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
