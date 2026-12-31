// payload/scripts/lib/worktree.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _wt_abs(st: State, dir: string): PrintsStatus {
  return unwritten("_wt_abs");
}

export function _wt_branch_protected(st: State, branch: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_wt_branch_protected");
}

export function worktree_legacy_links(st: State, main_root: string): Prints {
  return unwritten("worktree_legacy_links");
}

export function _wt_drop_legacy_link(st: State, worktree_abs: string): StatusOnly {
  return unwritten("_wt_drop_legacy_link");
}

export function _wt_suite_pids(st: State): Prints {
  return unwritten("_wt_suite_pids");
}

export function _wt_proc_cwds(st: State, ...args: string[]): Prints {
  return unwritten("_wt_proc_cwds");
}

export function _wt_cwd_in_project(st: State, cwd: string, root: string, co = ""): StatusOnly {
  return unwritten("_wt_cwd_in_project");
}

export function _wt_runner_script(st: State, argv_word: string, ...args: string[]): PrintsStatus {
  return unwritten("_wt_runner_script");
}

export function _wt_busy_request(st: State, root: string, co: string): PrintsStatus {
  return unwritten("_wt_busy_request");
}

export function _wt_busy_suite(st: State, root: string, co: string, out: string): PrintsStatus {
  return unwritten("_wt_busy_suite");
}

export function _wt_say(st: State, ...args: string[]): Prints {
  return unwritten("_wt_say");
}

export function _wt_refuse(st: State, ...args: string[]): PrintsStatus<2> {
  return unwritten("_wt_refuse");
}

export function _wt_checkouts(st: State, root: string): PrintsStatus {
  return unwritten("_wt_checkouts");
}

export function worktree_checkout_of(st: State, root: string, branch: string): PrintsStatus<0 | 1 | 2 | 3> {
  return unwritten("worktree_checkout_of");
}

export function _wt_bionic_named(st: State, arg1: string): StatusOnly {
  return unwritten("_wt_bionic_named");
}

export function _wt_bionic_kind(st: State, root: string, rev: string, spelling = ""): Prints {
  return unwritten("_wt_bionic_kind");
}

export function _wt_bionic_beside(st: State, root: string, rev: string, spelling: string): PrintsStatus {
  return unwritten("_wt_bionic_beside");
}

export function _wt_bionic_differs(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("_wt_bionic_differs");
}

export function _wt_bionic_kind_changed(st: State, root: string, arg2: string, arg3: string): PrintsStatus {
  return unwritten("_wt_bionic_kind_changed");
}

export function _wt_bionic_adds(st: State, root: string, onto_head: string, tree_head: string): Prints {
  return unwritten("_wt_bionic_adds");
}

export function _wt_bionic_first_add(st: State, root: string, onto_head: string, tree_head: string): PrintsStatus {
  return unwritten("_wt_bionic_first_add");
}

export function _wt_bionic_added_by(st: State, root: string, onto_head: string, tree_head: string, path: string): PrintsStatus {
  return unwritten("_wt_bionic_added_by");
}

export function _wt_bionic_committed(st: State, root: string, onto_head: string, head: string): PrintsStatus {
  return unwritten("_wt_bionic_committed");
}

export function _wt_cquote(st: State, s: string): Prints {
  return unwritten("_wt_cquote");
}

export function _wt_shquote(st: State, s: string): Prints {
  return unwritten("_wt_shquote");
}

export function _wt_bionic_left_dirty(st: State, tree_abs: string, entry: string): StatusOnly {
  return unwritten("_wt_bionic_left_dirty");
}

export function _wt_refuse_bionic(st: State, tree_abs: string, branch: string, onto: string, arg4: string, spec: string, arg6: string): PrintsStatus<2> {
  return unwritten("_wt_refuse_bionic");
}

export function _wt_land_checks(st: State, target: string, onto: string, plan: string, arg4: string): PrintsSets<"_WT_ABS" | "_WT_BRANCH" | "_WT_ROOT", 0 | 2> {
  return unwritten("_wt_land_checks");
}

export function _wt_check_judge(st: State, repo_dir: string, base: string, head: string): PrintsStatus<number> {
  return unwritten("_wt_check_judge");
}

export function _rb_tags(st: State, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("_rb_tags");
}

