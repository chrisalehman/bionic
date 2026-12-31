// payload/scripts/readings.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Later, Prints, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function obj(st: State, arg1: string): Prints {
  return unwritten("obj");
}

export function paths(st: State, arg1: string): Prints {
  return unwritten("paths");
}

export function sum(st: State, input: string): Prints {
  return unwritten("sum");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
