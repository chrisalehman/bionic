// payload/scripts/lib/grant.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _grant_clean_root(st: State, p: string): PrintsStatus {
  return unwritten("_grant_clean_root");
}

export function _grant_add(st: State, w: string, path: string): Sets<"GRANT_DELETE_ROOTS" | "GRANT_WRITE_ROOTS"> {
  return unwritten("_grant_add");
}

export function grant_roots(st: State, cls: string, ...args: string[]): SetsStatus<"GRANT_DELETE_ROOTS" | "GRANT_MAIN_ROOT" | "GRANT_WRITE_ROOTS", 0 | 2> {
  return unwritten("grant_roots");
}

export function _grant_inside(st: State, p: string, roots: string): StatusOnly {
  return unwritten("_grant_inside");
}

export function _grant_trim(st: State, arg1: string): Sets<"_GRANT_P"> {
  return unwritten("_grant_trim");
}

export function _grant_beneath(st: State, path: string, roots: string): StatusOnly {
  return unwritten("_grant_beneath");
}

export function _grant_unresolved(st: State, path: string): StatusOnly {
  return unwritten("_grant_unresolved");
}

export function _grant_is_state(st: State, W: string, p: string): StatusOnly {
  return unwritten("_grant_is_state");
}

export function _grant_is_sink(st: State, path: string): StatusOnly {
  return unwritten("_grant_is_sink");
}

export function _grant_shared(st: State, p: string, main: string, bionic: string): StatusOnly {
  return unwritten("_grant_shared");
}

export function _grant_holds_main(st: State, p: string, main: string): StatusOnly {
  return unwritten("_grant_holds_main");
}

export function _grant_list(st: State, roots: string): Prints {
  return unwritten("_grant_list");
}

export function _grant_who(st: State, class_: string): Prints {
  return unwritten("_grant_who");
}

export function _grant_roots_text(st: State, class_: string, write_roots: string, delete_roots: string): Prints {
  return unwritten("_grant_roots_text");
}

export function _grant_category_words(st: State, category: string): Prints {
  return unwritten("_grant_category_words");
}

export function grant_decide(st: State, cls: string, wr_in: string, dr_in: string, effects: string, cat: string, main: string): PrintsStatus<0 | 2> {
  return unwritten("grant_decide");
}

export function _grant_build_stores(st: State): Sets<"_GRANT_CRED_SCREEN"> {
  return unwritten("_grant_build_stores");
}

export function _grant_is_credential(st: State, w: string): StatusOnly {
  return unwritten("_grant_is_credential");
}

export function _grant_reaches_store(st: State, p: string, h: string): StatusOnly {
  return unwritten("_grant_reaches_store");
}

export function _grant_in(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("_grant_in");
}

export function _grant_write(st: State, word: string, writes: string, arg3: string): StatusOnly {
  return unwritten("_grant_write");
}

export function _grant_package(st: State, t: string, ...args: string[]): Sets<"GRANT_PLACE" | "_GRANT_CAT"> {
  return unwritten("_grant_package");
}

export function _grant_gh_words(st: State, ...args: string[]): Sets<"GRANT_GH_SUB"> {
  return unwritten("_grant_gh_words");
}

export function grant_gh_call(st: State, segment_line: string): SetsStatus<"GRANT_GH_SUB" | "GRANT_GH_VERB"> {
  return unwritten("grant_gh_call");
}

export function _grant_gh_reads(st: State, ...args: string[]): StatusOnly {
  return unwritten("_grant_gh_reads");
}

export function _grant_reserved_segment(st: State, line: string): Sets<"GRANT_PLACE" | "_GRANT_CAT" | "_GRANT_READS"> {
  return unwritten("_grant_reserved_segment");
}

export function grant_reserved(st: State, ...args: string[]): Prints {
  return unwritten("grant_reserved");
}

export function grant_host_change(st: State, arg1: string): StatusOnly {
  return unwritten("grant_host_change");
}

export function _grant_reserved(st: State, tool: string, what: string): Prints {
  return unwritten("_grant_reserved");
}

export function grant_reserved_effects(st: State, home: string, arg2: string): Prints {
  return unwritten("grant_reserved_effects");
}

export function _grant_resolve_set(st: State, in_: string): SetsStatus<"_GRANT_RESOLVED"> {
  return unwritten("_grant_resolve_set");
}

export function grant_resolve(st: State, arg1: string): PrintsStatus {
  return unwritten("grant_resolve");
}

export function grant_resolve_lines(st: State, arg1: string): Prints {
  return unwritten("grant_resolve_lines");
}

export function grant_fail_words(st: State, ...args: string[]): Sets<"GRANT_FAIL_MESSAGE" | "GRANT_FAIL_REASON"> {
  return unwritten("grant_fail_words");
}

export function grant_unlogged_words(st: State, arg1: string): Sets<"GRANT_FAIL_MESSAGE" | "GRANT_FAIL_REASON"> {
  return unwritten("grant_unlogged_words");
}

export function grant_deny_words(st: State, arg1: string, rest: string): SetsStatus<"GRANT_DENY_CATEGORY" | "GRANT_DENY_MESSAGE" | "GRANT_DENY_REASON", 0 | 2> {
  return unwritten("grant_deny_words");
}

export function grant_answer_json(st: State, arg1: string, arg2: string): Prints {
  return unwritten("grant_answer_json");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
