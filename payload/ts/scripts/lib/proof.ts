// payload/scripts/lib/proof.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { Filter, Question, State } from "../../state.ts";

export function _proof_alias_norm(st: State, ...args: string[]): Prints {
  return unwritten("_proof_alias_norm");
}

export function proof_kind_ok(st: State, arg1: string): StatusOnly {
  return unwritten("proof_kind_ok");
}

export function proof_question_ok(st: State, arg1: string, arg2 = ""): StatusOnly {
  return unwritten("proof_question_ok");
}

export function proof_line(st: State, kind: string, head: string, at: string, evidence: string, question = "", reader = "", result = "", scope = ""): Prints {
  return unwritten("proof_line");
}

export function proof_floor_line(st: State, head = "", at = "", evidence = "", owed = "", run = ""): Prints {
  return unwritten("proof_floor_line");
}

export function proof_test_id(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("proof_test_id");
}

export function _proof_log_awk(st: State, program: Filter, ...files: string[]): Prints {
  return unwritten("_proof_log_awk");
}

export function proof_floor_owed(st: State, log: string, owed = ""): Prints {
  return unwritten("proof_floor_owed");
}

export function proof_inherited_lines(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_inherited_lines");
}

export function proof_inherited(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_inherited");
}

export function proof_approved(st: State, arg1: string, arg2: string): StatusOnly<number> {
  return unwritten("proof_approved");
}

export function proof_approved_head(st: State, ...args: string[]): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_approved_head");
}

export function _proof_approved_head(st: State, arg1: string, arg2: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_proof_approved_head");
}

export function proof_approval_lines(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_approval_lines");
}

export function proof_waiver_line(st: State, question = "", head = "", who = "", at = "", reason = ""): Prints {
  return unwritten("proof_waiver_line");
}

export function _proof_event_load(st: State): StatusOnly<0 | 2> {
  return unwritten("_proof_event_load");
}

export function proof_waiver_event(st: State, plan: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_waiver_event");
}

export function proof_finding_event(st: State, plan: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_finding_event");
}

export function proof_step_event(st: State, log: string, n: string, given: { readonly LOG_AT?: string } = {}, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_step_event");
}

export function proof_room_standing(st: State, plan: string, key: string): SetsStatus<"PROOF_ROOM_WORDS", 0 | 1 | 2> {
  return unwritten("proof_room_standing");
}

export function proof_approval_event(st: State, plan: string, k: string, given: { readonly LOG_AT?: string } = {}, ...args: string[]): StatusOnly<0 | 1 | 2 | 3> {
  return unwritten("proof_approval_event");
}

export function proof_standing_next(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_standing_next");
}

export function proof_standing(st: State, plan: string, root: string, n: string, ...args: string[]): StatusOnly<0 | 1 | 2 | 3> {
  return unwritten("proof_standing");
}

export function proof_approval_cancel(st: State, plan: string, k: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_approval_cancel");
}

export function _proof_approval_key_ok(st: State, arg1: string): StatusOnly {
  return unwritten("_proof_approval_key_ok");
}

export function proof_order_event(st: State, plan: string, given: string, arg3: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_order_event");
}

export function proof_handoff_event(st: State, plan: string, handoff_file: string): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_handoff_event");
}

export function proof_bind_event(st: State, plan: string, session_id: string, engage: string): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_bind_event");
}

export function proof_decision_event(st: State, plan: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_decision_event");
}

export function _proof_dry_step(st: State): Sets<"_PROOF_DRY" | "_PROOF_DRY_BAD" | "_PROOF_DRY_SID"> {
  return unwritten("_proof_dry_step");
}

export function _proof_dry_refused(st: State): StatusOnly {
  return unwritten("_proof_dry_refused");
}

export function proof_event(st: State, plan: string, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_event");
}

export function proof_pending(st: State, ...args: string[]): SetsStatus<"_PROOF_PENDING", number> {
  return unwritten("proof_pending");
}

export function _proof_release_path(st: State, path: string): StatusOnly {
  return unwritten("_proof_release_path");
}

