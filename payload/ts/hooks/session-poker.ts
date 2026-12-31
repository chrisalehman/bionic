// hooks/session-poker.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function poker_owed_close(st: State, root: string, key: string, by: string, message = ""): Acts {
  return unwritten("poker_owed_close");
}

export function say(st: State, arg1: string): Prints {
  return unwritten("say");
}

export function die(st: State, arg1: string): Sets<"DIE_SAID"> {
  return unwritten("die");
}

export function run_line(st: State, arg1: string): Sets<"RUN_SAID"> {
  return unwritten("run_line");
}

export function die_run(st: State, arg1: string, arg2: string): Acts {
  return unwritten("die_run");
}

export function run_last(st: State, arg1: string): Acts {
  return unwritten("run_last");
}

/** Can end the program with 1, 2. */
export function poker_unread(st: State, arg1: string, arg2: string, exit = ""): Ends {
  return unwritten("poker_unread");
}

/** Can end the program with 1, 2. */
export function poker_fold_unread(st: State, ...args: string[]): Ends {
  return unwritten("poker_fold_unread");
}

/** Can end the program with 1, 2. */
export function poker_unwritten(st: State, arg1: string, arg2: string, exit = ""): Ends {
  return unwritten("poker_unwritten");
}

/** Can end the program with 2, 3. */
export function poker_unloaded(st: State, arg1: string, arg2: string, exit = ""): Ends {
  return unwritten("poker_unloaded");
}

/** Can end the program with 2, 3. */
export function poker_need(st: State, arg1: string, arg2: string, arg3: string, arg4 = ""): Acts {
  return unwritten("poker_need");
}

/** Can end the program with 2. */
export function usage(st: State, arg1?: string): Ends {
  return unwritten("usage");
}

/** Can end the program with 2. */
export function ruling_flags(st: State, ...args: string[]): SetsStatus<"RULE_PARTS" | "RULE_REST"> {
  return unwritten("ruling_flags");
}

export function now_epoch(st: State): PrintsStatus<number> {
  return unwritten("now_epoch");
}

export function row_has_key(st: State, line: string, key: string): StatusOnly {
  return unwritten("row_has_key");
}

export function clean(st: State, value: string, field_name = ""): Prints {
  return unwritten("clean");
}

export function clean_whole(st: State, value: string): Prints {
  return unwritten("clean_whole");
}

export function poker_interval_seconds(st: State): PrintsStatus {
  return unwritten("poker_interval_seconds");
}

export function poker_watch_interval_seconds(st: State): PrintsStatus<0 | 1 | 2> {
  return unwritten("poker_watch_interval_seconds");
}

export function tick_state_root(st: State): PrintsStatus {
  return unwritten("tick_state_root");
}

export function tmp_dir_ok(st: State, d: string): StatusOnly {
  return unwritten("tmp_dir_ok");
}

export function session_transcript(st: State, sid: string): PrintsStatus {
  return unwritten("session_transcript");
}

export function resolve_run(st: State, repo: string, sid: string): Sets<"POKER_RUN_OPEN" | "POKER_RUN_PLAN"> {
  return unwritten("resolve_run");
}

export function poker_run_open(st: State, project_root = "", sid = ""): StatusOnly {
  return unwritten("poker_run_open");
}

/** Can end the program with 1. */
export function poker_needs_open_run(st: State, arg1: string, project_root = "", session_id = ""): Acts {
  return unwritten("poker_needs_open_run");
}

export function run_dated_by(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("run_dated_by");
}

export function run_state(st: State, repo: string, sid: string): Prints {
  return unwritten("run_state");
}

export function sched_budget_read(st: State, project_root: string, session_id: string): Sets<"SCHED_PLAN"> {
  return unwritten("sched_budget_read");
}

export function sched_live_head(st: State, project_root: string): SetsStatus<"SCHED_LIVE_PLAN" | "UNITS_LIVE_HEAD" | "UNITS_READINGS_STATE", 0 | 2> {
  return unwritten("sched_live_head");
}

export function sched_facts_state(st: State, project_root: string): Sets<"SCHED_FACTS_PLAN" | "UNITS_FACTS_STATE"> {
  return unwritten("sched_facts_state");
}

export function run_row_of(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("run_row_of");
}

export function run_load_row(st: State, arg1: string, arg2: string): SetsStatus<"RUN_OUT" | "RUN_PID"> {
  return unwritten("run_load_row");
}

export function run_read(st: State): Sets<"RUN_ELAPSED" | "RUN_ID" | "RUN_LAST_WRITTEN" | "RUN_PROGRESS" | "RUN_RC" | "RUN_STATE"> {
  return unwritten("run_read");
}

export function run_state_words(st: State): Prints {
  return unwritten("run_state_words");
}

