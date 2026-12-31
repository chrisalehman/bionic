// payload/scripts/reader.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Later, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