export function release_base(st: State, plan: string, co: string, head: string): SetsStatus<"RB_BASE" | "RB_BS" | "RB_FROM" | "RB_IB" | "RB_RELEASE" | "RB_WORD"> {
  return unwritten("release_base");
}

export function worktree_check_run(st: State, root: string, plan: string, judge: string, base: string, head: string, tree: string, branch = "", key = ""): SetsStatus<"WT_CHECK_BEFORE" | "WT_CHECK_CMD" | "WT_CHECK_DIR" | "WT_CHECK_FROM" | "WT_CHECK_JUDGE" | "WT_CHECK_LEFT" | "WT_CHECK_OUT" | "WT_CHECK_RC", 0 | 1 | 2> {
  return unwritten("worktree_check_run");
}

export function _wt_release_check(st: State, root: string, plan: string, onto_head: string, head: string, wt_abs: string, branch: string, onto: string, row: string): PrintsStatus<0 | 2> {
  return unwritten("_wt_release_check");
}

export function worktree_overrun_event(st: State, root: string, plan: string, budget: string, n: string, amount: string, row: string): StatusOnly {
  return unwritten("worktree_overrun_event");
}

export function _wt_overruns(st: State, root: string, plan: string, row: string, within: string, arg5?: string): Prints {
  return unwritten("_wt_overruns");
}

export function _wt_proofs_path(st: State, root: string, plan: string): PrintsStatus {
  return unwritten("_wt_proofs_path");
}

export function _wt_cell_tree(st: State, root: string, cell: string): PrintsStatus {
  return unwritten("_wt_cell_tree");
}

export function _wt_proofs_row(st: State, root: string, plan: string, tree_abs: string): PrintsStatus {
  return unwritten("_wt_proofs_row");
}

export function _wt_proofs_prove(st: State, record_path: string): StatusOnly<number> {
  return unwritten("_wt_proofs_prove");
}

export function _wt_proofs_private(st: State, record_path: string): StatusOnly {
  return unwritten("_wt_proofs_private");
}

export function _wt_proofs_cut(st: State, record_path: string): StatusOnly {
  return unwritten("_wt_proofs_cut");
}

export function _wt_log_put(st: State, arg1: string, ...args: string[]): SetsStatus<"_WT_PROOFS_SAW"> {
  return unwritten("_wt_log_put");
}

export function _wt_proofs_write(st: State, file: string, block: string): SetsStatus<"_WT_PROOFS_SAW"> {
  return unwritten("_wt_proofs_write");
}

export function _wt_debt_write(st: State, arg1: string, id: string, row: string, branch: string, head: string, suite: string, token: string): StatusOnly {
  return unwritten("_wt_debt_write");
}

export function _wt_debt_void(st: State, arg1: string, id: string, branch: string, why: string): StatusOnly {
  return unwritten("_wt_debt_void");
}

export function _wt_proofs_put(st: State, record: string, line: string): StatusOnly {
  return unwritten("_wt_proofs_put");
}

export function _wt_piece_dirt(st: State, tree_abs: string): Prints {
  return unwritten("_wt_piece_dirt");
}

export function _wt_check_left(st: State, target_checkout: string, arg2: string, tree_abs: string): Prints {
  return unwritten("_wt_check_left");
}

export function _wt_dirty_paths(st: State, porcelain_lines: string): Prints {
  return unwritten("_wt_dirty_paths");
}

export function _wt_landing_dir(st: State, arg1: string): Prints {
  return unwritten("_wt_landing_dir");
}

export function _wt_hold_alive(st: State, hold_file: string): StatusOnly {
  return unwritten("_wt_hold_alive");
}

export function landing_tree_take(st: State, root: string): PrintsStatus {
  return unwritten("landing_tree_take");
}

export function landing_tree_point(st: State, t: string, c: string): StatusOnly<number> {
  return unwritten("landing_tree_point");
}

export function landing_tree_code(st: State, root: string, commit: string): PrintsStatus {
  return unwritten("landing_tree_code");
}

export function landing_tree_free(st: State, arg1: string): StatusOnly<number> {
  return unwritten("landing_tree_free");
}

export function _wt_tree_remove(st: State, wt: string, root: string): StatusOnly {
  return unwritten("_wt_tree_remove");
}

export function _wt_hand_remove(st: State, wt: string, root: string, branch: string, onto: string, checkout: string, published: string, arg7: string): PrintsStatus<0 | 2> {
  return unwritten("_wt_hand_remove");
}

