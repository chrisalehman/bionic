// payload/scripts/lib/units.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { Question, State } from "../../state.ts";

export function _units_hold(st: State, kind: string, plan: string, key: string): SetsStatus<"_UNITS_HOLD_FILE" | "_UNITS_HOLD_KEY"> {
  return unwritten("_units_hold");
}

export function _units_held(st: State): SetsStatus<"_UNITS_HELD_OUT" | "_UNITS_HELD_RC"> {
  return unwritten("_units_held");
}

export function _units_keep(st: State, arg1: string, arg2: string): Acts {
  return unwritten("_units_keep");
}

export function _units_sum(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_sum");
}

export function units_plan_hold(st: State, arg1: string): SetsStatus<"_UNITS_HELD_SUM", number> {
  return unwritten("units_plan_hold");
}

export function _units_read(st: State, plan: string, its_sum = ""): PrintsStatus<number> {
  return unwritten("_units_read");
}

export function _units_read_table(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_read_table");
}

export function _units_table(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_table");
}

export function _units_live(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_units_live");
}

export function _units_live_made(st: State): PrintsStatus<number> {
  return unwritten("_units_live_made");
}

export function _units_proofs(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_units_proofs");
}

export function _units_fold(st: State, plan: string): SetsStatus<"_UNITS_FACTS" | "_UNITS_FACTS_FILE" | "_UNITS_FACTS_KEY" | "_UNITS_FACTS_PLAN", 0 | 2> {
  return unwritten("_units_fold");
}

export function _units_facts_at(st: State, arg1: string): SetsStatus<"_PROOF_FACTS_FILE" | "_PROOF_FACTS_TEXT", 0 | 2> {
  return unwritten("_units_facts_at");
}

export function _units_facts_cat(st: State, awk_program = ""): PrintsStatus<number> {
  return unwritten("_units_facts_cat");
}

export function _units_place(st: State, plan = ""): PrintsStatus<0 | 2> {
  return unwritten("_units_place");
}

/** Takes the place of reader_facts while _units_place runs. */
export function _units_place__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_units_place__reader_facts");
}

export function _units_origin(st: State, arg1: string): Prints {
  return unwritten("_units_origin");
}

export function _units_overlay(st: State, arg1: string, arg2: string): Prints {
  return unwritten("_units_overlay");
}

export function units_cancel(st: State, arg1: string, of: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("units_cancel");
}

export function units_dispatch_back(st: State, arg1: string, arg2: string, arg3: string): StatusOnly<0 | 1 | 2> {
  return unwritten("units_dispatch_back");
}

export function units_row_back(st: State, plan: string, row: string): StatusOnly<0 | 2> {
  return unwritten("units_row_back");
}

export function units_record_stands(st: State, plan: string, row: string, Files_cell: string, root: string, docs: string): StatusOnly<0 | 1 | 2> {
  return unwritten("units_record_stands");
}

export function units_born_event(st: State, plan: string, row: string, reason: string, finding: string, promoted: string, point: string, rows: string, by: string, judged: string, ruled: string, sum: string, arg12: string): StatusOnly<0 | 1 | 2> {
  return unwritten("units_born_event");
}

export function units_diagnosis(st: State, plan: string, record: string): SetsStatus<"UNITS_DIAG" | "UNITS_DIAG_AT" | "UNITS_DIAG_BEFORE" | "UNITS_DIAG_Q" | "UNITS_DIAG_REC", 0 | 1 | 2> {
  return unwritten("units_diagnosis");
}

export function units_loop_stop(st: State, plan: string, record: string): SetsStatus<"UNITS_DIAG" | "UNITS_DIAG_AT" | "UNITS_DIAG_BEFORE" | "UNITS_DIAG_Q" | "UNITS_DIAG_REC" | "UNITS_LOOP_CAP" | "UNITS_LOOP_FULL" | "UNITS_LOOP_N" | "UNITS_LOOP_WAIVED", 0 | 1 | 2> {
  return unwritten("units_loop_stop");
}

export function units_full_reads(st: State, plan: string, record: string, from = "", head = ""): SetsStatus<"UNITS_FULL" | "UNITS_FULL_CAP" | "UNITS_FULL_NEW" | "UNITS_FULL_Q", 0 | 2> {
  return unwritten("units_full_reads");
}

