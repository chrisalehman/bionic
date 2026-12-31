// payload/scripts/close-out.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, Status, StatusOnly, Voice } from "../shapes.ts";
import type { Question, State } from "../state.ts";

export function _co_self_dir(st: State): Prints {
  return unwritten("_co_self_dir");
}

export function say(st: State, ...args: string[]): Prints {
  return unwritten("say");
}

/** Can end the program with 2, a code worked out as it runs. */
export function _co_refuse(st: State & Voice, ...args: string[]): Ends {
  return unwritten("_co_refuse");
}

/** Can end the program with 2, a code worked out as it runs. */
export function _co_held(st: State & Voice, title_words: string, sentence: string): Ends {
  return unwritten("_co_held");
}

export function co_hold_sid(st: State): SetsStatus<"CO_HOLD_SID"> {
  return unwritten("co_hold_sid");
}

export function co_hold(st: State, arg1: string, printed_line: string): Prints {
  return unwritten("co_hold");
}

export function co_delivered_now(st: State): StatusOnly {
  return unwritten("co_delivered_now");
}

export function co_hold_release(st: State): Sets<"CO_HOLD"> {
  return unwritten("co_hold_release");
}

export function usage(st: State): Acts {
  return unwritten("usage");
}

export function co_deploy_ask(st: State, arg1: string): Prints {
  return unwritten("co_deploy_ask");
}

export function co_lock_drop(st: State): Sets<"CO_LOCKED"> {
  return unwritten("co_lock_drop");
}

export function co_ask<Rc extends number>(st: State, question: Question<Rc>, ...args: string[]): PrintsStatus<Rc | 0 | 1 | 2> {
  return unwritten("co_ask");
}

export function co_facts(st: State, event_type: string, field = ""): PrintsStatus<number> {
  return unwritten("co_facts");
}

