// hooks/poker/plan.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Question, State } from "../../state.ts";

/** Can end the program with 1, 2. */
export function poker_fold_ask(st: State, run: string, plan: string, question: Question, ...args: string[]): Prints {
  return unwritten("poker_fold_ask");
}

export function poker_say_notes(st: State, reason: string, units_judged_lines: string): Prints {
  return unwritten("poker_say_notes");
}

export function run_calls(st: State, plan: string, root: string, until: string, growth: string): PrintsStatus<number> {
  return unwritten("run_calls");
}

export function _run_ruled(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("_run_ruled");
}

export function run_counts(st: State, plan: string, root: string, on?: string, calls?: string, growth?: string): PrintsStatus<number> {
  return unwritten("run_counts");
}

/** Takes the place of reader_events while run_counts runs. */
export function run_counts__reader_events(st: State, plan: string): PrintsStatus<number> {
  return unwritten("run_counts__reader_events");
}

/** Takes the place of reader_facts while run_counts runs. */
export function run_counts__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("run_counts__reader_facts");
}

export function release_figures(st: State, plan: string, root: string, head: string, on: string): PrintsStatus<number> {
  return unwritten("release_figures");
}

/** Can end the program with 1. */
export function poker_unkept(st: State, arg1: string, arg2: string): Ends {
  return unwritten("poker_unkept");
}

export function poker_additions_judged(st: State, files_lines: string): SetsStatus<"POKER_BRIEF_WORDS"> {
  return unwritten("poker_additions_judged");
}

export function born_floor_backing(st: State, plan: string, suite: string): SetsStatus<"BFB_OF" | "BFB_OWED" | "BFB_ROWS" | "BFB_UNITS"> {
  return unwritten("born_floor_backing");
}

export function poker_review_last(st: State, proof_lines: string, question: string): Prints {
  return unwritten("poker_review_last");
}

export function poker_review_records(st: State, plan: string, repo: string, questions: string): PrintsStatus {
  return unwritten("poker_review_records");
}

export function poker_review_reread(st: State, plan: string, repo: string, questions: string, text: string): Prints {
  return unwritten("poker_review_reread");
}

export function poker_files_cell(st: State, id: string, kind: string, agent: string, files: string, repo: string, plan: string): Sets<"PFC_ART" | "PFC_OUT"> {
  return unwritten("poker_files_cell");
}

export function poker_added(st: State, arg1: string, old: string, new_: string): Prints {
  return unwritten("poker_added");
}

export function poker_brief_cell(st: State, plan: string, section_heading: string, row_id: string, header: string): PrintsStatus<number> {
  return unwritten("poker_brief_cell");
}

export function poker_brief_labels(st: State): PrintsStatus<number> {
  return unwritten("poker_brief_labels");
}

export function poker_verbs_listed(st: State): PrintsStatus<number> {
  return unwritten("poker_verbs_listed");
}

export function poker_brief_none(st: State, arg1: string): StatusOnly {
  return unwritten("poker_brief_none");
}

export function poker_brief_suites(st: State, Files_cell: string): Prints {
  return unwritten("poker_brief_suites");
}

export function poker_brief_record_entry(st: State, Files_cell: string, artifact: string, row_id: string): Prints {
  return unwritten("poker_brief_record_entry");
}

export function poker_brief_walk_record(st: State, arg1: string, arg2: string): StatusOnly<number> {
  return unwritten("poker_brief_walk_record");
}

export function poker_brief_task_record(st: State, arg1: string): Prints {
  return unwritten("poker_brief_task_record");
}

export function poker_brief_pins(st: State, root: string, at: string, suite: string): Prints {
  return unwritten("poker_brief_pins");
}

export function poker_brief_pinned(st: State, root: string, at: string, Files_cell: string, suites: string): Prints {
  return unwritten("poker_brief_pinned");
}

export function poker_brief_grants(st: State, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("poker_brief_grants");
}

export function poker_reader_kind(st: State, kind: string): StatusOnly {
  return unwritten("poker_reader_kind");
}

/** Can end the program with 1, 2, 3. */
export function amend_unplaced(st: State & Voice, aid = "", prior = ""): StatusOnly<0 | 1 | 2> {
  return unwritten("amend_unplaced");
}