export function units_section_sum(st: State, arg1: string, arg2: string): Prints {
  return unwritten("units_section_sum");
}

export function units_section_kept(st: State, plan: string, row: string): SetsStatus<"UNITS_KEPT", 0 | 1 | 2 | 3> {
  return unwritten("units_section_kept");
}

export function units_drop_event(st: State, plan: string, row: string, words: string, unborn: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("units_drop_event");
}

export function _units_born_facts(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_units_born_facts");
}

export function _units_born_derive(st: State, arg1: string, arg2: string, arg3: string): PrintsStatus<number> {
  return unwritten("_units_born_derive");
}

export function _units_born_made(st: State): PrintsStatus<number> {
  return unwritten("_units_born_made");
}

export function units_born_logged(st: State, arg1: string): StatusOnly {
  return unwritten("units_born_logged");
}

export function _units_waits(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_waits");
}

export function _units_held_cmd(st: State): StatusOnly {
  return unwritten("_units_held_cmd");
}

export function _units_once<Rc extends number>(st: State, name: string, plan: string, key: string, made: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 0> {
  return unwritten("_units_once");
}

export function units_memoised<Rc extends number>(st: State, plan: string, made: Question<Rc>, ...args: string[]): PrintsStatus<Rc> {
  return unwritten("units_memoised");
}

export function units_has_column(st: State, plan = "", want = ""): StatusOnly {
  return unwritten("units_has_column");
}

export function units_field_v(st: State, record: string, column: string): PrintsStatus {
  return unwritten("units_field_v");
}

export function units_field(st: State, ...args: string[]): PrintsStatus {
  return unwritten("units_field");
}

export function units_mark(st: State, _um_t: string, name: string): Prints {
  return unwritten("units_mark");
}

export function units_questions(st: State, record: string): PrintsStatus {
  return unwritten("units_questions");
}

export function units_reader(st: State, plan: string, decl: string): SetsStatus<"UNITS_READER" | "UNITS_READER_SAID"> {
  return unwritten("units_reader");
}

export function units_kinds(st: State, arg1 = "", arg2 = ""): Prints {
  return unwritten("units_kinds");
}

export function units_kind_role(st: State, kind: string, task_cell: string, plan: string): Prints {
  return unwritten("units_kind_role");
}

export function units_kind_offer(st: State, arg1: string): Prints {
  return unwritten("units_kind_offer");
}

export function units_reuse_ok(st: State, kind: string, reuse: string): StatusOnly {
  return unwritten("units_reuse_ok");
}

export function _units_kind_word(st: State, arg1: string): Prints {
  return unwritten("_units_kind_word");
}

export function units_orchestrator_rows(st: State, plan: string, kind = ""): PrintsStatus<number> {
  return unwritten("units_orchestrator_rows");
}

export function units_orchestrator_ids(st: State, ...args: string[]): Prints {
  return unwritten("units_orchestrator_ids");
}

export function units_rows(st: State, plan: string): PrintsStatus<number> {
  return unwritten("units_rows");
}

export function units_ready(st: State, plan: string, step: string, roster = "", ack_ledger = "", session_id = ""): PrintsStatus<number> {
  return unwritten("units_ready");
}

export function _units_roster_libs(st: State): StatusOnly {
  return unwritten("_units_roster_libs");
}

export function units_held(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("units_held");
}

export function units_waiting(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("units_waiting");
}

export function units_edges(st: State, plan: string): PrintsStatus<number> {
  return unwritten("units_edges");
}

export function units_split_candidate(st: State, plan: string, chain: string, edges: string): Prints {
  return unwritten("units_split_candidate");
}

export function units_live_range(st: State, plan: string, row_id: string): PrintsStatus<number> {
  return unwritten("units_live_range");
}

export function _units_live_start(st: State, tree: string, last_heads: string): Prints {
  return unwritten("_units_live_start");
}

export function _units_plan_tree(st: State, arg1: string): Prints {
  return unwritten("_units_plan_tree");
}

export function units_live_rows(st: State, plan: string, arg2 = "", arg3 = "", arg4 = "", arg5 = "", arg6 = "", arg7 = "", ...args: string[]): PrintsStatus<number> {
  return unwritten("units_live_rows");
}

export function units_live_held(st: State, plan: string, row_id: string): PrintsStatus<number> {
  return unwritten("units_live_held");
}

export function units_proven(st: State, plan: string, root: string, h = ""): SetsStatus<"UNITS_PROVEN_ST"> {
  return unwritten("units_proven");
}

export function units_state(st: State, plan: string, id: string): PrintsStatus<0 | 2> {
  return unwritten("units_state");
}

export function units_whole_read(st: State, plan: string, row_id: string): StatusOnly {
  return unwritten("units_whole_read");
}

export function units_landings(st: State, plan: string, record: string): PrintsStatus<number> {
  return unwritten("units_landings");
}

export function units_rows_in_range(st: State, input: string | undefined, plan: string, a: string, arg3: string): PrintsStatus<number> {
  return unwritten("units_rows_in_range");
}

export function units_unrecorded(st: State, input: string | undefined, plan: string, record: string): PrintsStatus<number> {
  return unwritten("units_unrecorded");
}

export function units_record_landings(st: State, record: string): PrintsStatus<number> {
  return unwritten("units_record_landings");
}

export function _units_criteria(st: State, arg1: string): Prints {
  return unwritten("_units_criteria");
}

export function _units_landed(st: State, input: string | undefined, mode: string, plan: string, arg3: string, rec: string): PrintsStatus<number> {
  return unwritten("_units_landed");
}

export function units_approval_names(st: State, plan: string, id = ""): PrintsStatus<number> {
  return unwritten("units_approval_names");
}

export function units_order(st: State, plan: string): PrintsStatus<number> {
  return unwritten("units_order");
}

export function units_release_asked(st: State, arg1: string): StatusOnly<number> {
  return unwritten("units_release_asked");
}

export function _units_ext_re(st: State): Prints {
  return unwritten("_units_ext_re");
}

export function _units_proof_awk(st: State): Prints {
  return unwritten("_units_proof_awk");
}

export function _units_sched(st: State, given: { readonly _UNITS_EVIDENCE?: string; readonly _UNITS_QUESTION?: string; readonly _UNITS_READER?: string } = {}, ...args: string[]): PrintsStatus<number> {
  return unwritten("_units_sched");
}

export function _units_sched_on(st: State, mode = "", plan = "", step = ""): PrintsSets<"_UNITS_PLACE", number> {
  return unwritten("_units_sched_on");
}

export function _units_sched_run(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string, arg6: string, arg7: string, arg8: string): StatusOnly<number> {
  return unwritten("_units_sched_run");
}

export function _units_floor_state(st: State, plan: string): Prints {
  return unwritten("_units_floor_state");
}

export function _units_readings_state(st: State, plan: string): Prints {
  return unwritten("_units_readings_state");
}

export function _units_floor_kept(st: State, arg1: string): Prints {
  return unwritten("_units_floor_kept");
}

export function _units_files_awk(st: State): Prints {
  return unwritten("_units_files_awk");
}

export function units_pass_of(st: State, Files_cell: string, path: string): StatusOnly<number> {
  return unwritten("units_pass_of");
}

export function units_changes(st: State, plan: string, id: string): PrintsStatus<number> {
  return unwritten("units_changes");
}

export function units_uses(st: State, repo: string, rev: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("units_uses");
}

export function _units_cell_awk(st: State): Prints {
  return unwritten("_units_cell_awk");
}

export function _units_regno(st: State, arg1: string): Prints {
  return unwritten("_units_regno");
}

export function units_writes_head(st: State, arg1: string): StatusOnly<number> {
  return unwritten("units_writes_head");
}

export function _units_questions_awk(st: State): Prints {
  return unwritten("_units_questions_awk");
}

export function _units_publish_order(st: State, plan: string, rows: string): PrintsStatus<number> {
  return unwritten("_units_publish_order");
}

export function _units_post_awk(st: State): Prints {
  return unwritten("_units_post_awk");
}

export function units_post_readers(st: State, plan: string, origin = ""): PrintsStatus<number> {
  return unwritten("units_post_readers");
}

export function _units_sched_awk(st: State): Prints {
  return unwritten("_units_sched_awk");
}

export function units_columns(st: State, arg1: string): Prints {
  return unwritten("units_columns");
}

export function units_runnable(st: State, plan: string, only = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("units_runnable");
}

/** Takes the place of _units_live while units_runnable runs. */
export function units_runnable___units_live(st: State, plan: string): PrintsStatus<number> {
  return unwritten("units_runnable___units_live");
}

/** Takes the place of _units_held_cmd while units_runnable runs. */
export function units_runnable___units_held_cmd(st: State): StatusOnly {
  return unwritten("units_runnable___units_held_cmd");
}

export function units_runnable_of(st: State, plan: string, text: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("units_runnable_of");
}

export function units_judged(st: State, input: string, rows: string, arg2: string): Prints {
  return unwritten("units_judged");
}

export function units_plan_chain(st: State, plan: string, writer_ceiling: string, rows: string, edges: string): PrintsStatus<number> {
  return unwritten("units_plan_chain");
}

export function units_review_owed(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("units_review_owed");
}

export function units_validate(st: State, plan: string, origin = ""): PrintsStatus {
  return unwritten("units_validate");
}

export function units_findings(st: State, plan: string, rosters: string): PrintsStatus {
  return unwritten("units_findings");
}

export function units_run_rosters(st: State, d: string, plan: string, own: string): Prints {
  return unwritten("units_run_rosters");
}

export function _units_ledger(st: State, mode = "", plan = "", rosters = ""): PrintsStatus {
  return unwritten("_units_ledger");
}

export function _units_statuses(st: State, plan: string): PrintsSets<"_UNITS_HOLD_FILE" | "_UNITS_HOLD_KEY", number> {
  return unwritten("_units_statuses");
}

/** Takes the place of reader_facts while _units_statuses runs. */
export function _units_statuses__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_units_statuses__reader_facts");
}

