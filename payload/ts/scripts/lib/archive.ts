// payload/scripts/lib/archive.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _archive_subject(st: State, plan: string): SetsStatus<"_ARCHIVE_PLAN"> {
  return unwritten("_archive_subject");
}

export function _archive_place(st: State): SetsStatus<"_ARCHIVE_BASE" | "_ARCHIVE_ROOT"> {
  return unwritten("_archive_place");
}

export function archive_binding_check(st: State, root: string, plan: string): PrintsStatus {
  return unwritten("archive_binding_check");
}

export function _archive_waves_open(st: State, plans_dir: string, closing_plan: string): PrintsStatus {
  return unwritten("_archive_waves_open");
}

export function _archive_add(st: State, p: string): Sets<"_ARCHIVE_CANDS"> {
  return unwritten("_archive_add");
}

export function _archive_names(st: State, plan: string): Prints {
  return unwritten("_archive_names");
}

export function _archive_named(st: State, closing_plan: string, seed: string): Sets<"_ARCHIVE_NAMED"> {
  return unwritten("_archive_named");
}

export function _archive_holders(st: State, ...args: string[]): Prints {
  return unwritten("_archive_holders");
}

export function _archive_ended(st: State, plan: string): SetsStatus<"_ARCHIVE_STATE"> {
  return unwritten("_archive_ended");
}

export function _archive_mark(st: State, file: string, why: string): PrintsSets<"_ARCHIVE_OUT", 0 | 1> {
  return unwritten("_archive_mark");
}

export function archive_said(st: State, input: string, docs_root: string, move_word: string, stay_word: string): PrintsStatus<number> {
  return unwritten("archive_said");
}

export function archive_list(st: State, plan: string): PrintsSets<"_ARCHIVE_CANDS" | "_ARCHIVE_DROOT" | "_ARCHIVE_OUT" | "_ARCHIVE_TRACKED", 0 | 1> {
  return unwritten("archive_list");
}

export function _archive_said_run(st: State): PrintsStatus<number> {
  return unwritten("_archive_said_run");
}

export function _archive_prune(st: State, d: string): Acts {
  return unwritten("_archive_prune");
}

export function archive_run(st: State, plan: string): PrintsStatus<number> {
  return unwritten("archive_run");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