export function proof_check_passes(st: State, plan: string, tree: string): PrintsStatus<number> {
  return unwritten("proof_check_passes");
}

export function _proof_release_readers(st: State): Acts {
  return unwritten("_proof_release_readers");
}

export function _proof_release_proved(st: State, ...args: string[]): PrintsSets<"_PROOF_TREE_KEY", 0 | 2> {
  return unwritten("_proof_release_proved");
}

export function _proof_release_made(st: State, arg1 = "", arg2 = ""): PrintsStatus<0 | 2> {
  return unwritten("_proof_release_made");
}

export function _proof_read(st: State, record: string, program: Filter): PrintsStatus<number> {
  return unwritten("_proof_read");
}

export function proof_reading(st: State, rec: string, q: string, ck: string, sev: string, call_ids: string): PrintsSets<"PROOF_CALLS", 0 | 1> {
  return unwritten("proof_reading");
}

export function proof_word_in(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("proof_word_in");
}

export function proof_pushed_severity(st: State, arg1: string): StatusOnly {
  return unwritten("proof_pushed_severity");
}

export function proof_priority(st: State, S = "", reach = ""): PrintsStatus {
  return unwritten("proof_priority");
}

export function _proof_priority_var(st: State, arg1: string, arg2: string): SetsStatus<"_PROOF_P"> {
  return unwritten("_proof_priority_var");
}

export function proof_findings(st: State, record: string, given: { readonly PROOF_AT?: string; readonly PROOF_NEWER?: string } = {}): PrintsStatus {
  return unwritten("proof_findings");
}

export function proof_findings_each(st: State, given: { readonly PROOF_AT?: string } = {}, ...args: string[]): Prints {
  return unwritten("proof_findings_each");
}

export function proof_registered(st: State, plan: string, docs_root: string, record: string): SetsStatus<"_PROOF_GOT" | "_PROOF_NEWER", 0 | 1 | 2 | 3> {
  return unwritten("proof_registered");
}

export function proof_unregistered(st: State, plan: string, question: string): PrintsStatus<0 | 2> {
  return unwritten("proof_unregistered");
}

export function _proof_reading_written(st: State, record_file: string, question: string): StatusOnly {
  return unwritten("_proof_reading_written");
}

export function _proof_findings_of(st: State, arg1: string, arg2: string): SetsStatus<"_PROOF_GOT"> {
  return unwritten("_proof_findings_of");
}

export function _proof_findings_span(st: State, arg1: string, arg2: string): PrintsStatus {
  return unwritten("_proof_findings_span");
}

export function _proof_findings_awk(st: State, input: string | undefined, m: string, given: { readonly PROOF_AT?: string; readonly PROOF_REC?: string } = {}, ...args: string[]): PrintsStatus<number> {
  return unwritten("_proof_findings_awk");
}

export function proof_findings_result(st: State, proof_findings_lines: string): Prints {
  return unwritten("proof_findings_result");
}

export function _proof_result_var(st: State, proof_findings_lines: string): Sets<"_PROOF_RESULT"> {
  return unwritten("_proof_result_var");
}

export function proof_finding_lines(st: State, arg1: string, arg2: string): Prints {
  return unwritten("proof_finding_lines");
}

export function proof_finding_rating(st: State, plan: string, record: string, arg3: string, arg4: string): PrintsStatus<0 | 2> {
  return unwritten("proof_finding_rating");
}

export function proof_finding_stated(st: State, plan: string, record: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_finding_stated");
}

export function proof_refutes(st: State, plan: string, finding = "", d = ""): PrintsStatus<number> {
  return unwritten("proof_refutes");
}

export function proof_finding_sentence(st: State, plan: string, id: string, s = "", p = ""): PrintsStatus<0 | 2> {
  return unwritten("proof_finding_sentence");
}

export function _proof_finding_item(st: State, plan: string, record: string): SetsStatus<"_PROOF_ITEM", 0 | 2> {
  return unwritten("_proof_finding_item");
}

