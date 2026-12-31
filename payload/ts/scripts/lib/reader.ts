// payload/scripts/lib/reader.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { Filter, Question, State } from "../../state.ts";

export function reader_question(st: State, name: string, yes: string, function_: string): Sets<"READER_QUESTIONS"> {
  return unwritten("reader_question");
}

export function reader_identity(st: State, t: string, ...args: string[]): Sets<"READER_IDENTITY"> {
  return unwritten("reader_identity");
}

export function _reader_slug(st: State, plan_folder: string, file_name: string): Sets<"READER_SLUG"> {
  return unwritten("_reader_slug");
}

export function reader_slug(st: State, plan: string): PrintsStatus {
  return unwritten("reader_slug");
}

export function reader_record(st: State, plan: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("reader_record");
}

export function _reader_lost(st: State, plan: string): StatusOnly {
  return unwritten("_reader_lost");
}

export function _reader_archived(st: State, plan: string): StatusOnly {
  return unwritten("_reader_archived");
}

export function reader_log_in(st: State, record_directory: string): Prints {
  return unwritten("reader_log_in");
}

export function reader_log(st: State, plan: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("reader_log");
}

export function reader_events(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_events");
}

export function reader_size(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("reader_size");
}

export function reader_kinds(st: State, file: string, events: string, program: Filter): PrintsStatus<number> {
  return unwritten("reader_kinds");
}

export function reader_lines(st: State, run_log: string, counted_as = ""): PrintsStatus<number> {
  return unwritten("reader_lines");
}

export function reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("reader_facts");
}

export function reader_overlay(st: State, input: string, pending_lines: string, index_file: string, key: string): PrintsStatus<number> {
  return unwritten("reader_overlay");
}

export function reader_fill(st: State, plan: string, copy: string, facts_file: string): PrintsStatus<number> {
  return unwritten("reader_fill");
}

export function reader_kept(st: State, input: string | undefined, src: string, part: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("reader_kept");
}

export function _reader_kept_pick(st: State, input: string, part: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("_reader_kept_pick");
}

export function reader_kept_read(st: State, input: string | undefined, src: string, part: string, program: Filter): PrintsStatus<number> {
  return unwritten("reader_kept_read");
}

export function reader_filter(st: State, src: string, events: string, part: string, program: Filter): PrintsStatus<number> {
  return unwritten("reader_filter");
}

export function _reader_kept_text(st: State, input: string | undefined, plan: string, part: string): PrintsStatus<number> {
  return unwritten("_reader_kept_text");
}

export function _reader_fold_lines(st: State, plan: string, part: string, event = ""): PrintsStatus<number> {
  return unwritten("_reader_fold_lines");
}

export function _reader_plan_of(st: State, arg1: string): PrintsStatus<0 | 2> {
  return unwritten("_reader_plan_of");
}

export function _reader_kept_fold(st: State, input: string | undefined, part: string, file = "", event = ""): PrintsStatus<number> {
  return unwritten("_reader_kept_fold");
}

export function reader_list(st: State): Prints {
  return unwritten("reader_list");
}

export function reader_main(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("reader_main");
}

export function _reader_untold(st: State, plan: string): PrintsStatus<2> {
  return unwritten("_reader_untold");
}

export function _reader_at(st: State, arg1: string): SetsStatus<"_READER_AT_FILE", 0 | 1 | 2> {
  return unwritten("_reader_at");
}

export function _reader_answer<Rc extends number>(st: State, question: Question<Rc>, plan: string, ...args: string[]): PrintsStatus<Rc | 0 | 1> {
  return unwritten("_reader_answer");
}

/** Takes the place of reader_facts while _reader_answer runs. */
export function _reader_answer__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_reader_answer__reader_facts");
}

export function _reader_needs(st: State, question: string, usage: string, value: string): StatusOnly<0 | 2> {
  return unwritten("_reader_needs");
}

export function reader_step_fields(st: State, step: string): Prints {
  return unwritten("reader_step_fields");
}

export function reader_fold_load(st: State, arg1: string, key: string): SetsStatus<"READER_FOLD" | "READER_FOLD_HOT"> {
  return unwritten("reader_fold_load");
}

export function _reader_hot(st: State, arg1: string): StatusOnly {
  return unwritten("_reader_hot");
}

export function _reader_hot_index(st: State, arg1: string, arg2: string): SetsStatus<"_READER_HOT_IX"> {
  return unwritten("_reader_hot_index");
}

export function _reader_hot_take(st: State, h: string): Sets<"_READER_HOT_GONE" | "_READER_HOT_KEYS" | "_READER_HOT_STEP"> {
  return unwritten("_reader_hot_take");
}

export function _reader_hot_walk(st: State, ls: string): SetsStatus<"_READER_HOT_GONE" | "_READER_HOT_KEYS" | "_READER_HOT_STEP"> {
  return unwritten("_reader_hot_walk");
}

export function reader_q_log(st: State, plan: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("reader_q_log");
}

export function reader_q_step(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_q_step");
}

export function reader_v_step(st: State, plan: string): Sets<"READER_STEP"> {
  return unwritten("reader_v_step");
}

export function reader_q_approved(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("reader_q_approved");
}

export function reader_v_approved(st: State, plan: string, key: string): StatusOnly<0 | 1 | 2> {
  return unwritten("reader_v_approved");
}

export function reader_q_proof(st: State, plan = "", head = "", kind = ""): PrintsStatus<number> {
  return unwritten("reader_q_proof");
}

