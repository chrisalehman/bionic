// hooks/poker/proof.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Handed, State } from "../../state.ts";

export function deferral_fold(st: State, text: string): PrintsStatus<number> {
  return unwritten("deferral_fold");
}

export function poker_one_line(st: State, text: string): Prints {
  return unwritten("poker_one_line");
}

export function deferral_escape(st: State, folded_sentence: string): Prints {
  return unwritten("deferral_escape");
}

export function proof_brief_calls(st: State, plan: string, reader: string): PrintsStatus<number> {
  return unwritten("proof_brief_calls");
}

export function proof_finding_unsaid(st: State, record_name: string, proof_findings_lines: string): PrintsStatus {
  return unwritten("proof_finding_unsaid");
}

export function poker_note_make(st: State): PrintsStatus<number> {
  return unwritten("poker_note_make");
}

export function poker_note_said(st: State, note: string, r: string): Prints {
  return unwritten("poker_note_said");
}

export function poker_hold_make(st: State): SetsStatus<"POKER_HOLD", number> {
  return unwritten("poker_hold_make");
}

export async function poker_held(st: State, lines: Handed, ...args: string[]): Later<PrintsStatus<number>> {
  return unwritten("poker_held");
}

/** Takes the place of _log_put while poker_held runs. */
export function poker_held___log_put(st: State, ...args: string[]): StatusOnly<number> {
  return unwritten("poker_held___log_put");
}

export function poker_hold_put(st: State): StatusOnly<number> {
  return unwritten("poker_hold_put");
}

