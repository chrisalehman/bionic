// hooks/poker/tick.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Question, State } from "../../state.ts";

export function tick_digest_file(st: State, session_id: string): PrintsStatus {
  return unwritten("tick_digest_file");
}

export function write_tick_digest(st: State, session_id: string, digest: string, since: string, decision: string, duty: string, change: string, live_head: string, plan_current: string, plan_rows: string, facts_state: string, reconcile_cause: string, plan_ids: string): StatusOnly {
  return unwritten("write_tick_digest");
}

export function gate_requests(st: State, gate_file: string, session_id: string, sent_keys: string, standing_askers: string): Prints {
  return unwritten("gate_requests");
}

export function tick_words(st: State, words: (st: State, ...args: string[]) => Prints, ...args: string[]): Prints {
  return unwritten("tick_words");
}

export function space_field(st: State, arg1: string, arg2: string): Prints {
  return unwritten("space_field");
}

export function _sched_plan_current_field(st: State, ...args: string[]): Prints {
  return unwritten("_sched_plan_current_field");
}

export function sched_plan_current(st: State, plan: string): Prints {
  return unwritten("sched_plan_current");
}

export function gate_report(st: State, project_root: string, session_id: string): PrintsSets<"SCHED_GATE_ROOM" | "SCHED_OWED"> {
  return unwritten("gate_report");
}

export function gate_widths(st: State): Prints {
  return unwritten("gate_widths");
}

export function sched_owed(st: State): Prints {
  return unwritten("sched_owed");
}

export function tick_plan_report(st: State): PrintsSets<"SCHED_HOLDS", 0> {
  return unwritten("tick_plan_report");
}