export function co_step9_at(st: State): PrintsStatus<number> {
  return unwritten("co_step9_at");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_heard(st: State & Voice): Acts {
  return unwritten("co_heard");
}

/** Can end the program with 0, 2, a code worked out as it runs. */
export function co_lock_take(st: State & Voice): Sets<"CO_LOCKED"> {
  return unwritten("co_lock_take");
}

export function co_pr_owed(st: State): StatusOnly {
  return unwritten("co_pr_owed");
}

export function co_into(st: State): Prints {
  return unwritten("co_into");
}

export function co_resume_point(st: State): Prints {
  return unwritten("co_resume_point");
}

export function co_branch_line(st: State): Prints {
  return unwritten("co_branch_line");
}

export function co_unarchived(st: State): StatusOnly {
  return unwritten("co_unarchived");
}

export function co_parked_merge_line(st: State): Prints {
  return unwritten("co_parked_merge_line");
}

export function co_merge_read(st: State): Sets<"CO_MERGE_COMMIT" | "CO_MERGE_RC" | "CO_MERGE_REF"> {
  return unwritten("co_merge_read");
}

export function co_merge_verdict(st: State): PrintsStatus {
  return unwritten("co_merge_verdict");
}

export function co_merge_holds(st: State): Prints {
  return unwritten("co_merge_holds");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_merge(st: State & Voice): Sets<"MERGE_LINE"> {
  return unwritten("act_merge");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_tag_merge(st: State & Voice, arg1: string): Sets<"TAG_LINE" | "TAG_RC"> {
  return unwritten("co_tag_merge");
}

export function co_tag_yes(st: State, tag: string): StatusOnly<number> {
  return unwritten("co_tag_yes");
}

export function co_lands_rows(st: State): PrintsStatus<number> {
  return unwritten("co_lands_rows");
}

export function co_open_rows(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("co_open_rows");
}

export function co_lands_refusal(st: State, rows: string): Prints {
  return unwritten("co_lands_refusal");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_rows_out(st: State & Voice): Acts {
  return unwritten("co_rows_out");
}

export function co_lands_open(st: State, rows: string): Prints {
  return unwritten("co_lands_open");
}

export function co_lands_said(st: State, rows_landed: string, arg2: string, where: string, after = ""): Prints {
  return unwritten("co_lands_said");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_lands(st: State & Voice, rows: string, after = ""): Sets<"CO_LANDS_OPEN" | "LANDS_LINE"> {
  return unwritten("act_lands");
}

export function co_trees(st: State): PrintsStatus<number> {
  return unwritten("co_trees");
}

export function co_heads(st: State, arg1: string, ...args: string[]): Prints {
  return unwritten("co_heads");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_census(st: State & Voice): Sets<"CO_TREES" | "CO_WT_ALL" | "CO_WT_MERGED"> {
  return unwritten("co_census");
}

export function co_kept_said(st: State): Prints {
  return unwritten("co_kept_said");
}

export function co_undo_say(st: State): Prints {
  return unwritten("co_undo_say");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_worktrees(st: State & Voice): Sets<"WT_LINE"> {
  return unwritten("act_worktrees");
}

export function co_host_branch(st: State): Sets<"HOST_LINE"> {
  return unwritten("co_host_branch");
}

export function act_prune(st: State, arg1 = ""): Sets<"PRUNE_LINE"> {
  return unwritten("act_prune");
}

export function co_poker(st: State): Prints {
  return unwritten("co_poker");
}

export function co_hand_holds(st: State): Sets<"CO_HH_LINE"> {
  return unwritten("co_hand_holds");
}

export function co_hand_acts(st: State): Sets<"CO_HA_LINES"> {
  return unwritten("co_hand_acts");
}

export function co_hand_acts_section(st: State): Prints {
  return unwritten("co_hand_acts_section");
}

export function co_hand_holds_last(st: State): Acts {
  return unwritten("co_hand_holds_last");
}

export function co_matrix_settle(st: State): Sets<"CO_MX_LINES"> {
  return unwritten("co_matrix_settle");
}

export function co_scorecard(st: State): Sets<"CO_SC_LINES"> {
  return unwritten("co_scorecard");
}

export function co_reviews_prepare(st: State, mode: string): SetsStatus<"CO_RV_LINE"> {
  return unwritten("co_reviews_prepare");
}

export function co_reviews_publish(st: State): SetsStatus<"CO_RV_LINE"> {
  return unwritten("co_reviews_publish");
}

export function co_iso_secs(st: State, text: string): Prints {
  return unwritten("co_iso_secs");
}

export function co_window_start(st: State): Prints {
  return unwritten("co_window_start");
}

export function co_governed_rows(st: State, from: string): Prints {
  return unwritten("co_governed_rows");
}

export function co_governed(st: State): Sets<"CO_GOV_LINES"> {
  return unwritten("co_governed");
}

export function co_orphans(st: State, run: string): Prints {
  return unwritten("co_orphans");
}

export function tmp_count(st: State): Prints {
  return unwritten("tmp_count");
}

export function _co_tmp_owner(st: State, base: string): Prints {
  return unwritten("_co_tmp_owner");
}

export function _co_tmp_scratch(st: State, s: string): Sets<"CO_SCRATCH_KEPT"> {
  return unwritten("_co_tmp_scratch");
}

export function _co_scratch_dead(st: State, live: string): Sets<"CO_SCRATCH_GONE"> {
  return unwritten("_co_scratch_dead");
}

export function _co_bound_here(st: State): StatusOnly {
  return unwritten("_co_bound_here");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_tmp(st: State & Voice): Sets<"TMP_LINE"> {
  return unwritten("act_tmp");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_disengage(st: State & Voice): Acts {
  return unwritten("act_disengage");
}

export function co_deferrals(st: State): PrintsStatus<0 | 2> {
  return unwritten("co_deferrals");
}

export function co_requirements(st: State): Prints {
  return unwritten("co_requirements");
}

export function co_issues(st: State): SetsStatus<"CO_ISS_DONE" | "CO_ISS_LEFT" | "CO_ISS_PART" | "CO_ISS_WHY", 0 | 1 | 2> {
  return unwritten("co_issues");
}

export function co_issues_line(st: State, run: string): Prints {
  return unwritten("co_issues_line");
}

export function co_issues_close(st: State): Prints {
  return unwritten("co_issues_close");
}

export function co_inherited(st: State): SetsStatus<"CO_INHERITED" | "CO_REQ", number> {
  return unwritten("co_inherited");
}

export function co_carried(st: State): PrintsStatus<number> {
  return unwritten("co_carried");
}

export function co_settled_ids(st: State): Prints {
  return unwritten("co_settled_ids");
}

export function co_unsettled(st: State, lines: string): Prints {
  return unwritten("co_unsettled");
}

export function co_settle(st: State): Sets<"CO_CARRIED" | "CO_DEFER" | "CO_SETTLED"> {
  return unwritten("co_settle");
}

export function co_cont_settled(st: State, ids: string): PrintsStatus<number> {
  return unwritten("co_cont_settled");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_cont_unsettle(st: State & Voice): Sets<"CO_DROPPED"> {
  return unwritten("co_cont_unsettle");
}

export function co_cont_has_heading(st: State, heading: string): StatusOnly<number> {
  return unwritten("co_cont_has_heading");
}

export function co_cont_has_deferrals(st: State): StatusOnly<number> {
  return unwritten("co_cont_has_deferrals");
}

export function co_deferrals_section(st: State): Prints {
  return unwritten("co_deferrals_section");
}

export function co_cont_missing(st: State): Prints {
  return unwritten("co_cont_missing");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_cont_write(st: State & Voice, heading: string, text: string, lines: string): Acts {
  return unwritten("co_cont_write");
}

export function co_added_phrase(st: State, lines: string): Prints {
  return unwritten("co_added_phrase");
}

export function co_added_ids(st: State, lines: string): Prints {
  return unwritten("co_added_ids");
}

export function co_cont_missing_under(st: State, heading: string, prefix: string, wanted_lines: string, given: { readonly CO_UNFENCED?: string } = {}): Prints {
  return unwritten("co_cont_missing_under");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_cont_sections(st: State & Voice, mode: string): Sets<"CO_SEC_MSG"> {
  return unwritten("co_cont_sections");
}

export function co_landings_section(st: State): Prints {
  return unwritten("co_landings_section");
}

export function co_hand_holds_section(st: State): Prints {
  return unwritten("co_hand_holds_section");
}

export function co_scorecard_section(st: State): Prints {
  return unwritten("co_scorecard_section");
}

export function co_governed_section(st: State): Prints {
  return unwritten("co_governed_section");
}

export function co_inherited_section(st: State): PrintsStatus<0 | 2> {
  return unwritten("co_inherited_section");
}

export function co_task_count(st: State): PrintsStatus<number> {
  return unwritten("co_task_count");
}

export function co_reviews_text(st: State): Prints {
  return unwritten("co_reviews_text");
}

/** Can end the program with 2, a code worked out as it runs. */
export function continuation_template(st: State & Voice): Acts {
  return unwritten("continuation_template");
}

export function co_owed_line(st: State): Prints {
  return unwritten("co_owed_line");
}

export function co_cont_hh_none(st: State): StatusOnly {
  return unwritten("co_cont_hh_none");
}

export function co_rows_sent(st: State): PrintsStatus<number> {
  return unwritten("co_rows_sent");
}

export function co_cont_owner(st: State): Prints {
  return unwritten("co_cont_owner");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_continuation(st: State & Voice): Sets<"CONT_LINE"> {
  return unwritten("act_continuation");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_continuation_write(st: State & Voice): Sets<"CONT_LINE" | "CO_CARRIED" | "CO_DEFER"> {
  return unwritten("act_continuation_write");
}

export function epic_adrs_value(st: State): Prints {
  return unwritten("epic_adrs_value");
}

export function epic_adrs(st: State): Prints {
  return unwritten("epic_adrs");
}

export function epic_adrs_cell(st: State): PrintsStatus {
  return unwritten("epic_adrs_cell");
}

export function epic_row_missing(st: State): Prints {
  return unwritten("epic_row_missing");
}

export function co_epic_branch(st: State): Prints {
  return unwritten("co_epic_branch");
}

export function co_shipped_sha(st: State, arg1 = ""): Prints {
  return unwritten("co_shipped_sha");
}

/** Can end the program with 2, a code worked out as it runs. */
export function epic_row(st: State & Voice): Acts {
  return unwritten("epic_row");
}

export function co_epic_print(st: State): Prints {
  return unwritten("co_epic_print");
}

export function co_delivered_words(st: State): Prints {
  return unwritten("co_delivered_words");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_close_facts(st: State & Voice): Acts {
  return unwritten("co_close_facts");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_close_step8(st: State & Voice): Sets<"CO_STEP8_KEPT"> {
  return unwritten("co_close_step8");
}

export function co_walls_ask(st: State, wall: (st: State, ...args: string[]) => StatusOnly, ...args: string[]): StatusOnly<0 | 1 | 9> {
  return unwritten("co_walls_ask");
}

export function co_deploy_value(st: State, deployed: string): Prints {
  return unwritten("co_deploy_value");
}

export function co_deploy_judge(st: State): Sets<"CO_DEPLOY_NAMED" | "CO_DEPLOY_SAYS" | "CO_DEPLOY_WHY" | "CO_TARGET"> {
  return unwritten("co_deploy_judge");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_close_step9(st: State & Voice): Sets<"CO_DELIVERED" | "CO_DELIVERED_AT"> {
  return unwritten("co_close_step9");
}

export function co_handoff_where(st: State): Sets<"CO_HO_CLOCK" | "CO_HO_FILE" | "CO_HO_REL" | "CO_HO_WRITTEN"> {
  return unwritten("co_handoff_where");
}

export function co_handoff_closed(st: State): StatusOnly {
  return unwritten("co_handoff_closed");
}

export function co_handoff_write(st: State): StatusOnly {
  return unwritten("co_handoff_write");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_close_handoff(st: State & Voice): Acts {
  return unwritten("co_close_handoff");
}

export function gate_ask(st: State, plan: string, sid: string, step = ""): SetsStatus<"GATE_ERR" | "GATE_LINE" | "GATE_RC", 0 | 9> {
  return unwritten("gate_ask");
}

/** Can end the program with 2, a code worked out as it runs. */
export function gate_dry_run(st: State & Voice): Acts {
  return unwritten("gate_dry_run");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_parked_wt_line(st: State & Voice): Acts {
  return unwritten("co_parked_wt_line");
}

export function presence_missing(st: State): Prints {
  return unwritten("presence_missing");
}

export function facts_judge(st: State): Sets<"FACTS_HEAD" | "FACTS_LINES" | "FACTS_RC" | "FACTS_SAYS" | "FACTS_WHY"> {
  return unwritten("facts_judge");
}

export function co_run_name(st: State): Prints {
  return unwritten("co_run_name");
}

export function co_facts_says(st: State, arg1: string): Prints {
  return unwritten("co_facts_says");
}

export function co_owed_other(st: State): Sets<"CO_OWED_WHY"> {
  return unwritten("co_owed_other");
}

export function co_instructions(st: State): Sets<"CO_INSTRUCT_WHY"> {
  return unwritten("co_instructions");
}

export function gate_preflight(st: State): Sets<"PREFLIGHT_ERR" | "PREFLIGHT_LINE" | "PREFLIGHT_RC"> {
  return unwritten("gate_preflight");
}

/** Can end the program with 2, a code worked out as it runs. */
export function act_archive(st: State & Voice): Sets<"ARCHIVED_LINE" | "ARCHIVED_OUT"> {
  return unwritten("act_archive");
}

export function co_archive_preview(st: State): Prints {
  return unwritten("co_archive_preview");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_lift_seal(st: State & Voice): Acts {
  return unwritten("co_lift_seal");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_close_archived(st: State & Voice, log: string): Acts {
  return unwritten("co_close_archived");
}

/** Takes the place of reader_events while co_close_archived runs. */
export function co_close_archived__reader_events(st: State, plan: string): PrintsStatus<number> {
  return unwritten("co_close_archived__reader_events");
}

/** Can end the program with 2, a code worked out as it runs. */
export function do_check(st: State & Voice): Sets<"CK_DROP" | "CO_CARRIED" | "CO_DEFER" | "CO_LANDS" | "MISSING"> {
  return unwritten("do_check");
}

export function co_pause_after_wipe(st: State): Acts {
  return unwritten("co_pause_after_wipe");
}

/** Can end the program with 2, a code worked out as it runs. */
export function do_run(st: State & Voice): Sets<"CO_LANDS" | "CO_LANDS_BAD" | "LANDS_LINE" | "MERGE_LINE" | "MISSING" | "NOW" | "WT_LINE"> {
  return unwritten("do_run");
}

export function co_say_archived(st: State): Prints {
  return unwritten("co_say_archived");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_archive_tail(st: State & Voice): Sets<"CO_LOG"> {
  return unwritten("co_archive_tail");
}

/** Can end the program with 2, a code worked out as it runs. */
export function co_archive_finish(st: State & Voice): Sets<"CO_DELIVERED" | "CO_DELIVERED_AT" | "CO_DEPLOY_FIELDS"> {
  return unwritten("co_archive_finish");
}

export function co_deliver_notice(st: State): Acts {
  return unwritten("co_deliver_notice");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
