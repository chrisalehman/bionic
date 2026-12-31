// payload/scripts/lib/acts.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function acts_row(st: State, name: string): SetsStatus<"ACTS_KIND" | "ACTS_QUESTION" | "ACTS_UNDO"> {
  return unwritten("acts_row");
}

export function _acts_rows(st: State, arg1: string): Sets<"ACTS_BAD" | "ACTS_TABLE" | "_ACTS_OWN"> {
  return unwritten("_acts_rows");
}

export function _acts_own(st: State, segment_line: string): SetsStatus<"_ACTS_NAME" | "_ACTS_OBJECT"> {
  return unwritten("_acts_own");
}

export function acts_undo(st: State, row: string, given: { readonly ACTS_QUOTED?: string } = {}, ...args: string[]): PrintsStatus {
  return unwritten("acts_undo");
}

export function acts_names(st: State, arg1: string): Prints {
  return unwritten("acts_names");
}

export function acts_key(st: State, name: string): Sets<"ACTS_KEY"> {
  return unwritten("acts_key");
}

export function acts_never_covered(st: State): Prints {
  return unwritten("acts_never_covered");
}

export function acts_screen(st: State, text: string): SetsStatus<"ACTS_BAD" | "_ACTS_OWN_OF"> {
  return unwritten("acts_screen");
}

export function acts_seen(st: State, arg1: string): SetsStatus<"ACTS_SEEN"> {
  return unwritten("acts_seen");
}

export function _acts_screened(st: State, t: string, f = ""): SetsStatus<"ACTS_HOST_RE"> {
  return unwritten("_acts_screened");
}

export function _acts_listed(st: State, text: string, seen: string): SetsStatus<"_ACTS_SET" | "_ACTS_WORD"> {
  return unwritten("_acts_listed");
}

export function acts_call(st: State, segment_line: string): SetsStatus<"ACTS_ARGS" | "ACTS_SCRIPT" | "ACTS_VERB"> {
  return unwritten("acts_call");
}

export function _acts_bionic(st: State): SetsStatus<"ACTS_UNKNOWN" | "ACTS_VERB" | "_ACTS_NAME" | "_ACTS_OBJECT"> {
  return unwritten("_acts_bionic");
}

export function acts_scope(st: State, arg1: string, arg2: string): Prints {
  return unwritten("acts_scope");
}

export function acts_permit(st: State, words: string, arg2?: string, arg3?: string, arg4?: string, arg5?: string): SetsStatus<"ACTS_P_SAYS" | "ACTS_P_WHY"> {
  return unwritten("acts_permit");
}

export function acts_lead(st: State): StatusOnly {
  return unwritten("acts_lead");
}

export function _acts_placed(st: State): SetsStatus<"ACTS_LEAD", 0 | 2> {
  return unwritten("_acts_placed");
}

export function _acts_ref(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("_acts_ref");
}

export function _acts_branch(st: State): Sets<"ACTS_BRANCH"> {
  return unwritten("_acts_branch");
}

export function _acts_push(st: State): Sets<"ACTS_BRANCH" | "_ACTS_NAME" | "_ACTS_OBJECT"> {
  return unwritten("_acts_push");
}

export function _acts_sent(st: State): StatusOnly {
  return unwritten("_acts_sent");
}

export function _acts_git(st: State, segment_line: string): SetsStatus<"_ACTS_NAME" | "_ACTS_OBJECT", 0 | 1 | 2> {
  return unwritten("_acts_git");
}

export function _acts_merge(st: State): Sets<"_ACTS_PR"> {
  return unwritten("_acts_merge");
}

export function acts_published(st: State, request: string): SetsStatus<"ACTS_HEAD"> {
  return unwritten("acts_published");
}

export function _acts_rides(st: State): Sets<"_ACTS_OBJECT"> {
  return unwritten("_acts_rides");
}

export function acts_yes(st: State, plan: string, commit: string, tag: string): StatusOnly<number> {
  return unwritten("acts_yes");
}

export function _acts_host(st: State, segment_line: string): SetsStatus<"_ACTS_COMMIT" | "_ACTS_MERGE" | "_ACTS_NAME" | "_ACTS_OBJECT" | "_ACTS_PR", 0 | 1 | 2> {
  return unwritten("_acts_host");
}

export function _acts_unread(st: State, segment_line: string): SetsStatus<"ACTS_SEEN" | "_ACTS_NAME" | "_ACTS_OBJECT"> {
  return unwritten("_acts_unread");
}

export function _acts_val(st: State, word: string): SetsStatus<"_ACTS_V"> {
  return unwritten("_acts_val");
}

