// payload/scripts/lib/fields.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function line_value(st: State, arg1: string, key: string): Prints {
  return unwritten("line_value");
}

export function line_field_v(st: State, line: string, key: string): PrintsStatus {
  return unwritten("line_field_v");
}

export function line_field(st: State, line: string, key: string): Prints {
  return unwritten("line_field");
}

export function line_field_clean(st: State, value: string, max_chars = ""): PrintsStatus<number> {
  return unwritten("line_field_clean");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