export function proof_finding_deferrals(st: State, plan: string, rec: string, arg3: string): StatusOnly<0 | 1 | 2> {
  return unwritten("proof_finding_deferrals");
}

export function _proof_rating_apply(st: State, mv: string, s: string, r: string): Sets<"_PROOF_RATING"> {
  return unwritten("_proof_rating_apply");
}

export function _proof_moved_to(st: State, plan: string, record: string): PrintsStatus<0 | 2> {
  return unwritten("_proof_moved_to");
}

export function proof_move_line(st: State, plan: string, record: string): PrintsStatus<number> {
  return unwritten("proof_move_line");
}

export function _proof_moved_fixed(st: State, plan: string, tree = ""): PrintsStatus<number> {
  return unwritten("_proof_moved_fixed");
}

export function proof_findings_standing(st: State, plan: string, tree = ""): PrintsSets<"_PROOF_TREE_KEY", 0 | 2> {
  return unwritten("proof_findings_standing");
}

export function _proof_findings_standing_made(st: State, plan = "", tree = ""): PrintsSets<"_PROOF_RATING", 0 | 2> {
  return unwritten("_proof_findings_standing_made");
}

export function proof_waived(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("proof_waived");
}

export function proof_findings_waived(st: State, ...args: string[]): PrintsSets<"_PROOF_TREE_KEY", number> {
  return unwritten("proof_findings_waived");
}

export function _proof_findings_waived_made(st: State, arg1 = "", arg2 = ""): PrintsStatus<number> {
  return unwritten("_proof_findings_waived_made");
}

export function _proof_reading_result_var(st: State, plan: string, droot: string, ev: string, res: string, head: string, tree: string, fixed: string): SetsStatus<"PROOF_ANSWERED" | "PROOF_DERIVED", 0 | 2> {
  return unwritten("_proof_reading_result_var");
}

export function proof_fixed(st: State, ...args: string[]): PrintsSets<"_PROOF_TREE_KEY", 0 | 2> {
  return unwritten("proof_fixed");
}

export function _proof_fixed_made(st: State, plan = "", tree = ""): PrintsStatus<0 | 2> {
  return unwritten("_proof_fixed_made");
}

export function _proof_regression_landing(st: State, gt: string, row: string, units_landings_lines: string, arg4: string, red: string): PrintsStatus {
  return unwritten("_proof_regression_landing");
}

export function _proof_regression_heads(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_proof_regression_heads");
}

export function _proof_fixed_var(st: State, proof_fixed: string, record: string, head: string, tree: string, past = ""): Sets<"_PROOF_FIXED_IDS"> {
  return unwritten("_proof_fixed_var");
}

export function _proof_binding_table(st: State, plan: string, record: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_proof_binding_table");
}

export function _proof_reading_derive(st: State, droot: string, ev: string, res: string, binding_table: string, fixed: string): Sets<"PROOF_ANSWERED" | "PROOF_DERIVED"> {
  return unwritten("_proof_reading_derive");
}

export function proof_checkout(st: State, repo: string, branch: string): PrintsStatus {
  return unwritten("proof_checkout");
}

export function proof_attested(st: State, kind: string, ev: string, co: string, plan = "", q = "", root = "", head = ""): PrintsStatus {
  return unwritten("proof_attested");
}

export function _proof_read_elsewhere(st: State, evidence: string, arg2: string, working_head: string): Prints {
  return unwritten("_proof_read_elsewhere");
}

export function _proof_read_dirty(st: State, evidence: string, dirty_count: string): Prints {
  return unwritten("_proof_read_dirty");
}

export function _proof_records(st: State, co: string, rec: string): PrintsStatus<number> {
  return unwritten("_proof_records");
}

export function _proof_line_load(st: State): StatusOnly {
  return unwritten("_proof_line_load");
}

export function _proof_fields(st: State): StatusOnly {
  return unwritten("_proof_fields");
}

export function proof_regression_results(st: State, arg1: string): Prints {
  return unwritten("proof_regression_results");
}

