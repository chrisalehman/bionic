// payload/scripts/lib/line.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Filter, State } from "../../state.ts";

export function _line_now(st: State): PrintsStatus<number> {
  return unwritten("_line_now");
}

export function _line_me(st: State): Sets<"LINE_ME"> {
  return unwritten("_line_me");
}

export function _line_alive(st: State, pid: string): StatusOnly {
  return unwritten("_line_alive");
}

export function _line_root(st: State, plan: string): PrintsStatus {
  return unwritten("_line_root");
}

export function line_record(st: State, plan: string): PrintsStatus {
  return unwritten("line_record");
}

export function _line_branch(st: State, plan: string): PrintsStatus {
  return unwritten("_line_branch");
}

export function line_head(st: State, plan: string): PrintsStatus<number> {
  return unwritten("line_head");
}

export function line_log(st: State, plan: string): PrintsStatus {
  return unwritten("line_log");
}

export function line_event(st: State, plan: string, ev: string, given: { readonly LOG_AT?: string } = {}, ...args: string[]): StatusOnly {
  return unwritten("line_event");
}

export function line_published_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_published_event");
}

export function line_ready_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_ready_event");
}

export function line_break_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_break_event");
}

export function line_candidate_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_candidate_event");
}

export function _line_clean(st: State, value: string): Sets<"LINE_CLEAN"> {
  return unwritten("_line_clean");
}

export function line_returned_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_returned_event");
}

export function line_verdict_event(st: State, p: string, ...args: string[]): StatusOnly {
  return unwritten("line_verdict_event");
}

export function line_run_event(st: State, log: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("line_run_event");
}

export function line_hand_event(st: State, plan: string, what: string, why: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("line_hand_event");
}

export function line_unjudged(st: State, plan: string, tree: string, acc = ""): Prints {
  return unwritten("line_unjudged");
}

export function line_unjudged_fix(st: State, arg1: string): Prints {
  return unwritten("line_unjudged_fix");
}

export function line_pr_state(st: State, root: string, address: string): PrintsStatus<0 | 2> {
  return unwritten("line_pr_state");
}

export function _line_gh(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("_line_gh");
}

export function line_merge_seen(st: State, plan: string, root: string, ...args: string[]): PrintsStatus<0 | 1 | 2 | 3> {
  return unwritten("line_merge_seen");
}

export function line_merge_facts(st: State, plan: string, root: string, arg3: string): Prints {
  return unwritten("line_merge_facts");
}

export function _line_merge_kept(st: State, facts: string): SetsStatus<"LM_ASK" | "LM_BASE" | "LM_BRANCH" | "LM_COMMIT" | "LM_URL"> {
  return unwritten("_line_merge_kept");
}

export function line_tag_commit(st: State, plan: string, root: string, merge_read: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("line_tag_commit");
}

export function line_release_version(st: State, plan: string): PrintsStatus<number> {
  return unwritten("line_release_version");
}

export function line_tag_merge(st: State, plan: string, root: string, c: string, mode = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("line_tag_merge");
}

export function line_ask_key(st: State, prefix: string, branch: string): Prints {
  return unwritten("line_ask_key");
}

export function line_merge_ask_key(st: State, arg1: string): Prints {
  return unwritten("line_merge_ask_key");
}

export function _line_merge_ask(st: State, plan: string, root: string, mode: string, working_branch: string, open: string, address: string, arg7 = ""): Acts {
  return unwritten("_line_merge_ask");
}

export function line_held(st: State, run_log: string): StatusOnly<0 | 1 | 3> {
  return unwritten("line_held");
}

export function line_untold(st: State, arg1 = ""): PrintsStatus<2> {
  return unwritten("line_untold");
}

export function line_standing_open(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("line_standing_open");
}

export function line_slow_open(st: State, record: string): PrintsStatus<number> {
  return unwritten("line_slow_open");
}

export function line_open_said(st: State, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("line_open_said");
}

export function _line_fold(st: State, record: string): PrintsStatus<number> {
  return unwritten("_line_fold");
}

export function _line_entries(st: State, rec: string, head: string): Prints {
  return unwritten("_line_entries");
}

