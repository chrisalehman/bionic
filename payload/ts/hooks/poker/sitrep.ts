// hooks/poker/sitrep.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Question, State } from "../../state.ts";

export function handoff_landing_lines(st: State, plan: string, root: string): Prints {
  return unwritten("handoff_landing_lines");
}

export function handoff_tree_lines(st: State, root: string): Prints {
  return unwritten("handoff_tree_lines");
}

export function handoff_running_lines(st: State, root: string): Prints {
  return unwritten("handoff_running_lines");
}

export function handoff_items(st: State, composed: string, section: string): Prints {
  return unwritten("handoff_items");
}

export function handoff_render(st: State, composed: string, section: string, arg3 = ""): Prints {
  return unwritten("handoff_render");
}

export function _sitrep_log_in(st: State, record_directory: string): Prints {
  return unwritten("_sitrep_log_in");
}

export function _sitrep_ledger_facts(st: State, ledger: string): PrintsStatus<number> {
  return unwritten("_sitrep_ledger_facts");
}

/** Takes the place of reader_facts while _sitrep_ledger_facts runs. */
export function _sitrep_ledger_facts__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_sitrep_ledger_facts__reader_facts");
}

/** Takes the place of reader_facts while _sitrep_ledger_facts runs. */
export function _sitrep_ledger_facts__reader_facts_2(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_sitrep_ledger_facts__reader_facts_2");
}

export function decisions_list(st: State, ledger: string, puts = ""): PrintsStatus<number> {
  return unwritten("decisions_list");
}

export function _sitrep_epochs(st: State, input: string): PrintsStatus<number> {
  return unwritten("_sitrep_epochs");
}

export function decisions_rounds(st: State, ledger: string): PrintsStatus<number> {
  return unwritten("decisions_rounds");
}

export function decisions_state(st: State, plan: string, ledger: string): PrintsStatus<number> {
  return unwritten("decisions_state");
}

export function pages_open(st: State, plan: string, led: string): PrintsStatus<number> {
  return unwritten("pages_open");
}

export function pages_owed(st: State, input: string, pages_open_output: string): Prints {
  return unwritten("pages_owed");
}

export function sitrep_chain(st: State, plan: string, units_rows_output: string, weights = "", units_edges_output?: string): PrintsStatus<0 | 2> {
  return unwritten("sitrep_chain");
}

export function sitrep_close_weights(st: State, units_rows_output: string, now_epoch: string, arg3: string, held_tokens: string, launches: string): Prints {
  return unwritten("sitrep_close_weights");
}

export function decision_writers(st: State, arg1: string): Prints {
  return unwritten("decision_writers");
}

export function decision_wait(st: State, ...args: string[]): Prints {
  return unwritten("decision_wait");
}

export function sitrep_approval_waits(st: State, plan: string): PrintsStatus<number> {
  return unwritten("sitrep_approval_waits");
}

export function sitrep_approval_rows(st: State, plan: string, units_rows_output: string, name: string): PrintsStatus<number> {
  return unwritten("sitrep_approval_rows");
}

export function decision_waiters(st: State, plan: string, arg2: string, root: string, held?: string): Prints {
  return unwritten("decision_waiters");
}

export function decisions_all(st: State, docs: string): Prints {
  return unwritten("decisions_all");
}

export function sitrep_number(st: State, words: string, n: string): PrintsStatus<number> {
  return unwritten("sitrep_number");
}

export function _sitrep_loaded(st: State, sid: string, root: string): PrintsStatus {
  return unwritten("_sitrep_loaded");
}

export function _sitrep_names(st: State, sid: string, root: string): Prints {
  return unwritten("_sitrep_names");
}

export function _sitrep_transcript(st: State, sid: string, root: string): PrintsStatus {
  return unwritten("_sitrep_transcript");
}

export function sitrep_transcripts(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("sitrep_transcripts");
}

export function sitrep_failed(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("sitrep_failed");
}

export function _sitrep_red_segs(st: State): Sets<"SR_FCLASS" | "SR_FLAST"> {
  return unwritten("_sitrep_red_segs");
}