export function proof_sections_absent(st: State, input: string, root: string, rev: string): PrintsStatus<0 | 2> {
  return unwritten("proof_sections_absent");
}

export function proof_suite_met(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_suite_met");
}

export function _proof_floor_log(st: State, ev: string, head: string, co: string, plan: string, root: string): PrintsStatus {
  return unwritten("_proof_floor_log");
}

export function _proof_floor_ends(st: State, log: string): Prints {
  return unwritten("_proof_floor_ends");
}

export function _proof_sha256(st: State, file: string): PrintsStatus {
  return unwritten("_proof_sha256");
}

export function _proof_run_key(st: State, log: string, root: string): Prints {
  return unwritten("_proof_run_key");
}

export function _proof_floor_match(st: State, log: string, plan: string, root: string, sha: string, rc: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_proof_floor_match");
}

export function proof_floor_run(st: State, log: string, plan: string, root: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_floor_run");
}

export function proof_plan_base(st: State, arg1: string): Prints {
  return unwritten("proof_plan_base");
}

export function proof_base_id(st: State, value: string): StatusOnly {
  return unwritten("proof_base_id");
}

export function proof_awk(st: State): Prints {
  return unwritten("proof_awk");
}

export function proof_bind_awk(st: State): Prints {
  return unwritten("proof_bind_awk");
}

export function _proof_count(st: State, arg1: string, arg2: string): Acts {
  return unwritten("_proof_count");
}

export function _proof_count_fresh(st: State): Sets<"_PROOF_FRESH"> {
  return unwritten("_proof_count_fresh");
}

export function _proof_reader_load(st: State): StatusOnly {
  return unwritten("_proof_reader_load");
}

export function _proof_facts(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_proof_facts");
}

export function _proof_folded(st: State, plan: string): SetsStatus<"_PROOF_FACTS", 0 | 2> {
  return unwritten("_proof_folded");
}

export function _proof_facts_clear(st: State): Sets<"_PROOF_FACTS_KEY" | "_PROOF_IX" | "_PROOF_RF_IX"> {
  return unwritten("_proof_facts_clear");
}

export function _proof_log_at(st: State, plan: string): SetsStatus<"_PROOF_LOG", 0 | 1 | 2> {
  return unwritten("_proof_log_at");
}

export function _proof_log_size(st: State): Prints {
  return unwritten("_proof_log_size");
}

export function _proof_fill(st: State, plan: string, copy: string, facts_file = ""): SetsStatus<"_PROOF_FACTS_KEY" | "_PROOF_IX" | "_PROOF_RF_IX", 0 | 2> {
  return unwritten("_proof_fill");
}

export function _proof_fill_split(st: State, o: string): Sets<"a" | "g" | "k" | "n" | "s"> {
  return unwritten("_proof_fill_split");
}

export function _proof_keys_mend(st: State, plan: string): Acts {
  return unwritten("_proof_keys_mend");
}

export function _proof_held_id(st: State, plan: string): Prints {
  return unwritten("_proof_held_id");
}

export function _proof_facts_hold(st: State, plan: string): SetsStatus<"_PROOF_FACTS" | "_PROOF_FACTS_IN" | "_PROOF_FACTS_KEY" | "_PROOF_HELD_FOLD" | "_PROOF_HELD_ID" | "_PROOF_IX", 0 | 2> {
  return unwritten("_proof_facts_hold");
}

export function _proof_hold_unmade(st: State, hold: string, plan: string): StatusOnly<2> {
  return unwritten("_proof_hold_unmade");
}

export function _proof_lines_at(st: State, plan: string): SetsStatus<"_READER_FILE"> {
  return unwritten("_proof_lines_at");
}

export function _proof_rounds(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_proof_rounds");
}

export function _proof_kept(st: State, plan: string, p: string): PrintsStatus<number> {
  return unwritten("_proof_kept");
}

export function _proof_kept_made(st: State, arg1 = "", arg2 = ""): PrintsStatus<number> {
  return unwritten("_proof_kept_made");
}

