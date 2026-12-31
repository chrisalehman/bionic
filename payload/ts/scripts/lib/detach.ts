// payload/scripts/lib/detach.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function detach_able(st: State): StatusOnly {
  return unwritten("detach_able");
}

export function detach_scrub_names(st: State, arg1: string): Prints {
  return unwritten("detach_scrub_names");
}

export function detach_start(st: State, log: string, ...args: string[]): SetsStatus<"DETACH_PID"> {
  return unwritten("detach_start");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
