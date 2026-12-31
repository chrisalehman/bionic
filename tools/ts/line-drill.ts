// tools/line-drill.sh as a module.
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import type { Later, PrintsStatus, Status, Voice } from "../../payload/ts/shapes.ts";
import type { State } from "../../payload/ts/state.ts";

export function g(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("g");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
