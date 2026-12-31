// hooks/stop-check.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Ends, Later, PrintsStatus, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** Can end the program with 1. */
export function usage(st: State, arg1 = ""): Ends {
  return unwritten("usage");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function own_transcript(st: State): PrintsStatus {
  return unwritten("own_transcript");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