export function _line_lock_dir(st: State, arg1: string): Prints {
  return unwritten("_line_lock_dir");
}

export function _line_lock_live(st: State, arg1: string): StatusOnly {
  return unwritten("_line_lock_live");
}

export function _line_held_live(st: State, lock_dir: string): StatusOnly {
  return unwritten("_line_held_live");
}

export function _line_count_git(st: State, plan: string, rec: string, root: string, head: string): Acts {
  return unwritten("_line_count_git");
}

export function _line_own(st: State, tree: string): Prints {
  return unwritten("_line_own");
}

export function _line_own_in(st: State, root: string, tree: string, commit: string): StatusOnly {
  return unwritten("_line_own_in");
}

export function line_state(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("line_state");
}

export function line_build(st: State, t: string, base: string, row_commit: string, branch: string, root = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("line_build");
}

export function _line_differ(st: State, arg1: string, ...args: string[]): Prints {
  return unwritten("_line_differ");
}

export function _line_regenerate(st: State, landing_tree: string, root: string, clashing_files: string): PrintsStatus<number> {
  return unwritten("_line_regenerate");
}

export async function _line_lock_take(st: State & Voice, lk: string, row: string): Later<StatusOnly<0 | 75>> {
  return unwritten("_line_lock_take");
}

export function _line_stands(st: State, root: string, cbase: string, head: string, candidate: string): SetsStatus<"LINE_SHARED"> {
  return unwritten("_line_stands");
}

export function _line_shared(st: State, moved_paths: string, change_paths: string): SetsStatus<"LINE_SHARED"> {
  return unwritten("_line_shared");
}

export function _line_restand(st: State, plan: string, rec: string, root: string, lock: string, head: string, row: string, entry: string): PrintsSets<"LINE_CAND", 0 | 2 | 3> {
  return unwritten("_line_restand");
}

export function _line_cause_put(st: State, word: string, arg2 = ""): Sets<"LINE_CAUSE" | "LINE_CAUSE_AT"> {
  return unwritten("_line_cause_put");
}

export function _line_cause_heard(st: State, row: string, arg2: string): Acts {
  return unwritten("_line_cause_heard");
}

export function _line_guard(st: State, plan: string, row: string, root: string, head: string, candidate: string, writer_tree: string, writer_branch: string, onto: string, lock: string): PrintsStatus<0 | 6> {
  return unwritten("_line_guard");
}

export function _line_lock_drop(st: State, arg1: string): Acts {
  return unwritten("_line_lock_drop");
}

export function _line_live_run(st: State, root: string, co: string): PrintsSets<"_G_ROWS", 0 | 1> {
  return unwritten("_line_live_run");
}

export function _line_nested(st: State, root: string, checkout: string): Prints {
  return unwritten("_line_nested");
}

export function _line_moved(st: State, root: string, arg2: string, arg3: string): PrintsStatus {
  return unwritten("_line_moved");
}

export async function _line_pause(st: State, row: string): Later<Acts> {
  return unwritten("_line_pause");
}

export function _line_roster_mark(st: State, plan: string, root: string, row: string, commit: string, at: string): PrintsSets<"LINE_MARKED"> {
  return unwritten("_line_roster_mark");
}

export function _line_release_rows(st: State, plan: string): PrintsStatus {
  return unwritten("_line_release_rows");
}

export function _line_release_row(st: State, plan: string, row: string): StatusOnly {
  return unwritten("_line_release_row");
}

export function _line_cover(st: State, plan: string, row: string, root: string, accepted_head: string, candidate: string): Prints {
  return unwritten("_line_cover");
}

export function _line_release_landed(st: State, plan: string, record: string): PrintsStatus<0 | 2> {
  return unwritten("_line_release_landed");
}

export function _line_numbers(st: State, plan: string, rec: string, root: string, row: string, cand: string): SetsStatus<"LINE_NUMBERS" | "LINE_NUMBERS_SAID"> {
  return unwritten("_line_numbers");
}

export function line_reviews_part(st: State, plan: string): PrintsStatus<number> {
  return unwritten("line_reviews_part");
}