export function reader_q_green(st: State, plan = "", head = ""): PrintsStatus<number> {
  return unwritten("reader_q_green");
}

export function reader_q_head_proof(st: State, plan = "", head = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("reader_q_head_proof");
}

export function reader_q_landed(st: State, plan = "", row = ""): PrintsStatus<number> {
  return unwritten("reader_q_landed");
}

export function reader_q_asks(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_q_asks");
}

export function reader_ask_rounds(st: State, input: string | undefined, plan: string): PrintsStatus<number> {
  return unwritten("reader_ask_rounds");
}

export function _reader_rounds(st: State, input: string | undefined, file: string): PrintsStatus<number> {
  return unwritten("_reader_rounds");
}

export function reader_trees(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_trees");
}

export function _reader_of(st: State, plan: string, type: string, arg3 = "", arg4 = ""): PrintsStatus<number> {
  return unwritten("_reader_of");
}

export function _reader_last(st: State, plan: string, type: string): PrintsStatus<number> {
  return unwritten("_reader_last");
}

export function reader_q_holds(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_holds");
}

export function reader_q_reviews(st: State, plan: string, head = ""): PrintsStatus<number> {
  return unwritten("reader_q_reviews");
}

export function reader_q_ledger(st: State, plan: string, d = ""): PrintsStatus<number> {
  return unwritten("reader_q_ledger");
}

export function reader_q_findings(st: State, plan = "", to = ""): PrintsStatus<number> {
  return unwritten("reader_q_findings");
}

export function reader_q_debts(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_debts");
}

export function reader_q_stop(st: State, plan = ""): PrintsStatus<0> {
  return unwritten("reader_q_stop");
}

export function reader_q_order(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_q_order");
}

export function reader_q_instructions(st: State, plan: string, undisposed = ""): PrintsStatus<number> {
  return unwritten("reader_q_instructions");
}

export function reader_instruct_lines(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_instruct_lines");
}

export function reader_q_ordered(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_ordered");
}

export function reader_q_hands(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_hands");
}

export function reader_q_status(st: State, plan = "", row = ""): PrintsStatus<number> {
  return unwritten("reader_q_status");
}

export function reader_q_statuses(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_q_statuses");
}

export function reader_q_ready(st: State, plan = "", row = "", ...args: string[]): PrintsStatus<number> {
  return unwritten("reader_q_ready");
}

export function reader_q_pr(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_pr");
}

export function reader_q_judge(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_judge");
}

export function reader_q_correction(st: State, arg1 = ""): PrintsStatus<number> {
  return unwritten("reader_q_correction");
}

export function reader_q_handoff(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("reader_q_handoff");
}

export function reader_q_sessions(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_q_sessions");
}

export function reader_q_verdicts(st: State, plan = "", row = ""): PrintsStatus<number> {
  return unwritten("reader_q_verdicts");
}

export function reader_q_header(st: State, plan: string, key: string): PrintsStatus<number> {
  return unwritten("reader_q_header");
}

export function reader_q_row(st: State, plan = "", id = ""): PrintsStatus<number> {
  return unwritten("reader_q_row");
}

export function reader_q_criterion(st: State, plan = "", id = ""): PrintsStatus<number> {
  return unwritten("reader_q_criterion");
}

export function reader_q_cell(st: State, plan = "", criterion = ""): PrintsStatus<number> {
  return unwritten("reader_q_cell");
}

export function reader_q_facts(st: State, plan: string, step0: string): PrintsStatus<number> {
  return unwritten("reader_q_facts");
}

export function _reader_settings(st: State, plan: string, list: string): Prints {
  return unwritten("_reader_settings");
}

export function _reader_marks(st: State, plan: string, header_lines: string): PrintsStatus<number> {
  return unwritten("_reader_marks");
}

export function _reader_models(st: State, model_plan: string): Prints {
  return unwritten("_reader_models");
}

export function _reader_facts0(st: State, arg1 = ""): Prints {
  return unwritten("_reader_facts0");
}

export function _reader_facts1(st: State, plan = "", requirements = ""): Prints {
  return unwritten("_reader_facts1");
}

export function _reader_design_check(st: State, plan: string, spec: string): Prints {
  return unwritten("_reader_design_check");
}

export function _reader_facts2(st: State, plan = "", spec = ""): PrintsStatus<number> {
  return unwritten("_reader_facts2");
}

export function _reader_lead(st: State, plan: string): Prints {
  return unwritten("_reader_lead");
}

export function _reader_room(st: State, plan: string, peak: string): Prints {
  return unwritten("_reader_room");
}

export function _reader_facts3(st: State, p = ""): Prints {
  return unwritten("_reader_facts3");
}

export function reader_cells(st: State, _rc_plan: string): PrintsStatus<number> {
  return unwritten("reader_cells");
}

export function _reader_covered(st: State, plan: string, facts: string): PrintsStatus<0 | 2> {
  return unwritten("_reader_covered");
}

export function _reader_covered_made(st: State, plan = "", h = "", ...args: string[]): PrintsStatus<0> {
  return unwritten("_reader_covered_made");
}

export function _reader_cells_fold(st: State): PrintsStatus<number> {
  return unwritten("_reader_cells_fold");
}

export function reader_criteria(st: State, plan: string): PrintsStatus<number> {
  return unwritten("reader_criteria");
}

/** Takes the place of reader_facts while reader_criteria runs. */
export function reader_criteria__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("reader_criteria__reader_facts");
}

export function _reader_ready_rows(st: State, plan: string, row = ""): PrintsStatus<number> {
  return unwritten("_reader_ready_rows");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
