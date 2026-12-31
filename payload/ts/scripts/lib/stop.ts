// payload/scripts/lib/stop.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function stop_facts_load(st: State): Sets<"_STOP_FACTS_DONE"> {
  return unwritten("stop_facts_load");
}

export function _stop_hook_dirname(st: State): Sets<"_STOP_HOOK_DIR_RAW"> {
  return unwritten("_stop_hook_dirname");
}

export function swept_marker_write(st: State, f: string, at: string, sid: string, name: string, aid: string, state: string): StatusOnly {
  return unwritten("swept_marker_write");
}

export function turn_end_write(st: State, ...args: string[]): StatusOnly {
  return unwritten("turn_end_write");
}

export function _lg_worktree_for_name(st: State, repo: string, name: string): PrintsStatus {
  return unwritten("_lg_worktree_for_name");
}

export function _lg_row_for_tree(st: State, _plan: string, _want: string): SetsStatus<"_LG_ROW_BASE" | "_LG_ROW_ID", 0 | 3> {
  return unwritten("_lg_row_for_tree");
}

export function _lg_path_declared(st: State, p: string, list: string): StatusOnly {
  return unwritten("_lg_path_declared");
}

export function stop_context_spend(st: State, _ev = ""): Acts {
  return unwritten("stop_context_spend");
}

export function _lg_registered(st: State, name: string, arg2: string): StatusOnly<number> {
  return unwritten("_lg_registered");
}

export function _lg_verdict(st: State, name: string): SetsStatus<"LINE" | "VERDICT_RC"> {
  return unwritten("_lg_verdict");
}

export function stop_landing_gate(st: State, _ev = ""): StatusOnly<0 | 2> {
  return unwritten("stop_landing_gate");
}

export function stop_wait_cell(st: State, plan: string): Prints {
  return unwritten("stop_wait_cell");
}

export function stop_patrol_duties(st: State, _ev = ""): SetsStatus<"STANDDOWN_HOLDS" | "TELL_REASON" | "_fd_poker" | "_sd_hold" | "_sd_poker", 0 | 2> {
  return unwritten("stop_patrol_duties");
}

export function stop_turn_facts(st: State): SetsStatus<"_ST_CEILING" | "_ST_CURRENT" | "_ST_FREE" | "_ST_GAP" | "_ST_LAUNCHED" | "_ST_LIVE" | "_ST_MISSED" | "_ST_NAMED" | "_ST_OPEN" | "_ST_PLAN" | "_ST_PREV_END" | "_ST_READY" | "_ST_STATE" | "_ST_STREAM" | "_ST_TURN" | "_ST_WIDTH"> {
  return unwritten("stop_turn_facts");
}

export function stop_steps_close(st: State, event: string): Acts {
  return unwritten("stop_steps_close");
}

export function stop_fill_ledger(st: State, event: string): Acts {
  return unwritten("stop_fill_ledger");
}

export function stop_standdown_set(st: State, lb: string): Prints {
  return unwritten("stop_standdown_set");
}

export function stop_patrol_revive(st: State, event = ""): Acts {
  return unwritten("stop_patrol_revive");
}

export function _sg_frame(st: State, fact: string, fix: string, hook: string, target: string, ...args: string[]): Sets<"SG_DETAIL" | "SG_FACT" | "SG_FIX"> {
  return unwritten("_sg_frame");
}

export function stop_guard_say(st: State, key: string, facts: string, arg3: string, arg4: string, arg5: string, arg6: string): SetsStatus<"SG_DETAIL" | "SG_FACT" | "SG_FIX", 0 | 2> {
  return unwritten("stop_guard_say");
}

/** Can end the program with 0, 2. */
export function stop_guard_refuse(st: State & Voice, ...args: string[]): Ends {
  return unwritten("stop_guard_refuse");
}

export function stop_guard_unrostered_write(st: State, roster: string, sid: string, name: string, why: string): StatusOnly {
  return unwritten("stop_guard_unrostered_write");
}

