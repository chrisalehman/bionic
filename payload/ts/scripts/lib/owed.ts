// payload/scripts/lib/owed.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function owed_register(st: State, root: string, plan: string): PrintsStatus {
  return unwritten("owed_register");
}

export function owed_file(st: State, given: { readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): PrintsStatus {
  return unwritten("owed_file");
}

export function _owed_at(st: State, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): SetsStatus<"_OWED_F" | "_OWED_P" | "_OWED_R"> {
  return unwritten("_owed_at");
}

export function _owed_run(st: State, root: string, plan: string): SetsStatus<"_OWED_F" | "_OWED_P"> {
  return unwritten("_owed_run");
}

export function finding_owed_key(st: State, record: string): Prints {
  return unwritten("finding_owed_key");
}

export function _owed_key_ok(st: State, key: string): StatusOnly {
  return unwritten("_owed_key_ok");
}

export function owed_key(st: State, key: string): Prints {
  return unwritten("owed_key");
}

export function _owed_clean(st: State, value: string): Prints {
  return unwritten("_owed_clean");
}

export function owed_now(st: State): PrintsStatus<number> {
  return unwritten("owed_now");
}

export function _owed_dir_ok(st: State, arg1: string): StatusOnly {
  return unwritten("_owed_dir_ok");
}

export function _owed_lines(st: State): PrintsStatus<number> {
  return unwritten("_owed_lines");
}

export function _owed_last(st: State, key: string): PrintsStatus<number> {
  return unwritten("_owed_last");
}

export function _owed_act(st: State, f: string, at = "", key = "", r = "", ...args: string[]): SetsStatus<"_OWED_OPENED", 0 | 1 | 2> {
  return unwritten("_owed_act");
}

export function _owed_round(st: State, arg1: string): Prints {
  return unwritten("_owed_round");
}

export function owed_reply_line(st: State, answers: string): PrintsStatus<number> {
  return unwritten("owed_reply_line");
}

export function owed_numbers(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_numbers");
}

export function decision_next(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("decision_next");
}

export function owed_open(st: State, arg1: string, arg2: string, arg3: string, key: string, arg5: string, arg6 = "", arg7 = "", given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): SetsStatus<"OWED_PROMPT", number> {
  return unwritten("owed_open");
}

/** Takes the place of _log_put while owed_open runs. */
export function owed_open___log_put(st: State, ...args: string[]): StatusOnly<number> {
  return unwritten("owed_open___log_put");
}

export function owed_question(st: State, key: string, plan = "", root = "", given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string } = {}): PrintsStatus {
  return unwritten("owed_question");
}

export function owed_said(st: State, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}, ...args: string[]): PrintsStatus {
  return unwritten("owed_said");
}

export function owed_answers_of(st: State, key: string, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_answers_of");
}

export function owed_drawn(st: State, key: string, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_drawn");
}

export function owed_approved(st: State, plan: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("owed_approved");
}

export function owed_approved_keep(st: State, plan: string, cksum: string, approving: string): StatusOnly {
  return unwritten("owed_approved_keep");
}

export function owed_plan_rows(st: State, plan: string): PrintsStatus<number> {
  return unwritten("owed_plan_rows");
}

export function owed_close(st: State, key: string, by: string, at = "", msg = "", given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): StatusOnly<0 | 1 | 2> {
  return unwritten("owed_close");
}

export function _owed_list(st: State): PrintsStatus<number> {
  return unwritten("_owed_list");
}

export function owed_lines(st: State, plan = "", root = "", given: { readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): PrintsStatus<number> {
  return unwritten("owed_lines");
}

export function owed_list(st: State, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): PrintsStatus<number> {
  return unwritten("owed_list");
}

export function owed_rounds(st: State, key_ERE: string, plan = "", root = "", given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string } = {}): PrintsStatus<number> {
  return unwritten("owed_rounds");
}

export function owed_stops(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("owed_stops");
}

export function owed_approved_ready(st: State, key = ""): PrintsStatus<number> {
  return unwritten("owed_approved_ready");
}

export function owed_approval_answers(st: State, name: string): Prints {
  return unwritten("owed_approval_answers");
}

export function owed_closer(st: State, k: string): PrintsStatus {
  return unwritten("owed_closer");
}

export function owed_closer_kinds(st: State): Prints {
  return unwritten("owed_closer_kinds");
}

export function owed_never_covered(st: State, arg1: string): PrintsStatus {
  return unwritten("owed_never_covered");
}