export function _sitrep_red_runs(st: State, arg1: string, segment: string): StatusOnly {
  return unwritten("_sitrep_red_runs");
}

export function _sitrep_red_meets(st: State, kind: string, ws: string): StatusOnly {
  return unwritten("_sitrep_red_meets");
}

export function sitrep_red_count(st: State, plan: string): PrintsSets<"SR_FC" | "SR_FI" | "SR_FSEG" | "SR_FT" | "SR_FX"> {
  return unwritten("sitrep_red_count");
}

export function scorecard_report(st: State, plan: string, root: string): Prints {
  return unwritten("scorecard_report");
}

export function _sitrep_label_awk(st: State): Prints {
  return unwritten("_sitrep_label_awk");
}

export function _sitrep_entries(st: State, record: string): Prints {
  return unwritten("_sitrep_entries");
}

export function sitrep_queue_says(st: State, record: string, plan: string, rows: string): PrintsSets<"_PROOF_FACTS_FILE" | "_PROOF_FACTS_TEXT", number> {
  return unwritten("sitrep_queue_says");
}

export function sitrep_task_label(st: State, units_rows_output: string, id: string): Prints {
  return unwritten("sitrep_task_label");
}

export function sitrep_dur(st: State, arg1: string): Prints {
  return unwritten("sitrep_dur");
}

export function _sitrep_reader(st: State): StatusOnly {
  return unwritten("_sitrep_reader");
}

export function _sitrep_hold(st: State, plan: string): SetsStatus<"_SITREP_FACTS" | "_SITREP_FACTS_FILE" | "_SITREP_FACTS_PLAN", 0 | 2> {
  return unwritten("_sitrep_hold");
}

export function sitrep_facts(st: State, plan: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("sitrep_facts");
}

export function _sitrep_facts_at(st: State, plan: string): SetsStatus<"_PROOF_FACTS_FILE" | "_PROOF_FACTS_TEXT", 0 | 2> {
  return unwritten("_sitrep_facts_at");
}

export function _sitrep_ask<Rc extends number>(st: State, plan: string, question: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 1 | 2> {
  return unwritten("_sitrep_ask");
}

/** Takes the place of reader_facts while _sitrep_ask runs. */
export function _sitrep_ask__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_sitrep_ask__reader_facts");
}

export function sitrep_approved_at(st: State, plan: string, key = ""): PrintsStatus<number> {
  return unwritten("sitrep_approved_at");
}

export function sitrep_delivered_at(st: State, plan: string): PrintsStatus<number> {
  return unwritten("sitrep_delivered_at");
}

export function sitrep_in_lineage(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("sitrep_in_lineage");
}

export function sitrep_launches(st: State, arg1: string, arg2: string): Prints {
  return unwritten("sitrep_launches");
}

export function sitrep_work(st: State, plan: string, rec: string, root: string, rows: string, now: string, sitrep_launches_output: string, g: string): Prints {
  return unwritten("sitrep_work");
}

export function sitrep_ledger_times(st: State, ledger: string): PrintsStatus<number> {
  return unwritten("sitrep_ledger_times");
}

export function sitrep_record_spans(st: State, plan: string): PrintsStatus<number> {
  return unwritten("sitrep_record_spans");
}

export function sitrep_waiting(st: State, plan: string, root: string, rows: string, now: string, asks: string, from: string): PrintsSets<"u"> {
  return unwritten("sitrep_waiting");
}

export function sitrep_card_puts(st: State, plan: string, root: string): Prints {
  return unwritten("sitrep_card_puts");
}

export function sitrep_bar(st: State): Prints {
  return unwritten("sitrep_bar");
}

export function sitrep_reds(st: State, plan: string): PrintsStatus<number> {
  return unwritten("sitrep_reds");
}

export function sitrep_suites(st: State, plan: string): PrintsStatus<number> {
  return unwritten("sitrep_suites");
}

export function sitrep_check_log(st: State, plan: string, root: string): SetsStatus<"SCL_HEAD" | "SCL_LOG"> {
  return unwritten("sitrep_check_log");
}