export function session_subagent_dir(st: State, sid: string): PrintsStatus {
  return unwritten("session_subagent_dir");
}

export function handoff_dispatches_since(st: State, bound_plan: string, state_dir: string, instant: string): Prints {
  return unwritten("handoff_dispatches_since");
}

export function adopt_plan_key(st: State, p: string): Prints {
  return unwritten("adopt_plan_key");
}

export function adopt_abs(st: State, path: string, repo_root: string): Prints {
  return unwritten("adopt_abs");
}

export function agent_project_dir_for(st: State, sid: string): PrintsStatus {
  return unwritten("agent_project_dir_for");
}

export function note(st: State, arg1: string): Prints {
  return unwritten("note");
}

export function row_copy_args(st: State, row: string, session_id: string, drop = ""): Sets<"ROW_COPY_ARGS"> {
  return unwritten("row_copy_args");
}

export function hold_reply_count(st: State, tr: string, name: string, tid: string): Prints {
  return unwritten("hold_reply_count");
}

export function hold_fingerprint(st: State, row: string, repo: string, tr: string): Prints {
  return unwritten("hold_fingerprint");
}

export function identity_args(st: State, roster: string, name: string, arg3: string): Sets<"POKER_ID" | "POKER_ID_ARGS"> {
  return unwritten("identity_args");
}

export function poker_union(st: State, sep: string, ...args: string[]): Prints {
  return unwritten("poker_union");
}

export function pv_next(st: State, ...args: string[]): Acts {
  return unwritten("pv_next");
}

export function poker_note(st: State, plan: string, undo: string, who = ""): Sets<"PK_FIELDS"> {
  return unwritten("poker_note");
}

export function poker_undo_say(st: State): Prints {
  return unwritten("poker_undo_say");
}

export function poker_undo(st: State, ...args: string[]): Prints {
  return unwritten("poker_undo");
}

export function plan_verb_value_ok(st: State, arg1 = ""): StatusOnly {
  return unwritten("plan_verb_value_ok");
}

export function plan_verb_id_ok(st: State, arg1: string): StatusOnly {
  return unwritten("plan_verb_id_ok");
}

export function finding_read(st: State, plan: string, repo: string, id: string): SetsStatus<"FR_O" | "FR_P" | "FR_R" | "FR_S" | "FR_T" | "FR_W" | "FR_WHY", 0 | 1 | 2> {
  return unwritten("finding_read");
}

export function launch_sync_hand(st: State, verb: string, ...args: string[]): Prints {
  return unwritten("launch_sync_hand");
}

export function sitrep_now(st: State): PrintsStatus<number> {
  return unwritten("sitrep_now");
}

export function sitrep_date(st: State, epoch: string, strftime_format: string): PrintsStatus<number> {
  return unwritten("sitrep_date");
}

export function sitrep_clock(st: State, epoch: string, now_epoch: string): Prints {
  return unwritten("sitrep_clock");
}

export function sitrep_zone_prime(st: State): Sets<"_SITREP_ZONE"> {
  return unwritten("sitrep_zone_prime");
}

export function _sitrep_local(st: State, e: string, f: string): SetsStatus<"_SITREP_LOCAL"> {
  return unwritten("_sitrep_local");
}

export function plan_delivered(st: State, plan: string): StatusOnly {
  return unwritten("plan_delivered");
}

/** Can end the program with 0, 3. */
export function poker_session_engaged(st: State & Voice, ...args: string[]): Sets<"SESSION_ID"> {
  return unwritten("poker_session_engaged");
}

/** Can end the program with 0, 1, 2, 3. */
export function plan_verb_open(st: State & Voice, verb: string, closed = ""): Sets<"PV_CUR" | "PV_CUR_UNREAD" | "PV_MARK" | "PV_NEW" | "PV_PLAN" | "PV_REPO"> {
  return unwritten("plan_verb_open");
}

/** Can end the program with 1, 2. */
export function plan_verb_dry(st: State, verb: string, what: string, step: string): Acts {
  return unwritten("plan_verb_dry");
}

export function pv_missing(st: State, arg1: string): Prints {
  return unwritten("pv_missing");
}

/** Can end the program with 0. */
export function poker_part_missing(st: State, part: string): Ends {
  return unwritten("poker_part_missing");
}

/** Can end the program with 0, 1, 2, 3, 4, 5, 9, a code worked out as it runs, another program's code. Reads standard input. */
export async function poker_dispatch(st: State & Voice, ...args: string[]): Later<Acts> {
  return unwritten("poker_dispatch");
}

export function poker_hold_prime(st: State, arg1: string): Sets<"POKER_HELD_RUN"> {
  return unwritten("poker_hold_prime");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
