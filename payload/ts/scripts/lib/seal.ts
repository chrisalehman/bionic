// payload/scripts/lib/seal.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _seal_canon(st: State, p: string): Prints {
  return unwritten("_seal_canon");
}

export function _seal_place(st: State, plan: string): SetsStatus<"_SEAL_FILE" | "_SEAL_HOME"> {
  return unwritten("_seal_place");
}

export function seal_binding_warm(st: State, root: string): SetsStatus<"_SB_COMMON" | "_SB_SUM"> {
  return unwritten("seal_binding_warm");
}

export function _seal_binding_place(st: State, root: string, sid: string): SetsStatus<"_SB_FILE", 0 | 1 | 64> {
  return unwritten("_seal_binding_place");
}

export function seal_binding_put(st: State, root: string, sid: string, value: string): StatusOnly<0 | 1 | 2 | 64> {
  return unwritten("seal_binding_put");
}

export function seal_binding_get(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("seal_binding_get");
}

export function seal_binding_drop(st: State, root: string, sid: string): StatusOnly<number> {
  return unwritten("seal_binding_drop");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