export function line_entry_part(st: State, cl: string, v: string, pf: string, h: string, ...args: string[]): Prints {
  return unwritten("line_entry_part");
}

export function line_reviews_state(st: State, plan: string, root: string, c: string, nm: string, out: string): SetsStatus<"LINE_RV_N" | "LINE_RV_SAID" | "LINE_RV_STATE" | "LINE_RV_VER", number> {
  return unwritten("line_reviews_state");
}

export function line_reviews_checkout(st: State, root: string, branch: string): Prints {
  return unwritten("line_reviews_checkout");
}

export function line_reviews_commit(st: State, root: string, tip: string, f: string, arg4: string): SetsStatus<"LINE_RV_COMMIT" | "LINE_RV_SAID"> {
  return unwritten("line_reviews_commit");
}

export function line_reviews_move(st: State, root: string, branch: string, commit: string, old: string, reflog_words: string): StatusOnly<number> {
  return unwritten("line_reviews_move");
}

export function _line_born_records(st: State, plan: string, row: string): PrintsStatus<number> {
  return unwritten("_line_born_records");
}

export function _line_judged(st: State, plan: string): PrintsStatus {
  return unwritten("_line_judged");
}

export function _line_failing(st: State, arg1: string, records: string): Prints {
  return unwritten("_line_failing");
}

export function line_born_failing(st: State, plan: string, root: string, tree_abs: string): StatusOnly {
  return unwritten("line_born_failing");
}

export function _line_answered_records(st: State, plan: string, row: string): PrintsStatus<number> {
  return unwritten("_line_answered_records");
}

export function _line_landing_moves(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_line_landing_moves");
}

export function _line_born_close(st: State, plan: string, root: string, row: string): StatusOnly<0 | 2> {
  return unwritten("_line_born_close");
}

export function _line_carried_close(st: State, plan: string, root: string, row: string): Acts {
  return unwritten("_line_carried_close");
}

export function _line_site_map(st: State, root: string, path: string, line: string, from_head: string, to_head: string): PrintsStatus<number> {
  return unwritten("_line_site_map");
}

export function _line_review_sites(st: State, plan: string, docs_root: string): PrintsStatus<0 | 2> {
  return unwritten("_line_review_sites");
}

export function _line_same_site(st: State, input: string, root: string, answered_sites: string, moves: string): Prints {
  return unwritten("_line_same_site");
}

export function _line_moves(st: State, plan: string, row: string): PrintsStatus<number> {
  return unwritten("_line_moves");
}

export function line_settle(st: State, plan: string, row: string, com: string, copy: string, at: string): SetsStatus<"LINE_SETTLED_F"> {
  return unwritten("line_settle");
}

export function line_settled(st: State, plan: string, root: string, row: string, com: string): StatusOnly {
  return unwritten("line_settled");
}

export function line_settled_by(st: State, arg1: string, arg2: string, arg3: string): PrintsStatus<number> {
  return unwritten("line_settled_by");
}

export function _line_judge(st: State, plan: string, rec: string, root: string, row: string, base: string, candidate: string, writer_tree: string, writer_branch: string, onto: string): PrintsSets<"_LINE_JUDGED" | "_LINE_OVER", 0 | 2> {
  return unwritten("_line_judge");
}

export async function line_publish(st: State & Voice, plan: string, row: string): Later<SetsStatus<"LINE_CHECKOUT" | "LINE_PUBLISHED" | "LINE_PUBLISHED_SUITES", 0 | 2 | 3 | 4 | 5 | 6 | 75>> {
  return unwritten("line_publish");
}

export async function line_withdraw(st: State, plan: string, row: string, ...args: string[]): Later<StatusOnly<0 | 1 | 2 | 3 | 75>> {
  return unwritten("line_withdraw");
}

export function line_landing_writes(st: State, plan: string, row: string, com: string, at: string): SetsStatus<"LINE_SETTLED_F"> {
  return unwritten("line_landing_writes");
}

export function _line_same_file(st: State, path: string, path_: string): StatusOnly {
  return unwritten("_line_same_file");
}