export function _owed_words(st: State, arg1: string, arg2: string): PrintsStatus {
  return unwritten("_owed_words");
}

export function owed_waiting(st: State, plan: string): PrintsStatus<number> {
  return unwritten("owed_waiting");
}

export function owed_standing(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("owed_standing");
}

export function _owed_covered(st: State, key: string): StatusOnly {
  return unwritten("_owed_covered");
}

export function owed_standing_asked(st: State, n: string, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_standing_asked");
}

export function owed_permit(st: State, arg1: string, plan: string): PrintsStatus<number> {
  return unwritten("owed_permit");
}

export function owed_list_plan(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_list_plan");
}

export function _owed_store_for(st: State, plan: string, root: string): SetsStatus<"_OWED_F" | "_OWED_P"> {
  return unwritten("_owed_store_for");
}

export function owed_answer(st: State, key: string, word: string, event: string, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string } = {}): StatusOnly<0 | 1 | 2> {
  return unwritten("owed_answer");
}

export function _owed_answers(st: State): PrintsStatus<number> {
  return unwritten("_owed_answers");
}

export function owed_answers(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_answers");
}

export function owed_answer_of(st: State, key: string, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_answer_of");
}

export function ask_waits_on(st: State, key: string, plan = "", root = "", given: { readonly OWED_DECISIONS_OF?: string } = {}): Prints {
  return unwritten("ask_waits_on");
}

export function _owed_settled(st: State, key: string, plan: string, root: string): PrintsStatus {
  return unwritten("_owed_settled");
}

export function owed_findings_settled(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("owed_findings_settled");
}

export function _owed_findings_settled_made(st: State, arg1 = "", arg2 = ""): PrintsStatus<number> {
  return unwritten("_owed_findings_settled_made");
}

export function owed_findings_said(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("owed_findings_said");
}

export function owed_budget_row(st: State, key: string, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_budget_row");
}

export function owed_settle(st: State, plan: string, root: string): Acts {
  return unwritten("owed_settle");
}

export function owed_decisions(st: State, plan: string): PrintsStatus<number> {
  return unwritten("owed_decisions");
}

export function owed_refused(st: State, plan: string, words = ""): PrintsStatus<number> {
  return unwritten("owed_refused");
}

export function owed_unanswered(st: State, input: string | undefined, plan: string): PrintsStatus<number> {
  return unwritten("owed_unanswered");
}

export function owed_held_by(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("owed_held_by");
}

export function _owed_held_by_made(st: State, arg1 = "", arg2 = ""): PrintsStatus<number> {
  return unwritten("_owed_held_by_made");
}

export function owed_decisions_read(st: State, plan: string): SetsStatus<"OWED_DECISIONS" | "OWED_DECISIONS_OF", number> {
  return unwritten("owed_decisions_read");
}

export function owed_review_act(st: State, q: string, plan: string, root: string): PrintsStatus<0 | 1 | 3> {
  return unwritten("owed_review_act");
}

export function _owed_review_facts(st: State, plan = "", question = "", root = ""): PrintsStatus<number> {
  return unwritten("_owed_review_facts");
}

export function owed_reading_act(st: State, ...args: string[]): Prints {
  return unwritten("owed_reading_act");
}

export function owed_review_said(st: State, ...args: string[]): PrintsStatus {
  return unwritten("owed_review_said");
}

export function _owed_hold_waits(st: State, plan: string, root: string): Prints {
  return unwritten("_owed_hold_waits");
}

export function owed_unsent(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("owed_unsent");
}

export function owed_send(st: State, key_prefix = "", given: { readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): Acts {
  return unwritten("owed_send");
}

export function owed_resend(st: State, asks: string, given: { readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): Acts {
  return unwritten("owed_resend");
}

export function _owed_repeat(st: State): Sets<"_OWED_FIRST" | "_OWED_MAX"> {
  return unwritten("_owed_repeat");
}

export function _owed_events(st: State): PrintsStatus<number> {
  return unwritten("_owed_events");
}

export function owed_sends(st: State, plan: string, root: string): PrintsStatus<number> {
  return unwritten("owed_sends");
}

export function _owed_push(st: State, key_prefix: string, asks: string): Acts {
  return unwritten("_owed_push");
}

export function owed_unheard(st: State, arg1 = "", arg2 = ""): PrintsStatus {
  return unwritten("owed_unheard");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
