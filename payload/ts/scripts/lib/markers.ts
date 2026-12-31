// payload/scripts/lib/markers.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly } from "../../shapes.ts";
import type { Detector, State } from "../../state.ts";

export function _markers_file_mode(st: State, file: string): Prints {
  return unwritten("_markers_file_mode");
}

export function _markers_stage_tmp(st: State, tmp: string): StatusOnly {
  return unwritten("_markers_stage_tmp");
}

export function _markers_publish_tmp(st: State, tmp: string, file: string): StatusOnly<number> {
  return unwritten("_markers_publish_tmp");
}

export function markers_writable(st: State, file: string): StatusOnly {
  return unwritten("markers_writable");
}

export function markers_regular(st: State, file: string): PrintsStatus<0 | 4> {
  return unwritten("markers_regular");
}

export function markers_regular_cell(st: State, arg1: string): Prints {
  return unwritten("markers_regular_cell");
}

export function markers_check(st: State, file: string, start: string, end: string): PrintsStatus<0 | 2> {
  return unwritten("markers_check");
}

export function markers_only(st: State, file: string, start: string, end: string): StatusOnly {
  return unwritten("markers_only");
}

export function _markers_rewrite(st: State, file: string, tmp: string, start: string, end: string, body = ""): StatusOnly<0 | 1 | 2> {
  return unwritten("_markers_rewrite");
}

export function markers_get(st: State, file: string, start: string, end: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("markers_get");
}

export function markers_set(st: State, file: string, start: string, end: string, body: string): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("markers_set");
}

export function markers_replace(st: State, file: string, start: string, end: string, body: string): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("markers_replace");
}

export function bionic_rc_candidates(st: State, file: string, predicate: Detector, ere: string, start = "", end = ""): Prints {
  return unwritten("bionic_rc_candidates");
}

export function markers_strip(st: State, file: string, start: string, end: string): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("markers_strip");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