export function line_tree_run(st: State, tree: string, root: string, sid: string): SetsStatus<"LINE_RUN_BY" | "LINE_RUN_ONTO" | "LINE_RUN_PLAN" | "LINE_RUN_WHY"> {
  return unwritten("line_tree_run");
}

export function _line_bound_to(st: State, root: string, sid: string, plan: string): StatusOnly {
  return unwritten("_line_bound_to");
}

export function _line_unwritable(st: State, record: string, branch: string, again = ""): PrintsStatus<2> {
  return unwritten("_line_unwritable");
}

export async function line_land_by_hand(st: State & Voice, target: string, root: string, sid: string, why: string, suites: string, at: string, log: string, person: string, given: { readonly WORKTREE_CONTRACT_PROG?: string } = {}): Later<StatusOnly<0 | 2>> {
  return unwritten("line_land_by_hand");
}

export function _line_hand_by(st: State, root: string, plan: string, person: string): Sets<"LINE_BY" | "LINE_NOTE"> {
  return unwritten("_line_hand_by");
}

export function _line_hand_ready(st: State, plan: string, row: string, commit: string, branch: string, tree: string): StatusOnly {
  return unwritten("_line_hand_ready");
}

export function _line_hand_verdicts(st: State, plan: string, row: string, green_at: string, suites: string, log: string): SetsStatus<"LINE_UNWRITTEN"> {
  return unwritten("_line_hand_verdicts");
}

export async function _line_hand(st: State & Voice, target: string, onto: string, plan: string, sid: string, why: string, suites: string, at: string, vlog: string, person: string): Later<SetsStatus<"LINE_KIND" | "LINE_SID" | "LINE_WHY", 0 | 2>> {
  return unwritten("_line_hand");
}

export function _line_plan_agent(st: State, plan: string, row: string): PrintsStatus {
  return unwritten("_line_plan_agent");
}

export function _line_suites(st: State, list: string): PrintsStatus<number> {
  return unwritten("_line_suites");
}

export function line_cmd_key(st: State, c: string): Prints {
  return unwritten("line_cmd_key");
}

export function _line_gate_key(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_line_gate_key");
}

export function line_row_writer(st: State, roster: string, plan: string, row: string, agent?: string): SetsStatus<"LINE_LAUNCH" | "LINE_NOW" | "LINE_WRITER"> {
  return unwritten("line_row_writer");
}

export function _line_current_row(st: State, roster: string, name: string): PrintsStatus<number> {
  return unwritten("_line_current_row");
}

export function line_ready(st: State, given: { readonly WORKTREE_CONTRACT_PROG?: string } = {}, ...args: string[]): PrintsStatus<0 | 1 | 2> {
  return unwritten("line_ready");
}

export function _line_ready(st: State, target: string, root: string, sid: string, arg4: string, checker: string): PrintsSets<"LINE_DEBT_TOKEN", 0 | 1 | 2> {
  return unwritten("_line_ready");
}

export function _line_goal_verdicts(st: State, plan: string, row: string): PrintsStatus<0 | 2> {
  return unwritten("_line_goal_verdicts");
}

export function _line_verb(st: State, arg1: string): Prints {
  return unwritten("_line_verb");
}

export function _line_start(st: State, arg1: string, arg2: string, arg3: string): StatusOnly {
  return unwritten("_line_start");
}

export function _line_entry_facts(st: State, record: string): PrintsStatus<number> {
  return unwritten("_line_entry_facts");
}

export function _line_take(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("_line_take");
}

/** Can end the program with another program in its place. */
export function _line_one_head(st: State & Voice): Sets<"_LINE_LT"> {
  return unwritten("_line_one_head");
}

export function _line_resumed(st: State): SetsStatus<"_LINE_CARRIED"> {
  return unwritten("_line_resumed");
}

export function line_quick_words(st: State, plan: string): Prints {
  return unwritten("line_quick_words");
}

export function line_landed_on(st: State, plan: string, s: string, c: string): Prints {
  return unwritten("line_landed_on");
}

export function _line_owed(st: State, rec: string, root: string, row: string, commit: string, name: string, on: string, tree = ""): Prints {
  return unwritten("_line_owed");
}

export function _line_close_assumptions(st: State, rec: string, row: string): PrintsStatus {
  return unwritten("_line_close_assumptions");
}