export function _proof_kept_had(st: State, plan: string): PrintsStatus {
  return unwritten("_proof_kept_had");
}

export function _proof_facts_libsum(st: State): SetsStatus<"_PROOF_DERIVE_LIBSUM"> {
  return unwritten("_proof_facts_libsum");
}

export function proof_facts_at(st: State, plan: string, given: { readonly _PROOF_PENDING?: string } = {}): SetsStatus<"_PROOF_FACTS_FILE" | "_PROOF_FACTS_TEXT", 0 | 2> {
  return unwritten("proof_facts_at");
}

export function proof_facts_read(st: State, file: string, text: string, program?: Filter): PrintsStatus<number> {
  return unwritten("proof_facts_read");
}

export function _proof_facts_awk(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("_proof_facts_awk");
}

export function _proof_facts_read(st: State, plan: string, ...args: string[]): PrintsStatus<number> {
  return unwritten("_proof_facts_read");
}

export function _proof_fold_now(st: State): SetsStatus<"READER_FOLD" | "READER_FOLD_HOT" | "READER_FOLD_SRC", 0 | 2> {
  return unwritten("_proof_fold_now");
}

export function _proof_held_dir(st: State): SetsStatus<"_PROOF_HELD_DIR"> {
  return unwritten("_proof_held_dir");
}

export function proof_hold_begin(st: State): SetsStatus<"BIONIC_HELD" | "_PROOF_HELD_DIR" | "_PROOF_HELD_SEEN"> {
  return unwritten("proof_hold_begin");
}

export function proof_hold_end(st: State, given: { readonly BIONIC_HELD?: string } = {}): Sets<"BIONIC_HELD" | "_PROOF_FACTS_KEY" | "_PROOF_HELD_DIR" | "_PROOF_HELD_FOLD" | "_PROOF_HELD_ID" | "_PROOF_HELD_SEEN"> {
  return unwritten("proof_hold_end");
}

export function _proof_derive<Rc extends number>(st: State, name: string, key: string, made: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 0> {
  return unwritten("_proof_derive");
}

export function _proof_derive_got(st: State, arg1: string, arg2: string): SetsStatus<"_PROOF_DERIVE_GOT"> {
  return unwritten("_proof_derive_got");
}

export function _proof_derive_file(st: State, arg1: string, arg2: string): SetsStatus<"_PROOF_DERIVE_FILE"> {
  return unwritten("_proof_derive_file");
}

export function _proof_derive_key(st: State, k: string): SetsStatus<"_PROOF_DERIVE_KEY"> {
  return unwritten("_proof_derive_key");
}

export function _proof_facts_ident(st: State, f: string): SetsStatus<"_PROOF_IDENT"> {
  return unwritten("_proof_facts_ident");
}

export function _proof_tree_key(st: State, arg1: string, arg2: string, arg3?: string): SetsStatus<"_PROOF_TREE_KEY"> {
  return unwritten("_proof_tree_key");
}

export function _proof_derive_ready(st: State, arg1: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_proof_derive_ready");
}

export function _proof_facts_out(st: State): PrintsStatus<0 | 2> {
  return unwritten("_proof_facts_out");
}

/** Takes the place of reader_events while _proof_facts_out runs. */
export function _proof_facts_out__reader_events(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_proof_facts_out__reader_events");
}

export function _proof_out_at(st: State): SetsStatus<"_PROOF_FACTS_FILE", 0 | 2> {
  return unwritten("_proof_out_at");
}

export function _proof_state_at(st: State, arg1: string): StatusOnly<number> {
  return unwritten("_proof_state_at");
}

export function _proof_findings_load(st: State, plan: string, tree = ""): SetsStatus<"_PROOF_FINDINGS", 0 | 2> {
  return unwritten("_proof_findings_load");
}

export function proof_finding_key(st: State, round: string, id: string): Prints {
  return unwritten("proof_finding_key");
}

export function _proof_restated_load(st: State, arg1: string, k = ""): SetsStatus<"_PROOF_RESTATED", 0 | 2> {
  return unwritten("_proof_restated_load");
}

export function _proof_restated_chain(st: State): Sets<"out"> {
  return unwritten("_proof_restated_chain");
}

export function proof_restates_unnamed(st: State, plan: string, rec: string, path: string, tree: string): PrintsStatus<0 | 2> {
  return unwritten("proof_restates_unnamed");
}

export function _proof_heads(st: State, docs_root: string): Sets<"_PROOF_AT" | "_PROOF_RECS"> {
  return unwritten("_proof_heads");
}

export function _proof_reviews_load(st: State, plan: string): SetsStatus<"_PROOF_REVIEWS", 0 | 2> {
  return unwritten("_proof_reviews_load");
}

export function _proof_findings_hold(st: State, plan: string): SetsStatus<"_PROOF_HELD_FACTS_FILE", 0 | 2> {
  return unwritten("_proof_findings_hold");
}

export function _proof_held_facts_at(st: State, arg1: string): SetsStatus<"_PROOF_FACTS_FILE" | "_PROOF_FACTS_TEXT"> {
  return unwritten("_proof_held_facts_at");
}

export function proof_step_held(st: State, plan: string): PrintsSets<"_PROOF_PLACE" | "_PROOF_PLACE_ORDER" | "_PROOF_PLACE_SESSIONS", 0 | 2> {
  return unwritten("proof_step_held");
}

/** Takes the place of reader_facts while proof_step_held runs. */
export function proof_step_held__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("proof_step_held__reader_facts");
}