export function tick_ask<Rc extends number>(st: State, question: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 0 | 1 | 2> {
  return unwritten("tick_ask");
}

export function tick_open_asks(st: State, prefix: string): PrintsStatus<number> {
  return unwritten("tick_open_asks");
}

export function tick_owed_approval(st: State, reason: string, printed_line: string): Acts {
  return unwritten("tick_owed_approval");
}

export function tick_owed_goals(st: State, plan: string, landing_record: string): Prints {
  return unwritten("tick_owed_goals");
}

export function tick_release_early(st: State, units_rows_output: string): Prints {
  return unwritten("tick_release_early");
}

export function tick_person_owes(st: State): Prints {
  return unwritten("tick_person_owes");
}

export function tick_wait_report(st: State): PrintsSets<"SCHED_BEHIND" | "SCHED_CHAIN" | "SCHED_WAITING"> {
  return unwritten("tick_wait_report");
}

export function tick_width_report(st: State): PrintsSets<"TICK_ROOM_OWN"> {
  return unwritten("tick_width_report");
}

export function tick_room_last(st: State, plan: string): PrintsStatus<number> {
  return unwritten("tick_room_last");
}

export function tick_width_key(st: State, plan: string, step: string): Prints {
  return unwritten("tick_width_key");
}

export function tick_finding_report(st: State): Prints {
  return unwritten("tick_finding_report");
}

export function tick_holder_state(st: State, arg1: string): Prints {
  return unwritten("tick_holder_state");
}

export function tick_held(st: State, arg1: string, arg2: string): SetsStatus<"TICK_HELD"> {
  return unwritten("tick_held");
}

export function tick_owe(st: State, KIND: string, subjects: string, act: string, line: string, fact = ""): PrintsSets<"TICK_ANSWERED"> {
  return unwritten("tick_owe");
}

export function tick_standing_lines(st: State): Prints {
  return unwritten("tick_standing_lines");
}

export function tick_slow_lines(st: State): Prints {
  return unwritten("tick_slow_lines");
}

export function tick_told(st: State, line = ""): Acts {
  return unwritten("tick_told");
}

export function tick_restart(st: State, root: string, plan: string, agents_working: string): Sets<"TICK_RESTART" | "TICK_RESTART_FILES" | "TICK_RESTART_KEY" | "TICK_RESTART_ROOT"> {
  return unwritten("tick_restart");
}

export function poker_return_new(st: State, plan: string, row: string, at: string): StatusOnly {
  return unwritten("poker_return_new");
}

export function tick_returns(st: State): PrintsSets<"TICK_RETURNS"> {
  return unwritten("tick_returns");
}

export function tick_ready_of(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("tick_ready_of");
}

export function tick_returned_owed(st: State, arg1: string): StatusOnly {
  return unwritten("tick_returned_owed");
}

export function tick_starts_unended(st: State): Prints {
  return unwritten("tick_starts_unended");
}

export function tick_start_acked(st: State, arg1: string): StatusOnly {
  return unwritten("tick_start_acked");
}

export function tick_published_of(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("tick_published_of");
}

export function tick_untold(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("tick_untold");
}

export function tick_row_land(st: State, row: string, writer = ""): SetsStatus<"BS_OUT" | "BS_WHY"> {
  return unwritten("tick_row_land");
}

export function tick_landed(st: State, row: string, words: string): Prints {
  return unwritten("tick_landed");
}

export function tick_unlanded_tree(st: State, id: string, writer: string, Files_cell: string, tree: string): Prints {
  return unwritten("tick_unlanded_tree");
}

export function tick_plan_memoised<Rc extends number>(st: State, made: Question<Rc>, ...args: string[]): PrintsStatus<Rc> {
  return unwritten("tick_plan_memoised");
}

export function tick_check_revive(st: State): PrintsStatus {
  return unwritten("tick_check_revive");
}

export function tick_follow(st: State): PrintsSets<"TICK_WHOLE"> {
  return unwritten("tick_follow");
}

export function tick_breaks(st: State): Prints {
  return unwritten("tick_breaks");
}

export function tick_line_entries(st: State, plan: string): Sets<"TICK_CARRIERS"> {
  return unwritten("tick_line_entries");
}

export function landing_carrier_names(st: State, plan: string): PrintsStatus<number> {
  return unwritten("landing_carrier_names");
}

export function row_live_run(st: State, arg1: string): StatusOnly {
  return unwritten("row_live_run");
}

export function row_at_work(st: State, arg1: string): SetsStatus<"ROW_WORK"> {
  return unwritten("row_at_work");
}

export function tick_turn_ended(st: State, name: string): SetsStatus<"TICK_ENDED" | "TICK_ENDED_READ"> {
  return unwritten("tick_turn_ended");
}

export function tick_unmet_ends(st: State): PrintsSets<"TICK_TR"> {
  return unwritten("tick_unmet_ends");
}

export function tick_stopped_since_start(st: State, live_stops_lines: string): Prints {
  return unwritten("tick_stopped_since_start");
}

export function tick_decision_line(st: State, decision: string, total: string, open: string, rows = "", detail = "", fill = "", arg7 = "", arg8 = ""): Prints {
  return unwritten("tick_decision_line");
}

export function tick_waits_only_on_person(st: State): SetsStatus<"TICK_REST_WHY"> {
  return unwritten("tick_waits_only_on_person");
}

export function tick_late(st: State, event: string, deep = ""): StatusOnly {
  return unwritten("tick_late");
}

export function tick_review_act(st: State, question: string, plan: string, state = ""): Sets<"TICK_ACT" | "TICK_WAIT"> {
  return unwritten("tick_review_act");
}

export function tick_waits(st: State, row: string, words: string): PrintsSets<"TICK_WAITED", 0 | 1> {
  return unwritten("tick_waits");
}

export function tick_review_acts(st: State): Prints {
  return unwritten("tick_review_acts");
}

export function tick_read_held(st: State, question: string): Sets<"TICK_WAIT"> {
  return unwritten("tick_read_held");
}

export function tick_step_written(st: State, plan: string): SetsStatus<"TICK_FAULT" | "TICK_STEP"> {
  return unwritten("tick_step_written");
}

export function tick_stuck_report(st: State): Prints {
  return unwritten("tick_stuck_report");
}

export function tick_orphan_report(st: State): PrintsSets<"TICK_ORPHANS"> {
  return unwritten("tick_orphan_report");
}

export function tick_runs_out(st: State): StatusOnly {
  return unwritten("tick_runs_out");
}

export function tick_drainer_out(st: State): StatusOnly {
  return unwritten("tick_drainer_out");
}

export function tick_run_delivered(st: State): SetsStatus<"TICK_RUN_STATE"> {
  return unwritten("tick_run_delivered");
}

export function tick_run_pr_open(st: State, plan: string): StatusOnly<0 | 1 | 2> {
  return unwritten("tick_run_pr_open");
}

export function tick_pr_watched(st: State): StatusOnly<0 | 1 | 2> {
  return unwritten("tick_pr_watched");
}

export function tick_watch_facts(st: State, f: string): Sets<"_FILL_HOLDS_PLAN"> {
  return unwritten("tick_watch_facts");
}

/** Can end the program with 0, 2, 3, 9, a code worked out as it runs, another program's code. */
export function poker_verb_tick(st: State & Voice): Ends {
  return unwritten("poker_verb_tick");
}

/** Can end the program with a code worked out as it runs. */
export function tick_emit(st: State): Ends {
  return unwritten("tick_emit");
}

export function tick_change_rows(st: State): PrintsStatus<0> {
  return unwritten("tick_change_rows");
}

export function tick_plan_moved(st: State): SetsStatus<"TICK_RECONCILE"> {
  return unwritten("tick_plan_moved");
}

export function tick_grown_entries(st: State): Prints {
  return unwritten("tick_grown_entries");
}

export function tick_conclude(st: State, arg1: string): PrintsSets<"TICK_DECIDED"> {
  return unwritten("tick_conclude");
}

export function tick_band(st: State): Prints {
  return unwritten("tick_band");
}

export function _tick_band(st: State): PrintsSets<"TICK_DECISION", 0> {
  return unwritten("_tick_band");
}

export function tick_on_you_ask(st: State): Sets<"TICK_ONYOU" | "TICK_ONYOU_KEY"> {
  return unwritten("tick_on_you_ask");
}

export function tick_on_you_say(st: State): Prints {
  return unwritten("tick_on_you_say");
}

export function tick_reach_say(st: State): Prints {
  return unwritten("tick_reach_say");
}

export function tick_fill_sentence(st: State): Prints {
  return unwritten("tick_fill_sentence");
}

export function tick_write_orders(st: State): Prints {
  return unwritten("tick_write_orders");
}

export function lt_f(st: State, arg1: string): Prints {
  return unwritten("lt_f");
}

export function tick_gate_close(st: State): Acts {
  return unwritten("tick_gate_close");
}

export function tick_gate_report(st: State): Prints {
  return unwritten("tick_gate_report");
}

export function tick_ruling_close(st: State): Acts {
  return unwritten("tick_ruling_close");
}

export function tick_panel_unseen(st: State, row_name: string): SetsStatus<"TICK_PANEL_AT"> {
  return unwritten("tick_panel_unseen");
}

export function tick_scheduler(st: State): PrintsSets<"SCHED_FILL"> {
  return unwritten("tick_scheduler");
}

export function tick_schedule(st: State): PrintsSets<"LM_CRIT" | "LM_ID" | "LR_ID" | "LR_IN" | "LR_MOVED" | "LR_REC" | "LR_UNK" | "SCHED_CAP" | "SCHED_CURRENT" | "SCHED_CURRENT_RAW" | "SCHED_FILL" | "SCHED_GAP" | "SCHED_IDLE_AT" | "SCHED_IDLE_SLOTS" | "SCHED_IDS" | "SCHED_N" | "SCHED_OFFERED" | "SCHED_ORDER" | "SCHED_RANGE" | "SCHED_READY" | "SCHED_READY_ALL" | "SCHED_READY_W" | "SCHED_RO_READY" | "SCHED_STEP" | "SCHED_WIDTH" | "TASK_ID" | "TICK_ROOM_WAITS", 0> {
  return unwritten("tick_schedule");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_watch_pass(st: State & Voice): Ends {
  return unwritten("poker_verb_watch_pass");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_answer(st: State & Voice): Ends {
  return unwritten("poker_verb_answer");
}

export function watch_look_token(st: State, root: string): SetsStatus<"WL_TOKEN"> {
  return unwritten("watch_look_token");
}

export function watch_look_docs_moved(st: State, docs: string, reference_file: string, own: string): StatusOnly {
  return unwritten("watch_look_docs_moved");
}

export function watch_look_keep(st: State, look: string, stamp: string, token: string, root: string, repo: string, plan: string, pr: string, rest: string, own: string, merge_facts: string): Acts {
  return unwritten("watch_look_keep");
}

export function watch_pass_kept(st: State): SetsStatus<"WP_ROOT"> {
  return unwritten("watch_pass_kept");
}

export function watch_look_still(st: State, f: string, root: string): SetsStatus<"WL_MERGE" | "WL_PLAN" | "WL_PR" | "WL_REPO" | "WL_REST"> {
  return unwritten("watch_look_still");
}

export function watch_merge_look(st: State, root: string, plan: string, owed_list: string, merge_facts: string): StatusOnly<0 | 3> {
  return unwritten("watch_merge_look");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