export function worktree_remove_landed(st: State, root: string, tree: string, landed_commit: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("worktree_remove_landed");
}

export function _wt_plan_current(st: State, plan: string): PrintsStatus {
  return unwritten("_wt_plan_current");
}

export function _wt_launch_row(st: State, roster: string, key: string, value: string): PrintsStatus {
  return unwritten("_wt_launch_row");
}

export function _wt_field(st: State, ...args: string[]): Prints {
  return unwritten("_wt_field");
}

export function _wt_discharged(st: State, line: string): StatusOnly {
  return unwritten("_wt_discharged");
}

export function _wt_row_discharged(st: State, file: string, row_name: string): StatusOnly {
  return unwritten("_wt_row_discharged");
}

export function worktree_lease_overruns(st: State, main_root: string, file: string): Prints {
  return unwritten("worktree_lease_overruns");
}

export function worktree_for_row(st: State, main_root: string, row_name: string): Prints {
  return unwritten("worktree_for_row");
}

export function _wt_workspaces_file(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("_wt_workspaces_file");
}

export function _wt_workspaces_unlinked(st: State, root: string, file: string): StatusOnly {
  return unwritten("_wt_workspaces_unlinked");
}

export function _wt_workspace_value_bad(st: State, value: string): StatusOnly {
  return unwritten("_wt_workspace_value_bad");
}

export function _wt_workspace_plan(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("_wt_workspace_plan");
}

export function worktree_workspace_refusal(st: State, root: string, sid: string, name: string): PrintsStatus {
  return unwritten("worktree_workspace_refusal");
}

export function worktree_record_workspace(st: State, root: string, sid: string, name: string, path: string, branch: string, base: string): PrintsStatus {
  return unwritten("worktree_record_workspace");
}

export function worktree_mark(st: State, tree: string, name: string): PrintsSets<"BIONIC_NEW", 0 | 1> {
  return unwritten("worktree_mark");
}

export function worktree_marker(st: State, tree: string): PrintsStatus {
  return unwritten("worktree_marker");
}

export function _wt_tree_record_file(st: State, tree: string): PrintsStatus {
  return unwritten("_wt_tree_record_file");
}

export function _wt_row_where(st: State, plan: string, column: string, value: string): PrintsStatus {
  return unwritten("_wt_row_where");
}

export function worktree_record_tree(st: State, root: string, sid: string, name: string, tree: string): PrintsSets<"BIONIC_NEW", 0 | 1> {
  return unwritten("worktree_record_tree");
}

export function worktree_tree_row(st: State, root: string, sid: string, name: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("worktree_tree_row");
}

export function worktree_row_kind(st: State, plan: string, row: string): PrintsStatus {
  return unwritten("worktree_row_kind");
}

export function worktree_tree_event(st: State, root: string, sid: string, name: string, tree: string, branch: string, base_sha: string, row: string, plan = ""): StatusOnly<0 | 1 | 2> {
  return unwritten("worktree_tree_event");
}

export function _wt_tree_rel(st: State, root: string, tree: string): Prints {
  return unwritten("_wt_tree_rel");
}

export function _wt_tree_record_plan(st: State, abs_tree: string): Prints {
  return unwritten("_wt_tree_record_plan");
}

export function worktree_tree_gone(st: State, root: string, sid: string, abs_tree: string, plan: string): StatusOnly {
  return unwritten("worktree_tree_gone");
}

export function worktree_tree_record(st: State, tree: string): PrintsStatus {
  return unwritten("worktree_tree_record");
}

export function worktree_for_agent(st: State, root: string, name: string, ...args: string[]): PrintsStatus {
  return unwritten("worktree_for_agent");
}

export function _wt_unlinked_path(st: State, absolute_path: string): StatusOnly {
  return unwritten("_wt_unlinked_path");
}

export function _wt_listed_trees(st: State, root: string, candidate_paths: string, all: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_wt_listed_trees");
}

export function _wt_workspace_paths(st: State, root: string, sid: string, name: string, all: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_wt_workspace_paths");
}

export function workspace_for_name(st: State, root: string, sid: string, name: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("workspace_for_name");
}

export function workspaces_of_session(st: State, root: string, sid: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("workspaces_of_session");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
