// tools/strip.sh as a module.
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import type { Ends, Later, PrintsStatus, Status, Voice } from "../../payload/ts/shapes.ts";
import type { State } from "../../payload/ts/state.ts";

/** Can end the program with 2. */
export function st_refuse(st: State, arg1: string): Ends {
  return unwritten("st_refuse");
}

export function st_strip(st: State, input: string, arg1: string): PrintsStatus<number> {
  return unwritten("st_strip");
}

export function st_list(st: State, rev: string, arg2: string): PrintsStatus<number> {
  return unwritten("st_list");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
