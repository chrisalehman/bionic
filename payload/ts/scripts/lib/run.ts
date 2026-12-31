// payload/scripts/lib/run.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function normalize_newlines(st: State, ...args: string[]): Prints {
  return unwritten("normalize_newlines");
}

export function _run_lines(st: State, file: string): Prints {
  return unwritten("_run_lines");
}

export function plan_frontmatter_get(st: State, plan: string, key: string): Prints {
  return unwritten("plan_frontmatter_get");
}

export function plan_header_value(st: State, header: string, key: string): PrintsStatus {
  return unwritten("plan_header_value");
}

export function plan_regression_ok(st: State, arg1: string): StatusOnly {
  return unwritten("plan_regression_ok");
}

export function plan_regression_at(st: State, plan: string): Prints {
  return unwritten("plan_regression_at");
}

export function plan_override_words(st: State, arg1: string): PrintsStatus {
  return unwritten("plan_override_words");
}

export function plan_regression_declared(st: State, plan: string): StatusOnly {
  return unwritten("plan_regression_declared");
}

export function plan_regression_clause(st: State, setting: string, root: string): Prints {
  return unwritten("plan_regression_clause");
}

export function plan_regression(st: State, plan: string): Prints {
  return unwritten("plan_regression");
}

export function budget_line_of(st: State, frontmatter_text: string): Prints {
  return unwritten("budget_line_of");
}

export function plan_budget_line(st: State, plan: string): Prints {
  return unwritten("plan_budget_line");
}

export function budget_field(st: State, budget_line: string, key: string): Prints {
  return unwritten("budget_field");
}

export function budget_cap(st: State, plan: string): Prints {
  return unwritten("budget_cap");
}

export function _run_candidates(st: State, droot: string): Prints {
  return unwritten("_run_candidates");
}

export function _run_page15(st: State, walked_dir: string, droot: string, file: string): StatusOnly {
  return unwritten("_run_page15");
}

export function active_plan(st: State, root: string): PrintsStatus {
  return unwritten("active_plan");
}

export function plan_unreadable(st: State, p: string): PrintsStatus {
  return unwritten("plan_unreadable");
}

export function plan_parked_why(st: State, plan: string): PrintsStatus {
  return unwritten("plan_parked_why");
}

export function run_open(st: State, plan: string): SetsStatus<"KEYS_STATE" | "KEYS_STEP", 0 | 1 | 3> {
  return unwritten("run_open");
}

export function _run_keys(st: State, plan: string): SetsStatus<"_KEYS_FILE"> {
  return unwritten("_run_keys");
}

export function run_open_member(st: State, root: string, want: string): StatusOnly<0 | 1 | 3> {
  return unwritten("run_open_member");
}

export function _run_place(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("_run_place");
}

export function _run_reader(st: State): StatusOnly {
  return unwritten("_run_reader");
}

export function run_step(st: State, plan: string): PrintsStatus<number> {
  return unwritten("run_step");
}

export function active_run(st: State, root: string): PrintsStatus {
  return unwritten("active_run");
}

export function open_runs(st: State, root: string): PrintsStatus {
  return unwritten("open_runs");
}

export function live_runs(st: State, root: string, open_set?: string): PrintsStatus {
  return unwritten("live_runs");
}

export function engaged_marker_path(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("engaged_marker_path");
}

export function engaged_session(st: State, root: string, sid: string): StatusOnly {
  return unwritten("engaged_session");
}

export function session_binding(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("session_binding");
}

export function _run_seal(st: State): StatusOnly {
  return unwritten("_run_seal");
}

export function session_plan(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("session_plan");
}

export function session_run(st: State, root: string, sid: string): PrintsStatus<0 | 1 | 2 | 3> {
  return unwritten("session_run");
}

export function run_unbound_advisory(st: State, plan: string): Prints {
  return unwritten("run_unbound_advisory");
}

export function session_working_branch(st: State, root: string, sid: string): PrintsStatus<0 | 1 | 3 | 4> {
  return unwritten("session_working_branch");
}

export function run_no_branch_why(st: State, plan: string): Prints {
  return unwritten("run_no_branch_why");
}

export function plan_working_branch(st: State, plan: string): Prints {
  return unwritten("plan_working_branch");
}

export function rigor_level(st: State, word: string): PrintsStatus {
  return unwritten("rigor_level");
}

export function rigor_print(st: State, arg1: string): PrintsStatus {
  return unwritten("rigor_print");
}

export function review_cadence_level(st: State, arg1: string): PrintsStatus {
  return unwritten("review_cadence_level");
}

export function fix_policy_bad(st: State, set: string): PrintsStatus {
  return unwritten("fix_policy_bad");
}

export function fix_policy_covers(st: State, set: string, sev: string, reach: string): StatusOnly {
  return unwritten("fix_policy_covers");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