export function stop_guard_reason_write(st: State, roster: string, agent_id: string, why: string): StatusOnly {
  return unwritten("stop_guard_reason_write");
}

export function stop_verdict_line(st: State, root: string, sid: string, sweeper: string, name: string): Prints {
  return unwritten("stop_verdict_line");
}

export function stop_agent_armed(st: State): StatusOnly {
  return unwritten("stop_agent_armed");
}

export function stop_late_arm(st: State & Voice, event: string): Acts {
  return unwritten("stop_late_arm");
}

/** Can end the program with 0. */
export function stop_late(st: State, ev = ""): Ends {
  return unwritten("stop_late");
}

/** Can end the program with 0, 2. */
export function sg_deadline_hit(st: State & Voice): Ends {
  return unwritten("sg_deadline_hit");
}

export function _sg_jq(st: State, arg1: string): Prints {
  return unwritten("_sg_jq");
}

export function _sg_subagents_dir(st: State, tr: string): PrintsStatus {
  return unwritten("_sg_subagents_dir");
}

export function _sg_symlink_in_repo(st: State, repo: string): StatusOnly {
  return unwritten("_sg_symlink_in_repo");
}

export function _sg_state_dir(st: State, repo: string): PrintsStatus {
  return unwritten("_sg_state_dir");
}

export function _sg_roster_walk(st: State, key: string): Sets<"ROW_BY_ID" | "ROW_BY_NAME" | "ROW_WITH_ID"> {
  return unwritten("_sg_roster_walk");
}

export function _sg_take_verdict(st: State): Sets<"V_ACKED" | "V_DETAIL" | "V_STATE"> {
  return unwritten("_sg_take_verdict");
}

export function _sg_orders_current(st: State, schema: string, ...args: string[]): SetsStatus<"ORDER_LINE"> {
  return unwritten("_sg_orders_current");
}

export function _sg_order_current(st: State): SetsStatus<"ORDER_BY"> {
  return unwritten("_sg_order_current");
}

export function _sg_unrostered_current(st: State): SetsStatus<"UNROSTERED_WHY"> {
  return unwritten("_sg_unrostered_current");
}

export function _sg_unrostered_anywhere(st: State): StatusOnly {
  return unwritten("_sg_unrostered_anywhere");
}

export function _sg_address_shaped(st: State, t: string): StatusOnly {
  return unwritten("_sg_address_shaped");
}

export function _sg_bash_task_shaped(st: State, typed: string): StatusOnly<number> {
  return unwritten("_sg_bash_task_shaped");
}

export function _sg_accepted_addresses(st: State): Prints {
  return unwritten("_sg_accepted_addresses");
}

export function _sg_has_standing(st: State): StatusOnly {
  return unwritten("_sg_has_standing");
}

/** Can end the program with 0, 2. */
export function stop_guard(st: State & Voice, hook_dir: string): Sets<"AGENT_ID" | "AGENT_NAME" | "ALIAS_SUFFIX" | "AMBIG_IDS" | "AMBIG_N" | "BASE" | "LOOK" | "OBSERVE_CLAIMS_ARG" | "OBSERVE_DOCS_ROOT" | "OBSERVE_PROGRESS_ARG" | "OBSERVE_ROOT" | "OBSERVE_ROSTER" | "OBSERVE_SESSION" | "OBSERVE_TRANSCRIPT" | "ORDERS_FILE" | "ORDER_BY" | "ORDER_LINE" | "RAW" | "ROSTER_FILE" | "ROSTER_ROW" | "ROSTER_UNREADABLE" | "ROW_BY_ID" | "ROW_BY_NAME" | "ROW_WITH_ID" | "SG_HOOK_DIR" | "SG_ORDER_HONOURED" | "STATE_DIR" | "SUB" | "SWEEPER" | "TRANSCRIPT" | "TYPED_AS_ID" | "TYPED_ROW" | "UNROSTERED_WHY" | "V_ACKED" | "V_DETAIL" | "V_STATE" | "V_TAKEN"> {
  return unwritten("stop_guard");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