export function _proof_place_split(st: State, held_lines: string): Sets<"_PROOF_PLACE"> {
  return unwritten("_proof_place_split");
}

export function proof_order_held(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("proof_order_held");
}

export function proof_sessions_held(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("proof_sessions_held");
}

export function _proof_ask<Rc extends number>(st: State, plan: string, question: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 0 | 1 | 2> {
  return unwritten("_proof_ask");
}

/** Takes the place of reader_facts while _proof_ask runs. */
export function _proof_ask__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_proof_ask__reader_facts");
}

export function proof_fact_awk(st: State): Prints {
  return unwritten("proof_fact_awk");
}

export function proof_run_plan(st: State, plan: string): Prints {
  return unwritten("proof_run_plan");
}

export function proof_lines(st: State, plan: string): PrintsStatus<number> {
  return unwritten("proof_lines");
}

export function proof_fact_lines(st: State, input: string | undefined, ...args: string[]): PrintsStatus<number> {
  return unwritten("proof_fact_lines");
}

export function _proof_facts_proofs(st: State): PrintsStatus<number> {
  return unwritten("_proof_facts_proofs");
}

export function proof_run_owed(st: State, plan: string, repo: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_run_owed");
}

export function proof_last(st: State, arg1: string, arg2: string, arg3 = ""): PrintsStatus<0 | 2> {
  return unwritten("proof_last");
}

export function proof_last_line(st: State, plan: string, kind: string, question = ""): PrintsStatus<0 | 2> {
  return unwritten("proof_last_line");
}

export function proof_chain_head(st: State, plan: string, question: string): PrintsStatus<0 | 2> {
  return unwritten("proof_chain_head");
}

export function proof_floor_absent(st: State, arg1: string): PrintsStatus {
  return unwritten("proof_floor_absent");
}

export function _proof_last_read(st: State, plan: string, kind: string, what: string, q = ""): PrintsStatus<0 | 2> {
  return unwritten("_proof_last_read");
}

export function _proof_index(st: State, arg1: string): SetsStatus<"_PROOF_INDEX", 0 | 2> {
  return unwritten("_proof_index");
}

export function _proof_index_made(st: State): PrintsStatus<number> {
  return unwritten("_proof_index_made");
}

export function _proof_index_find(st: State, entry: string): SetsStatus<"_PROOF_HIT"> {
  return unwritten("_proof_index_find");
}

