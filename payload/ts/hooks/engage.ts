// hooks/engage.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Ends, Later, Prints, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _jq(st: State, arg1: string): Prints {
  return unwritten("_jq");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function _engage_word(st: State, text: string): Prints {
  return unwritten("_engage_word");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