export function _units_rowkey(st: State): Sets<"_UNITS_ROWKEY"> {
  return unwritten("_units_rowkey");
}

export function _units_files_tokens(st: State, arg1: string): Prints {
  return unwritten("_units_files_tokens");
}

export function units_chain(st: State, input: string, writer_ceiling: string): Prints {
  return unwritten("units_chain");
}

export function units_width(st: State, input: string | undefined, writer_ceiling: string, plan: string): PrintsStatus<number> {
  return unwritten("units_width");
}

export function _units_width_facts(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_units_width_facts");
}

export function _units_width_run(st: State, input: string, name: string, ceiling: string, full: string, classes: string): PrintsStatus<number> {
  return unwritten("_units_width_run");
}

export function units_follows(st: State, plan: string, row: string): PrintsStatus<0 | 1 | 3> {
  return unwritten("units_follows");
}

export function units_returns(st: State, plan: string, cur: string): PrintsStatus<0 | 2 | 3 | 4 | 5> {
  return unwritten("units_returns");
}

export function _units_born_rows(st: State, plan: string, column: string): PrintsStatus<number> {
  return unwritten("_units_born_rows");
}

export function units_fix_policy(st: State, plan: string): PrintsStatus {
  return unwritten("units_fix_policy");
}

export function _units_cell_prose(st: State, prose_list: string, Files_cell: string): StatusOnly {
  return unwritten("_units_cell_prose");
}

export function _units_prose_ids(st: State, plan = "", rows = ""): PrintsStatus<0> {
  return unwritten("_units_prose_ids");
}

export function units_born_findings(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("units_born_findings");
}

export function _units_born_findings_made(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_born_findings_made");
}

export function units_fix_forecast(st: State, arg1: string): PrintsStatus {
  return unwritten("units_fix_forecast");
}

export function units_growth(st: State, plan: string, rows = ""): PrintsStatus<number> {
  return unwritten("units_growth");
}

export function units_growth_said(st: State, input: string): Prints {
  return unwritten("units_growth_said");
}

export function _units_born_firsts(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_units_born_firsts");
}

export function _units_born_firsts_made(st: State): PrintsStatus<number> {
  return unwritten("_units_born_firsts_made");
}

export function units_unborn(st: State, plan: string): PrintsStatus<number> {
  return unwritten("units_unborn");
}

export function _units_unborn_facts_made(st: State): PrintsStatus<number> {
  return unwritten("_units_unborn_facts_made");
}

export function units_unborn_holds(st: State, plan: string, step: string): PrintsStatus<number> {
  return unwritten("units_unborn_holds");
}

export function units_render_units(st: State, arg1: string): Prints {
  return unwritten("units_render_units");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
