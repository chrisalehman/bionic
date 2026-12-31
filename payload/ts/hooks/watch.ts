// hooks/watch.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Ends, Later, Prints, Sets, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

/** Can end the program with 0. */
export function w_rest(st: State, arg1: string): Ends {
  return unwritten("w_rest");
}

export async function w_wait(st: State, arg1: string): Later<Sets<"W_GOT">> {
  return unwritten("w_wait");
}

/** Can end the program with 0, 2. */
export async function w_wake(st: State, line: string, why = ""): Later<Ends> {
  return unwritten("w_wake");
}

export function w_failed(st: State, n: string): Prints {
  return unwritten("w_failed");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