export function proof_pass_conflict(st: State, plan: string, record_path: string, head: string): PrintsStatus<number> {
  return unwritten("proof_pass_conflict");
}

export function proof_readings_derived(st: State, plan: string, tree: string): PrintsStatus<0 | 2> {
  return unwritten("proof_readings_derived");
}

export function _proof_roots_load(st: State): Acts {
  return unwritten("_proof_roots_load");
}

export function _proof_prose_load(st: State): Acts {
  return unwritten("_proof_prose_load");
}

export function proof_state(st: State, plan: string, tree: string): Prints {
  return unwritten("proof_state");
}

export function proof_head(st: State, plan: string, tree: string, head = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_head");
}

export function proof_head_state(st: State, plan: string, tree: string, c: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("proof_head_state");
}

export function _proof_head_judged(st: State, ...args: string[]): PrintsSets<"_PROOF_TREE_KEY", 0 | 1 | 3> {
  return unwritten("_proof_head_judged");
}

export function _proof_head_made(st: State, arg1 = "", arg2 = "", arg3 = ""): PrintsStatus<0 | 2> {
  return unwritten("_proof_head_made");
}

export function proof_branch_head(st: State, plan: string, tree: string): PrintsStatus<number> {
  return unwritten("proof_branch_head");
}

export function proof_stands(st: State, plan: string, tree: string, h: string): PrintsSets<"_PROOF_TREE_KEY", number> {
  return unwritten("proof_stands");
}

export function _proof_whole_runs(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_proof_whole_runs");
}

export function _proof_stands_made(st: State, plan = "", tree = "", arg3 = ""): PrintsStatus<number> {
  return unwritten("_proof_stands_made");
}

export function proof_covered(st: State, plan: string, tree: string, commit: string): SetsStatus<"PROOF_STOOD"> {
  return unwritten("proof_covered");
}

export function proof_whole_text(st: State, plan: string, tree: string, h = ""): PrintsSets<"_PROOF_TREE_KEY", number> {
  return unwritten("proof_whole_text");
}

export function _proof_whole_made(st: State, arg1 = "", arg2 = "", arg3 = ""): PrintsStatus<number> {
  return unwritten("_proof_whole_made");
}

export function proof_merge_ask(st: State, plan: string, tree: string, head: string): PrintsStatus<number> {
  return unwritten("proof_merge_ask");
}

export function proof_unproven(st: State, plan: string, tree: string, head: string): PrintsStatus {
  return unwritten("proof_unproven");
}

export function _proof_follow_words(st: State, plan: string, tree: string, head: string): Prints {
  return unwritten("_proof_follow_words");
}

export function proof_owed_needs(st: State, arg1: string): Prints {
  return unwritten("proof_owed_needs");
}

export function _proof_past_f(st: State, plan: string, tree: string, from: string, to: string, only = ""): PrintsStatus<number> {
  return unwritten("_proof_past_f");
}

export function _proof_path_walk(st: State, tree: string, from: string, to: string): SetsStatus<"_PROOF_WALK"> {
  return unwritten("_proof_path_walk");
}

export function _proof_past_f_awk(st: State, input: string, all: string): PrintsStatus<number> {
  return unwritten("_proof_past_f_awk");
}

export function _proof_run_load(st: State): Acts {
  return unwritten("_proof_run_load");
}

export function proof_regression(st: State, arg1: string): Prints {
  return unwritten("proof_regression");
}

export function facts_owed(st: State, rigor: string, scale: string, tree = "", plan = ""): PrintsStatus {
  return unwritten("facts_owed");
}

export function proof_debts(st: State, plan: string, tree: string): PrintsStatus<number> {
  return unwritten("proof_debts");
}

export function proof_debt_record(st: State, plan: string, tree = ""): PrintsStatus {
  return unwritten("proof_debt_record");
}

export function proof_plan_slug(st: State, plan: string): PrintsStatus {
  return unwritten("proof_plan_slug");
}

