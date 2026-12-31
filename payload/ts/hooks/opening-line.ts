// hooks/opening-line.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Later, Prints, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _jq(st: State, arg1: string): Prints {
  return unwritten("_jq");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
