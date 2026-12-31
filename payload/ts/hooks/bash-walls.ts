// hooks/bash-walls.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Ends, Later, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function bw_read(st: State): Sets<"BW_NOTHING" | "COMMAND"> {
  return unwritten("bw_read");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1: string): Ends {
  return unwritten("loader_fail_closed");
}

/** Can end the program with 0, 2, 3. */
export function bw_body(st: State & Voice): Ends {
  return unwritten("bw_body");
}

export function bw_open_asks(st: State): Sets<"_bw_key" | "_bw_reply" | "_bw_title"> {
  return unwritten("bw_open_asks");
}

export function wall_ruling_unread(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_ruling_unread");
}

export function bw_late_record(st: State): StatusOnly<0 | 1 | 2> {
  return unwritten("bw_late_record");
}

export function bw_hard(st: State): StatusOnly {
  return unwritten("bw_hard");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
