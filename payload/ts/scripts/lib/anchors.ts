// payload/scripts/lib/anchors.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _anc_files(st: State, root: string, at: string, ere = ""): PrintsStatus<number> {
  return unwritten("_anc_files");
}

export function _anc_cat(st: State, root: string, at: string, path: string): PrintsStatus<number> {
  return unwritten("_anc_cat");
}

export function _anc_has(st: State, root: string, at: string, path: string): StatusOnly<number> {
  return unwritten("_anc_has");
}

export function anchors_extract(st: State, root: string, at: string, suite = ""): PrintsStatus<number> {
  return unwritten("anchors_extract");
}

export function anchors_found(st: State, root: string, at: string, shape: string, file: string, text: string, function_or: string): Prints {
  return unwritten("anchors_found");
}

export function anchors_check(st: State, root: string, at: string): PrintsStatus {
  return unwritten("anchors_check");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