export function poker_then(st: State, ...args: string[]): Acts {
  return unwritten("poker_then");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_held(st: State & Voice, lines: Handed, verb: string): Later<Ends> {
  return unwritten("poker_verb_held");
}

export function review_readings(st: State, plan: string): PrintsStatus<number> {
  return unwritten("review_readings");
}

export function waive_owed_findings(st: State, readings: string, arg2: string, arg3: string, arg4: string): Acts {
  return unwritten("waive_owed_findings");
}

export function proof_owed(st: State, open: string, ...args: string[]): Acts {
  return unwritten("proof_owed");
}

export function finding_ask_open(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string, arg6 = ""): Acts {
  return unwritten("finding_ask_open");
}

export function carry_owed_key(st: State, record: string): Prints {
  return unwritten("carry_owed_key");
}

export function release_deferrals(st: State, plan: string, cl: string): PrintsStatus<0 | 2> {
  return unwritten("release_deferrals");
}

export function proof_spellings(st: State, input: string): Prints {
  return unwritten("proof_spellings");
}

export function record_form(st: State, repo: string, record: string, question: string): Prints {
  return unwritten("record_form");
}

export function proof_verdicts(st: State, arg1: string): PrintsStatus {
  return unwritten("proof_verdicts");
}

export function proof_row_verdicts(st: State, record: string): Prints {
  return unwritten("proof_row_verdicts");
}

export function walk_head(st: State, record: string, repository: string, working_head: string): PrintsStatus {
  return unwritten("walk_head");
}

export function walk_settle(st: State, input: string | undefined, plan: string, ev: string): SetsStatus<"WALK_DONE"> {
  return unwritten("walk_settle");
}

export function walk_register(st: State, plan: string, real: string, rel: string, working_head: string, repository: string): SetsStatus<"WALK_HEAD" | "WALK_WHY"> {
  return unwritten("walk_register");
}

/** Can end the program with 1, 2. */
export function walk_append(st: State & Voice): StatusOnly<number> {
  return unwritten("walk_append");
}

export function walk_recorded(st: State, plan: string, arg2: string): Prints {
  return unwritten("walk_recorded");
}

export function walk_said(st: State, arg1: string): Prints {
  return unwritten("walk_said");
}

export function _walk_ids(st: State, arg1: string): Prints {
  return unwritten("_walk_ids");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_approve(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_approve");
}

/** Can end the program with 1. */
export function approval_one_field(st: State, ...args: string[]): Acts {
  return unwritten("approval_one_field");
}

/** Can end the program with 1. */
export function approval_who(st: State): Sets<"AP_WHO"> {
  return unwritten("approval_who");
}

/** Can end the program with 0, 1. */
export function approve_unasked(st: State): Ends {
  return unwritten("approve_unasked");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_put(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_put");
}

/** Can end the program with 1, 2. */
export async function put_design_asked(st: State): Later<Acts> {
  return unwritten("put_design_asked");
}

export async function put_design_ask(st: State & Voice, arg1 = "", ...args: string[]): Later<StatusOnly<number>> {
  return unwritten("put_design_ask");
}

/** Can end the program with 1. */
export function put_checked(st: State, step: string, name: string, not_done: string): Acts {
  return unwritten("put_checked");
}

/** Can end the program with 2. */
export function approve_copy_said(st: State & Voice, key = "", repo = "", plan = ""): Acts {
  return unwritten("approve_copy_said");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_plan_amend(st: State & Voice): Ends {
  return unwritten("poker_verb_plan_amend");
}

/** Can end the program with 1, 2, 3. */
export function amend_read(st: State & Voice): Sets<"AM_FIELDS" | "AM_KEPT"> {
  return unwritten("amend_read");
}

export function approval_keep(st: State, ...args: string[]): StatusOnly {
  return unwritten("approval_keep");
}

/** Can end the program with 0. */
export function approve_done(st: State & Voice): Ends {
  return unwritten("approve_done");
}

/** Can end the program with 0, 1, 2, 3. */
export async function approve_lines(st: State & Voice): Later<Ends> {
  return unwritten("approve_lines");
}

/** Can end the program with 0, 1, 2. */
export function approve_undo(st: State & Voice): Ends {
  return unwritten("approve_undo");
}

/** Can end the program with 0, 1, 2. */
export function raise_lines(st: State & Voice): Ends {
  return unwritten("raise_lines");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_override(st: State & Voice): Ends {
  return unwritten("poker_verb_override");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_bypass(st: State & Voice): Ends {
  return unwritten("poker_verb_bypass");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_end(st: State & Voice): Ends {
  return unwritten("poker_verb_end");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_reopen(st: State & Voice): Ends {
  return unwritten("poker_verb_reopen");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_instruct(st: State & Voice): Ends {
  return unwritten("poker_verb_instruct");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_standing(st: State & Voice): Ends {
  return unwritten("poker_verb_standing");
}

/** Can end the program with 1, 2. */
export function pf_append(st: State): StatusOnly<number> {
  return unwritten("pf_append");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_proof_add(st: State & Voice): Ends {
  return unwritten("poker_verb_proof_add");
}

export function _pf_drop(st: State): Acts {
  return unwritten("_pf_drop");
}

/** Can end the program with 1, 2. */
export function waive_write(st: State, criterion: string, by: string, why: string, rerun: string): Acts {
  return unwritten("waive_write");
}

/** Can end the program with 0, 1, 2, 3. */
export function waive_criterion(st: State & Voice): StatusOnly {
  return unwritten("waive_criterion");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_waive(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_waive");
}

/** Can end the program with 0, 1, 2, 3. */
export function waive_lines(st: State & Voice): Ends {
  return unwritten("waive_lines");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_finding_move(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_finding_move");
}

/** Can end the program with 1, 2. */
export function finding_stand(st: State & Voice, field = ""): Acts {
  return unwritten("finding_stand");
}

/** Can end the program with 0, 1, 2, 3. */
export function finding_move_lines(st: State & Voice): Ends {
  return unwritten("finding_move_lines");
}

/** Can end the program with 1, 2, 3. */
export function finding_disposition(st: State & Voice, given: { readonly OWED_SID?: string } = {}): Sets<"DSP_BY" | "DSP_DOCS" | "DSP_EV" | "DSP_EVT" | "DSP_FID" | "DSP_GOT" | "DSP_H" | "DSP_LINE" | "DSP_MV" | "DSP_N" | "DSP_P" | "DSP_Q" | "DSP_R" | "DSP_READS" | "DSP_ROWS" | "DSP_RX" | "DSP_S" | "DSP_SAID" | "DSP_SET" | "DSP_STAND" | "DSP_STATE" | "DSP_STATED" | "DSP_T" | "DSP_W"> {
  return unwritten("finding_disposition");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_release_check(st: State & Voice): Ends {
  return unwritten("poker_verb_release_check");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_regression_run(st: State & Voice): Ends {
  return unwritten("poker_verb_regression_run");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_record_check(st: State & Voice): Ends {
  return unwritten("poker_verb_record_check");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