export function _line_record_items(st: State, file: string, heading: string): Prints {
  return unwritten("_line_record_items");
}

export function line_open_places(st: State, plan: string, row: string, rec: string): Prints {
  return unwritten("line_open_places");
}

export function _line_open_words(st: State, row: string, places: string, record: string): Prints {
  return unwritten("_line_open_words");
}

export function line_fix_lacks(st: State, plan: string, row: string, rec: string): Prints {
  return unwritten("line_fix_lacks");
}

export function _line_fix_words(st: State, row: string, lines_lacking: string, record: string): Prints {
  return unwritten("_line_fix_words");
}

export function _line_record_refusal(st: State, plan: string, row: string, record: string): Prints {
  return unwritten("_line_record_refusal");
}

export function _line_close_ack(st: State, root: string, name: string): SetsStatus<"LINE_ACKED"> {
  return unwritten("_line_close_ack");
}

export function _line_growth(st: State, plan: string): Prints {
  return unwritten("_line_growth");
}

export function _line_stops(st: State, arg1: string, arg2: string): Prints {
  return unwritten("_line_stops");
}

export function _line_run(st: State, arg1: string): Prints {
  return unwritten("_line_run");
}

export function _line_lease_open(st: State, row: string): PrintsSets<"_LINE_LEASED", 0 | 2> {
  return unwritten("_line_lease_open");
}

export function _line_carry_end(st: State): Sets<"_LINE_LEASED" | "_LINE_LT"> {
  return unwritten("_line_carry_end");
}

export async function _line_checks(st: State & Voice, plan: string, root: string, row: string, cbase: string, cand: string, again: string): Later<SetsStatus<"_LINE_LT", 0 | 1 | 2>> {
  return unwritten("_line_checks");
}

export async function line_change_asked(st: State, plan: string, root: string, row: string, base: string, candidate: string): Later<PrintsSets<"HELD_ANSWER" | "HELD_REASON" | "LINE_ASKED" | "_LINE_ASKED_AT", 0 | 1>> {
  return unwritten("line_change_asked");
}

export async function _line_change_ask(st: State & Voice, arg1 = "", arg2 = "", arg3 = "", arg4 = ""): Later<StatusOnly<0 | 1 | 2>> {
  return unwritten("_line_change_ask");
}

export async function _line_command(st: State & Voice, plan: string, root: string, row: string, t: string, cbase: string, cand: string): Later<SetsStatus<"LINE_COMMAND_LOG" | "LINE_COMMAND_RC", 0 | 1 | 2>> {
  return unwritten("_line_command");
}

/** Can end the program with 126, another program's code. */
export function _line_command_run(st: State, id = "", t = "", cbase = "", cand = "", log = "", cmd = ""): Ends {
  return unwritten("_line_command_run");
}

export async function _line_command_watch(st: State, pid: string, log: string, from: string, ERE: string): Later<SetsStatus<"LINE_COMMAND_FAIL">> {
  return unwritten("_line_command_watch");
}

export async function line_group_end(st: State, arg1: string): Later<StatusOnly> {
  return unwritten("line_group_end");
}

export function _line_order(st: State, root: string): PrintsStatus {
  return unwritten("_line_order");
}

export function _line_code_mark(st: State, arg1: string, arg2: string): Sets<"_LINE_CODE_AT" | "_LINE_CODE_REF"> {
  return unwritten("_line_code_mark");
}

export function _line_conflict(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string): Prints {
  return unwritten("_line_conflict");
}

export function _line_answer(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string, arg6: string): PrintsSets<"_LINE_HELD", 0 | 1 | 2 | 3 | 4> {
  return unwritten("_line_answer");
}

export function _line_check_log(st: State, arg1: string, arg2: string): Prints {
  return unwritten("_line_check_log");
}

export function _line_check_lock(st: State, arg1: string, arg2: string): Prints {
  return unwritten("_line_check_lock");
}

export function line_check_ensure(st: State, arg1: string, arg2: string, arg3: string, arg4 = ""): StatusOnly {
  return unwritten("line_check_ensure");
}

