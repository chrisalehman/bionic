// hooks/stop.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, PrintsStatus, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _st_jq(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_st_jq");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1: string): Ends {
  return unwritten("loader_fail_closed");
}

export function stop_start_end(st: State): Acts {
  return unwritten("stop_start_end");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