export function sitrep_check_quote(st: State, n: string, head = ""): Prints {
  return unwritten("sitrep_check_quote");
}

export function sitrep_forecast_end(st: State, plan: string, units_rows_output: string): Prints {
  return unwritten("sitrep_forecast_end");
}

export function sitrep_reviews(st: State, plan: string, root: string): Prints {
  return unwritten("sitrep_reviews");
}

export function sitrep_holds(st: State, plan: string, root: string, rows: string, key: string, reply: string): Prints {
  return unwritten("sitrep_holds");
}

export function sitrep_asks(st: State, plan: string, root: string, rows: string, goals: string, now: string): Prints {
  return unwritten("sitrep_asks");
}

export function sitrep_gather(st: State, plan: string, root: string, mode: string): SetsStatus<"SG_CORRECT" | "SG_FALSE" | "SG_PACE" | "SG_TASKS" | "SG_UNREAD" | "SG_WASTE", 0 | 2> {
  return unwritten("sitrep_gather");
}

export function sitrep_unchecked_turns(st: State, plan: string, approval_epoch: string): Prints {
  return unwritten("sitrep_unchecked_turns");
}

export function sitrep_ask_lines(st: State): Prints {
  return unwritten("sitrep_ask_lines");
}

export function sitrep_so_far(st: State, plan: string, units_growth_output: string, arg3 = ""): PrintsStatus<0 | 2> {
  return unwritten("sitrep_so_far");
}

export function sitrep_standing(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("sitrep_standing");
}

export function sitrep_m(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string): Prints {
  return unwritten("sitrep_m");
}

export function sitrep_sheet(st: State, root: string): Prints {
  return unwritten("sitrep_sheet");
}

export function sitrep_plan_real(st: State, arg1: string): Prints {
  return unwritten("sitrep_plan_real");
}

export function sitrep_false_none(st: State, tasks_left: string, arg2: string, arg3: string): Prints {
  return unwritten("sitrep_false_none");
}

export function sitrep_status(st: State): PrintsStatus<0 | 2> {
  return unwritten("sitrep_status");
}

export function sitrep_owed_counts(st: State): Prints {
  return unwritten("sitrep_owed_counts");
}

export function sitrep_waits_only_on_you(st: State): StatusOnly {
  return unwritten("sitrep_waits_only_on_you");
}

export function sitrep_blocked_on_you(st: State): Prints {
  return unwritten("sitrep_blocked_on_you");
}

export function _sitrep_span_minutes(st: State, plan: string, stop: string): PrintsStatus<0 | 2> {
  return unwritten("_sitrep_span_minutes");
}

export function sitrep_idle_minutes(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("sitrep_idle_minutes");
}

export function sitrep_narrow_minutes(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("sitrep_narrow_minutes");
}

export function sitrep_ask_words(st: State): Prints {
  return unwritten("sitrep_ask_words");
}

export function sitrep_tick_gather(st: State, plan: string): SetsStatus<"SG_TICK_PLAN" | "SG_UNREAD"> {
  return unwritten("sitrep_tick_gather");
}

export function _sitrep_line_reading(st: State, plan = "", root = ""): PrintsStatus<0 | 2> {
  return unwritten("_sitrep_line_reading");
}

export function sitrep_line_gather(st: State, arg1: string, arg2: string): SetsStatus<"SG_UNREAD", 0 | 2> {
  return unwritten("sitrep_line_gather");
}

export function sitrep_tick_line(st: State, plan: string): Prints {
  return unwritten("sitrep_tick_line");
}

/** Can end the program with 0, 1, 2, 3. Reads standard input. */
export function poker_verb_handoff(st: State & Voice): Ends {
  return unwritten("poker_verb_handoff");
}

export function ho_state(st: State): Prints {
  return unwritten("ho_state");
}

/** Can end the program with 0, 2, 3. */
export function poker_verb_landing_report(st: State & Voice): Ends {
  return unwritten("poker_verb_landing_report");
}