/** Can end the program with another program in its place. */
export async function line_check(st: State & Voice, plan: string, row: string, arg3: string, given: { readonly WORKTREE_CONTRACT_PROG?: string } = {}): Later<SetsStatus<"LINE_PROBE" | "LINE_RETURN_LOG" | "_LINE_CHECKED" | "_LINE_CHECK_COM" | "_LINE_CHECK_HELD" | "_LINE_CHECK_PLAN" | "_LINE_CHECK_ROW" | "_LINE_CHECK_WHY" | "_LINE_HELD" | "_LINE_JUDGED" | "_LINE_LEASED" | "_LINE_LT" | "_LINE_OVER" | "_LINE_SELF" | "_LINE_WAITED", 0 | 1 | 2 | 3 | 4>> {
  return unwritten("line_check");
}

export function _line_check_entry(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("_line_check_entry");
}

export function _line_check_stopped(st: State, arg1: string, arg2: string, arg3: string): StatusOnly<number> {
  return unwritten("_line_check_stopped");
}

export function _line_check_drop(st: State, arg1 = ""): Sets<"_LINE_CHECK_COM"> {
  return unwritten("_line_check_drop");
}

export function _line_check_state(st: State, arg1: string, arg2: string, ...args: string[]): Acts {
  return unwritten("_line_check_state");
}

/** Can end the program with another program in its place. */
export async function _line_check_carry(st: State & Voice, plan: string, rec: string, root: string, row: string, name: string, tr: string): Later<SetsStatus<"_LINE_CHECK_COM", 0 | 1 | 2 | 3 | 4>> {
  return unwritten("_line_check_carry");
}

export function _line_anchors(st: State, root: string, commit: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_anchors");
}

export function _line_comment_lint(st: State, root: string, base: string, cand: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_comment_lint");
}

export function line_row_landings(st: State, plan: string): PrintsStatus<number> {
  return unwritten("line_row_landings");
}

export function _line_lint_all(st: State, root: string, tree: string, base: string, candidate: string, run_log: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_lint_all");
}

export function _line_sections(st: State, root: string, rev: string): PrintsStatus<number> {
  return unwritten("_line_sections");
}

export function _line_defines(st: State, root: string, rev: string, path: string, function_: string): StatusOnly<number> {
  return unwritten("_line_defines");
}

export function _line_cut_lint(st: State, root: string, base: string, cand: string, run_log: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_cut_lint");
}

export function _line_lints(st: State, root: string, t: string, base: string, cand: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_lints");
}

export function _line_stale(st: State, plan: string, row: string, root: string, base: string, cand: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_stale");
}

export function _line_stale_say(st: State, ...args: string[]): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_stale_say");
}

export function _line_closed(st: State, rec: string, row: string, name: string, plan: string, root: string, tree: string): PrintsStatus {
  return unwritten("_line_closed");
}

export function _line_seen(st: State, rec: string, row: string, candidate: string, suite: string, program: Filter): PrintsStatus<number> {
  return unwritten("_line_seen");
}

export function _line_past(st: State, plan: string, root: string, suite: string, head: string): SetsStatus<"LINE_BASE" | "LINE_FLOOR" | "LINE_FOUND" | "LINE_PAST", number> {
  return unwritten("_line_past");
}

export async function line_break_find(st: State & Voice, plan: string, h: string, log: string, ...args: string[]): Later<SetsStatus<"LINE_FOUND", 0 | 2>> {
  return unwritten("line_break_find");
}

export async function _line_halve(st: State & Voice, plan: string, rec: string, root: string, h: string, log: string, ...args: string[]): Later<SetsStatus<"LINE_HALVED", 0 | 2>> {
  return unwritten("_line_halve");
}

export async function _line_at(st: State & Voice, plan: string, rec: string, c: string, row: string, reds: string, ...args: string[]): Later<SetsStatus<"V", 0 | 1 | 2>> {
  return unwritten("_line_at");
}

export function line_break_said(st: State, break_event: string): Prints {
  return unwritten("line_break_said");
}

export function _line_load_proof(st: State): StatusOnly {
  return unwritten("_line_load_proof");
}