export function pv_header_cells(st: State, plan: string, tasks: string): PrintsStatus<number> {
  return unwritten("pv_header_cells");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_amend(st: State & Voice): Ends {
  return unwritten("poker_verb_amend");
}

export function ta_line(st: State, id: string, ...args: string[]): Prints {
  return unwritten("ta_line");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_task_drop(st: State & Voice): Ends {
  return unwritten("poker_verb_task_drop");
}

export function ta_policy_admits(st: State): StatusOnly {
  return unwritten("ta_policy_admits");
}

/** Can end the program with 0, 1, 2, 3, 4, 5. */
export async function poker_verb_task_findings(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_task_findings");
}

/** Can end the program with 0, 1, 2, 3, 4, 5. */
export async function poker_verb_task_add(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_task_add");
}

export function ta_unborn(st: State, arg1: string): Acts {
  return unwritten("ta_unborn");
}

export function ta_cell(st: State, arg1: string): Prints {
  return unwritten("ta_cell");
}

export function ta_none(st: State, arg1: string): Prints {
  return unwritten("ta_none");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_diagnose(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_diagnose");
}

/** Can end the program with 1. */
export function poker_loop_ask(st: State & Voice, plan: string, repo: string, verb = ""): SetsStatus<"POKER_LOOP_SAID"> {
  return unwritten("poker_loop_ask");
}

export function poker_finding_lines(st: State, plan: string, docs_root: string, record: string, fixes: string, numbers = ""): Prints {
  return unwritten("poker_finding_lines");
}

export function poker_fix_class_words(st: State): PrintsStatus {
  return unwritten("poker_fix_class_words");
}

export function poker_brief_fix_class(st: State, plan: string, row: string, docs_root: string): SetsStatus<"PBF_LINES"> {
  return unwritten("poker_brief_fix_class");
}

export function poker_brief_fixes(st: State, plan: string, repo: string, head: string, questions: string, reviews: string, docs_root: string): SetsStatus<"PBF_FROM" | "PBF_LINES", number> {
  return unwritten("poker_brief_fixes");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_brief(st: State & Voice): Ends {
  return unwritten("poker_verb_brief");
}

export function brf_cell(st: State, arg1: string): Prints {
  return unwritten("brf_cell");
}

/** Can end the program with 0, 1, 2, 3, 4, 5. */
export async function poker_verb_start(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_start");
}

export function st_cell(st: State, arg1: string): Prints {
  return unwritten("st_cell");
}

export function st_fact(st: State, arg1: string): Prints {
  return unwritten("st_fact");
}

export function rr_field(st: State, l: string, n: string): Prints {
  return unwritten("rr_field");
}

export function rr_rows(st: State, plan: string, current: string): PrintsStatus<0 | 2> {
  return unwritten("rr_rows");
}

export function rr_measures(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("rr_measures");
}

export function rr_since(st: State, approved_head: string): Prints {
  return unwritten("rr_since");
}

export function rr_proof_field(st: State, proof_line: string, name: string): Prints {
  return unwritten("rr_proof_field");
}

export function rr_carried(st: State, record_dir: string, finding_id: string): StatusOnly {
  return unwritten("rr_carried");
}

/** Can end the program with 1. */
export function rr_gap(st: State, arg1: string, arg2: string, arg3 = ""): Acts {
  return unwritten("rr_gap");
}

/** Can end the program with 1. */
export function rr_unstated(st: State, arg1: string, arg2: string): Acts {
  return unwritten("rr_unstated");
}

export function rr_withdraw(st: State): Acts {
  return unwritten("rr_withdraw");
}

export function rr_ref(st: State, finding: string, arg2: string): Prints {
  return unwritten("rr_ref");
}

export function rr_add(st: State, kind: string, key: string, default_verb: string, other_verb: string, why: string, sentence: string, default_label: string, other_label: string, arg9: string, arg10: string): Sets<"RR_DLAB" | "RR_KEY" | "RR_KIND" | "RR_N" | "RR_OLAB" | "RR_PICK"> {
  return unwritten("rr_add");
}

export function rr_dec_of(st: State, key: string): PrintsStatus {
  return unwritten("rr_dec_of");
}

export function rr_weight(st: State, kind: string, key: string): Prints {
  return unwritten("rr_weight");
}

export function rr_order(st: State): Sets<"RR_DLAB" | "RR_FLINES" | "RR_KEY" | "RR_KIND" | "RR_OLAB" | "RR_PICK"> {
  return unwritten("rr_order");
}

export function rr_criterion_says(st: State, criterion: string, why: string): Prints {
  return unwritten("rr_criterion_says");
}

export function rr_ask_answers(st: State, key: string): Prints {
  return unwritten("rr_ask_answers");
}

export function rr_item_answers(st: State, index: string): Sets<"RR_ANS"> {
  return unwritten("rr_item_answers");
}

export function rr_word(st: State, label: string): Prints {
  return unwritten("rr_word");
}

export function rr_fact(st: State, out: string, ...args: string[]): Prints {
  return unwritten("rr_fact");
}

export function rr_before(st: State): PrintsStatus<number> {
  return unwritten("rr_before");
}

export function rr_verdict(st: State): PrintsSets<"RR_STANDS"> {
  return unwritten("rr_verdict");
}

export function rr_facts(st: State): PrintsSets<"PERSON_NAME"> {
  return unwritten("rr_facts");
}

export function rr_unrun(st: State, arg1: string): Prints {
  return unwritten("rr_unrun");
}

export function rr_said(st: State, input: string): Prints {
  return unwritten("rr_said");
}

/** Can end the program with 1, 2. */
export function rr_hand_list(st: State): Sets<"RR_HFACTS"> {
  return unwritten("rr_hand_list");
}

export function rr_record(st: State, page_text: string): Acts {
  return unwritten("rr_record");
}

/** Can end the program with 0, 1, 2, 3, a code worked out as it runs. */
export function poker_verb_release_approval(st: State & Voice): Ends {
  return unwritten("poker_verb_release_approval");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_order(st: State & Voice): Ends {
  return unwritten("poker_verb_order");
}

export function order_undo(st: State): Prints {
  return unwritten("order_undo");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_check_from(st: State & Voice): Ends {
  return unwritten("poker_verb_check_from");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_promote(st: State & Voice): Ends {
  return unwritten("poker_verb_promote");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