export function decisions_settle(st: State, plan: string, ledger: string, given: { readonly REPO_REAL?: string } = {}): Acts {
  return unwritten("decisions_settle");
}

/** Can end the program with 1, 2. */
export function decisions_append(st: State, plan: string, ...args: string[]): Acts {
  return unwritten("decisions_append");
}

export function decisions_plan_shown(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("decisions_plan_shown");
}

export function decisions_marked(st: State, words: string): StatusOnly {
  return unwritten("decisions_marked");
}

export function decisions_no(st: State, arg1: string, arg2: string): Acts {
  return unwritten("decisions_no");
}

export function decisions_parts(st: State, d: string, round: string, cmd: string, title: string, rec: string, given: { readonly REPO_REAL?: string } = {}, ...args: string[]): SetsStatus<"DP_ASKED" | "DP_OPTS"> {
  return unwritten("decisions_parts");
}

/** Can end the program with 0, 1, 2, 3. */
export function decisions_put(st: State & Voice, plan: string, led: string, d: string, title: string, holds: string, gs: string, rec: string, ...args: string[]): Ends {
  return unwritten("decisions_put");
}

export function decisions_room(st: State, plan: string, w: string, to: string): Prints {
  return unwritten("decisions_room");
}

export function decisions_granted(st: State, plan: string, arg2: string): Prints {
  return unwritten("decisions_granted");
}

export function decision_frame(st: State, ledger: string, arg2: string, arg3: string, l = "", given: { readonly REPO_REAL?: string } = {}): PrintsSets<"DF_WAY", number> {
  return unwritten("decision_frame");
}

export function decisions_judge(st: State, plan: string, root: string, d: string, arg4: string, arg5 = ""): SetsStatus<"g" | "led" | "opt" | "reply" | "who", 0 | 1 | 3> {
  return unwritten("decisions_judge");
}

/** Can end the program with 1, 2. */
export async function decisions_rule(st: State & Voice, ...args: string[]): Later<SetsStatus<"RUN_DEFAULT", 0 | 1 | 2 | 3>> {
  return unwritten("decisions_rule");
}

/** Can end the program with 1, 2. */
export async function decisions_rule_all(st: State & Voice, plan = "", root = "", ledger = "", ...args: string[]): Later<StatusOnly<0 | 1 | 2 | 3>> {
  return unwritten("decisions_rule_all");
}

/** Can end the program with 1, 2. */
export function decisions_open(st: State & Voice, plan = "", root = "", ledger = ""): StatusOnly<number> {
  return unwritten("decisions_open");
}

export function decisions_raise_ok(st: State, plan: string, allowance: string): StatusOnly<number> {
  return unwritten("decisions_raise_ok");
}

export async function decisions_grant(st: State, plan: string, root: string, arg3: string, arg4: string, arg5: string, arg6: string): Later<SetsStatus<"DG_SAID">> {
  return unwritten("decisions_grant");
}

/** Can end the program with 0, 1, 2, 3. */
export function decisions_again(st: State & Voice, plan: string, ledger: string, arg3: string): Ends {
  return unwritten("decisions_again");
}

/** Can end the program with 0, 1, 2, 3, another program's code. */
export async function poker_verb_decisions(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_decisions");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_asks(st: State & Voice): Ends {
  return unwritten("poker_verb_asks");
}

/** Can end the program with 0, 1, 2, 3, another program's code. */
export function poker_verb_resume(st: State & Voice): Ends {
  return unwritten("poker_verb_resume");
}

export function rs_sub(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("rs_sub");
}

export function rs_said(st: State & Voice, arg1: string): Acts {
  return unwritten("rs_said");
}

/** Can end the program with 0, 1, another program's code. */
export function rs_step(st: State & Voice, ok: string, ...args: string[]): Acts {
  return unwritten("rs_step");
}

export function sitrep_gone(st: State, plan: string, root: string): PrintsSets<"SG_ASKS", 0 | 1> {
  return unwritten("sitrep_gone");
}

/** Can end the program with 0, 2, 3. */
export function poker_verb_sitrep(st: State & Voice): Ends {
  return unwritten("poker_verb_sitrep");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