export function _line_head_verdict(st: State, rec: string, head: string, suite: string): PrintsStatus<number> {
  return unwritten("_line_head_verdict");
}

export function _line_fails(st: State, input: string | undefined, log: string, ERE = ""): Prints {
  return unwritten("_line_fails");
}

export function _line_same_red(st: State, arg1 = "", arg2 = ""): Acts {
  return unwritten("_line_same_red");
}

export function _line_declared(st: State, rec: string, row: string, candidate: string): PrintsStatus<number> {
  return unwritten("_line_declared");
}

export function _line_debt_write(st: State, rec: string, row: string, row_commit: string, candidate: string, row_branch: string): PrintsSets<"LINE_DEBT_ID" | "LINE_DEBT_SUITE", 0 | 1> {
  return unwritten("_line_debt_write");
}

export function _line_suite_log(st: State, rec: string, row: string, suite: string, candidate: string): Prints {
  return unwritten("_line_suite_log");
}

export function _line_verdict(st: State, rc: string, log: string, arg3: string, rc_ = ""): Prints {
  return unwritten("_line_verdict");
}

export function _line_ended(st: State, log: string, arg2: string): PrintsStatus<number> {
  return unwritten("_line_ended");
}

export function _line_kill_tree(st: State, victims: string): StatusOnly {
  return unwritten("_line_kill_tree");
}

export async function _line_prove(st: State & Voice, ...args: string[]): Later<Acts> {
  return unwritten("_line_prove");
}

export function _line_prove_start(st: State & Voice, rec: string, row: string, candidate: string, tree: string, suite: string): Sets<"LINE_RES" | "LINE_RP"> {
  return unwritten("_line_prove_start");
}

export function _line_prove_end(st: State, result_file: string, arg2: string, rc: string): Sets<"LINE_ACTUAL" | "LINE_AT" | "LINE_LOG" | "LINE_PROMISED" | "LINE_RC" | "LINE_RESULT" | "LINE_STARTS"> {
  return unwritten("_line_prove_end");
}

export function _line_run_at(st: State, result_file: string, field = ""): Prints {
  return unwritten("_line_run_at");
}

export function _line_req_seconds(st: State, request_id: string, arg2: string): Prints {
  return unwritten("_line_req_seconds");
}

export function _line_admitted_at(st: State, request_id: string): Prints {
  return unwritten("_line_admitted_at");
}

export function _line_landing_key(st: State, root: string, plan: string, row: string): Prints {
  return unwritten("_line_landing_key");
}

export function landing_key(st: State, text: string): Prints {
  return unwritten("landing_key");
}

export function landing_key_ok(st: State, key: string): PrintsStatus {
  return unwritten("landing_key_ok");
}

export function _line_width_ask(st: State, landing_key: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_line_width_ask");
}

export function _line_ask(st: State): SetsStatus<"_LINE_GRANT", 0 | 1 | 2> {
  return unwritten("_line_ask");
}

export function _line_waiting(st: State, row: string, arg2: string, arg3: string): Sets<"_LINE_WAITED"> {
  return unwritten("_line_waiting");
}

export function _line_queue_one(st: State): StatusOnly {
  return unwritten("_line_queue_one");
}

export async function _line_room_one(st: State): Later<SetsStatus<"LINE_LOG" | "LINE_RESULT">> {
  return unwritten("_line_room_one");
}

export function _line_verdict_put(st: State, plan: string, row: string, commit: string, suite: string, result: string, log: string, admitted_epoch = "", promised_s = "", actual_s = "", given: { readonly LINE_PROBE?: string; readonly LINE_WIDTH?: string } = {}): StatusOnly {
  return unwritten("_line_verdict_put");
}

export function _line_suite_path(st: State, arg1: string): Prints {
  return unwritten("_line_suite_path");
}

export function _line_suite_at(st: State, repository: string, commit: string, bare_name: string): PrintsStatus<number> {
  return unwritten("_line_suite_at");
}

export async function _line_runner(st: State & Voice, suite: string, landing_tree: string, log: string, result_file: string, carrier_pid: string, landing_key: string, record: string): Later<Acts> {
  return unwritten("_line_runner");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