export function proof_debts_read(st: State, record: string, plan: string): PrintsStatus<number> {
  return unwritten("proof_debts_read");
}

export function proof_debts_open(st: State, input: string, debts: string): Prints {
  return unwritten("proof_debts_open");
}

export function facts_state(st: State, ...args: string[]): PrintsSets<"_FS_HELD" | "_FS_HELD_KEY", 0 | 1 | 2> {
  return unwritten("facts_state");
}

export function _facts_state_key(st: State, plan: string, head: string): SetsStatus<"_FS_KEY"> {
  return unwritten("_facts_state_key");
}

export function _facts_state_replay(st: State, exit: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_facts_state_replay");
}

export function _facts_state_judge(st: State, plan: string, head: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("_facts_state_judge");
}

export function _facts_unproved(st: State, plan: string, tree: string, head: string, state: string): Prints {
  return unwritten("_facts_unproved");
}

export function _facts_before_step(st: State, plan: string, n: string): StatusOnly {
  return unwritten("_facts_before_step");
}

export function _facts_unread(st: State, plan: string): StatusOnly<2> {
  return unwritten("_facts_unread");
}

export function _facts_check_at(st: State, plan: string, head: string, arg3: string): PrintsStatus<0 | 2> {
  return unwritten("_facts_check_at");
}

export function _facts_debt(st: State, plan: string, tree: string, suite: string, tok: string): PrintsStatus<0 | 2> {
  return unwritten("_facts_debt");
}

export function _facts_confirms(st: State, arg1: string, arg2: string, arg3: string, arg4: string): StatusOnly {
  return unwritten("_facts_confirms");
}

export function _facts_docs_prefix(st: State, tree: string): Prints {
  return unwritten("_facts_docs_prefix");
}

export function _facts_checked(st: State, tree: string, last_head: string, check_heads: string): Prints {
  return unwritten("_facts_checked");
}

export function _facts_merged(st: State, arg1: string, arg2: string, arg3: string, arg4: string): SetsStatus<"_FACTS_OWN"> {
  return unwritten("_facts_merged");
}

export function _facts_basis(st: State, commit: string, prose: string, release: string, b: string): PrintsStatus {
  return unwritten("_facts_basis");
}

export function _facts_walk(st: State, tree: string, docs_prefix: string, last_head: string, head: string, chk: string, ord: string, plan: string): PrintsStatus {
  return unwritten("_facts_walk");
}

export function _facts_holds(st: State, ...args: string[]): StatusOnly {
  return unwritten("_facts_holds");
}

export function proof_part_base(st: State, plan: string, tree: string, c: string): Prints {
  return unwritten("proof_part_base");
}

export function proof_prose_past(st: State, plan: string, from: string, to: string): StatusOnly {
  return unwritten("proof_prose_past");
}

export function _proof_corrected(st: State, plan: string, tree: string, from: string, tip: string, to: string): StatusOnly {
  return unwritten("_proof_corrected");
}

export function facts_cover(st: State, plan: string, from: string, to: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("facts_cover");
}

export function facts_reviews(st: State, plan: string, head: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("facts_reviews");
}

export function facts_question_covered(st: State, arg1: string, arg2: string): StatusOnly<number> {
  return unwritten("facts_question_covered");
}

export function facts_review_mark(st: State, arg1: string, arg2: string): Prints {
  return unwritten("facts_review_mark");
}

export function proof_door_cover(st: State, tree: string, from: string, candidate: string, ordered = "", plan = ""): PrintsStatus {
  return unwritten("proof_door_cover");
}

export function _proof_units_load(st: State): StatusOnly {
  return unwritten("_proof_units_load");
}

export function proof_cuts_lines(st: State, record: string): PrintsStatus<number> {
  return unwritten("proof_cuts_lines");
}

export function proof_cuts_red(st: State, docs_root: string, p: string, title: string): PrintsStatus {
  return unwritten("proof_cuts_red");
}

export function proof_cuts(st: State, record: string, docs_root: string): PrintsStatus {
  return unwritten("proof_cuts");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