export function _acts_var(st: State, arg1: string): Sets<"_ACTS_LATER" | "_ACTS_VARS"> {
  return unwritten("_acts_var");
}

export function _acts_fed(st: State): Sets<"_ACTS_FED"> {
  return unwritten("_acts_fed");
}

export function _acts_seg(st: State, segment_line: string): StatusOnly {
  return unwritten("_acts_seg");
}

export function _acts_launch(st: State, l: string, t: string): StatusOnly {
  return unwritten("_acts_launch");
}

export function _acts_arms(st: State, ...args: string[]): SetsStatus<"_ACTS_MOVED"> {
  return unwritten("_acts_arms");
}

export function _acts_arm(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("_acts_arm");
}

export function _acts_again(st: State, arg1: string): SetsStatus<"GIT_ARGV_REST"> {
  return unwritten("_acts_again");
}

export function _acts_text(st: State, text: string, arms?: string): StatusOnly {
  return unwritten("_acts_text");
}

export function acts_ask(st: State, arg1: string, segs?: string): SetsStatus<"ACTS_ASKS" | "ACTS_LEAD" | "ACTS_PERMIT" | "ACTS_REFUSED" | "ACTS_SAY" | "ACTS_UNKNOWN" | "ACTS_UNNAMED" | "ACTS_UNREAD"> {
  return unwritten("acts_ask");
}

export function _acts_cited(st: State): SetsStatus<"ACTS_PERMIT" | "ACTS_REFUSED" | "ACTS_SAID"> {
  return unwritten("_acts_cited");
}

export function _acts_settings(st: State): SetsStatus<"_ACTS_NAME" | "_ACTS_OBJECT"> {
  return unwritten("_acts_settings");
}

export function acts_ask_write(st: State, Write: string, file: string): SetsStatus<"ACTS_ASKS"> {
  return unwritten("acts_ask_write");
}

export function _acts_setting(st: State): Sets<"CONFIG_VALUE" | "_ACTS_OBJECT"> {
  return unwritten("_acts_setting");
}

export function acts_fold_ask(st: State, arg1 = ""): Sets<"ACTS_NUM"> {
  return unwritten("acts_fold_ask");
}

export function acts_wall_write(st: State): StatusOnly<0 | 2 | 3> {
  return unwritten("acts_wall_write");
}

export function acts_whole(st: State): StatusOnly<0 | 2> {
  return unwritten("acts_whole");
}

export function _acts_add(st: State): Sets<"ACTS_ASKS" | "say"> {
  return unwritten("_acts_add");
}

export function _acts_asked_file(st: State): SetsStatus<"_ACTS_AF"> {
  return unwritten("_acts_asked_file");
}

export function acts_asked_open(st: State, given: { readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): StatusOnly {
  return unwritten("acts_asked_open");
}

export function _acts_event(st: State, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("_acts_event");
}

export function acts_record_asked(st: State, use: string, by: string, cmd: string, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): StatusOnly {
  return unwritten("acts_record_asked");
}

export function acts_record_past(st: State, asker: string, arg2: string, ran: string, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): StatusOnly {
  return unwritten("acts_record_past");
}

export function acts_asker(st: State): Sets<"ACTS_BY" | "ACTS_USE"> {
  return unwritten("acts_asker");
}

export function acts_ran(st: State): StatusOnly<number> {
  return unwritten("acts_ran");
}

export function _acts_raise(st: State, plan: string, allowance: string, to: string, adds: string, via: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_acts_raise");
}

export function acts_put(st: State & Voice, arg1: string): Acts {
  return unwritten("acts_put");
}

export function acts_permitted(st: State): SetsStatus<"ACTS_OFF", 0 | 2> {
  return unwritten("acts_permitted");
}

export function acts_past(st: State, ran: string): Acts {
  return unwritten("acts_past");
}

export function acts_worded(st: State, ...args: string[]): StatusOnly {
  return unwritten("acts_worded");
}

export function _acts_plain(st: State, ...args: string[]): Sets<"_ACTS_T"> {
  return unwritten("_acts_plain");
}

export function _acts_typed_at(st: State, arg1: string, arg2: string): Sets<"_ACTS_TF"> {
  return unwritten("_acts_typed_at");
}

export function acts_typed(st: State, command: string): Acts {
  return unwritten("acts_typed");
}

export function acts_typed_past(st: State): Acts {
  return unwritten("acts_typed_past");
}

export function acts_word(st: State, ...args: string[]): PrintsSets<"ACTS_WORD_SAID", 0 | 1> {
  return unwritten("acts_word");
}

export function _acts_typed_in(st: State, call: string): PrintsStatus<number> {
  return unwritten("_acts_typed_in");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
