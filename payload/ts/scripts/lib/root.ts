// payload/scripts/lib/root.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _bionic_root_phys(st: State, p: string): StatusOnly {
  return unwritten("_bionic_root_phys");
}

export function _bionic_root_abs(st: State, p: string): Prints {
  return unwritten("_bionic_root_abs");
}

export function path_normal(st: State, arg1: string): Sets<"PATH_NORMAL"> {
  return unwritten("path_normal");
}

export function _bionic_root_is_home_or_above(st: State, path: string, home: string): StatusOnly {
  return unwritten("_bionic_root_is_home_or_above");
}

export function _bionic_root_start(st: State, cwd: string): Sets<"_BIONIC_ROOT_START"> {
  return unwritten("_bionic_root_start");
}

export function _bionic_root_report(st: State, arg1: string): PrintsSets<"_BIONIC_ROOT_ANSWER"> {
  return unwritten("_bionic_root_report");
}

export function project_root_candidates(st: State, arg1: string): Prints {
  return unwritten("project_root_candidates");
}

export function project_root(st: State, arg1 = ""): Prints {
  return unwritten("project_root");
}

export function project_root_or_refuse(st: State, arg1: string): PrintsStatus<0 | 2> {
  return unwritten("project_root_or_refuse");
}

export function git_common_dir(st: State, arg1: string): PrintsStatus {
  return unwritten("git_common_dir");
}

export function git_common_dir_and(st: State, dir: string, path_option: string): SetsStatus<"BIONIC_GIT_ALSO" | "BIONIC_GIT_COMMON"> {
  return unwritten("git_common_dir_and");
}

export function git_hold(st: State, arg1: string): SetsStatus<"_BIONIC_GIT_HELD"> {
  return unwritten("git_hold");
}

export function git_tree_lease(st: State, dir: string, root = ""): SetsStatus<"BIONIC_LEASE_MAIN" | "BIONIC_LEASE_TOP"> {
  return unwritten("git_tree_lease");
}

export function git_linked_dir(st: State, arg1: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("git_linked_dir");
}

export function is_repo(st: State, dir: string): StatusOnly<number> {
  return unwritten("is_repo");
}

export function docs_heads(st: State): Prints {
  return unwritten("docs_heads");
}

export function docs_path(st: State, root: string, path: string): PrintsStatus {
  return unwritten("docs_path");
}

export function audit_path(st: State, basename: string): PrintsStatus {
  return unwritten("audit_path");
}

export function log_finding(st: State, arg1: string, arg2: string): Acts {
  return unwritten("log_finding");
}

export function answers_path(st: State, arg1: string): PrintsStatus {
  return unwritten("answers_path");
}

export function log_answer(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("log_answer");
}

export function bionic_new(st: State, prefix: string, dir = ""): SetsStatus<"BIONIC_NEW"> {
  return unwritten("bionic_new");
}

export function bionic_id(st: State): SetsStatus<"BIONIC_ID"> {
  return unwritten("bionic_id");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
