// payload/scripts/lib/gate.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function gate_dir(st: State): Prints {
  return unwritten("gate_dir");
}

export function gate_share(st: State): Prints {
  return unwritten("gate_share");
}

export function _gate_cores(st: State): Prints {
  return unwritten("_gate_cores");
}

export function gate_reserve_ok(st: State, value: string): StatusOnly<number> {
  return unwritten("gate_reserve_ok");
}

export function gate_reserve(st: State): Prints {
  return unwritten("gate_reserve");
}

export function _gate_share_cores(st: State, more = ""): Prints {
  return unwritten("_gate_share_cores");
}

export function _gate_line(st: State): Prints {
  return unwritten("_gate_line");
}

export function _gate_line_put(st: State, admitted: string, record = "", seconds = ""): Acts {
  return unwritten("_gate_line_put");
}

export function gate_width(st: State): Prints {
  return unwritten("gate_width");
}

export function _gate_lock(st: State): SetsStatus<"_GATE_ME", number> {
  return unwritten("_gate_lock");
}

export function _gate_stale(st: State, arg1: string): StatusOnly {
  return unwritten("_gate_stale");
}

export function _gate_steal(st: State, lock: string): StatusOnly {
  return unwritten("_gate_steal");
}

export function _gate_held(st: State): StatusOnly {
  return unwritten("_gate_held");
}

export function _gate_scanned(st: State): PrintsSets<"_G_READING" | "reading", 0 | 1 | 2> {
  return unwritten("_gate_scanned");
}

export function _gate_unlock(st: State): StatusOnly<number> {
  return unwritten("_gate_unlock");
}

export function _gate_ancestor(st: State, ...args: string[]): SetsStatus<"_G_ANC"> {
  return unwritten("_gate_ancestor");
}

export function _gate_read(st: State, file: string): SetsStatus<"_R_admitted" | "_R_class" | "_R_cpu0" | "_R_ended" | "_R_holder" | "_R_key" | "_R_kind" | "_R_load" | "_R_promise" | "_R_rc" | "_R_tree" | "_R_who"> {
  return unwritten("_gate_read");
}

export function _gate_pass(st: State, ...args: string[]): SetsStatus<"_G_ROWS", number> {
  return unwritten("_gate_pass");
}

export function _gate_take(st: State, row: string): SetsStatus<"_G_FILE" | "_R_admitted" | "_R_asked" | "_R_ended" | "_R_holder" | "_R_key" | "_R_kind" | "_R_landing" | "_R_left" | "_R_promise" | "_R_rc" | "_R_tree" | "_R_who"> {
  return unwritten("_gate_take");
}

export function _gate_alive(st: State): StatusOnly {
  return unwritten("_gate_alive");
}

export function _gate_seen(st: State, ...args: string[]): Sets<"_G_SEEN"> {
  return unwritten("_gate_seen");
}

export function _gate_num(st: State, string: string): SetsStatus<"_G_NUM"> {
  return unwritten("_gate_num");
}

export function _gate_open(st: State): SetsStatus<"_R_state"> {
  return unwritten("_gate_open");
}

export function _gate_reap(st: State, file: string): Sets<"_R_ended"> {
  return unwritten("_gate_reap");
}

export function _gate_reap_fact(st: State, id: string): Acts {
  return unwritten("_gate_reap_fact");
}

export function _gate_holder(st: State, id: string, holder: string): Acts {
  return unwritten("_gate_holder");
}

export function _gate_fold(st: State, id: string, looked: string, holder: string, named = ""): Acts {
  return unwritten("_gate_fold");
}

export function _gate_common_dir(st: State, dir: string): PrintsStatus {
  return unwritten("_gate_common_dir");
}

export function _gate_project(st: State, d: string): Prints {
  return unwritten("_gate_project");
}

export function _gate_cost_file(st: State, key: string, project: string): Prints {
  return unwritten("_gate_cost_file");
}

export function _gate_cost_home(st: State, key: string, project: string): Prints {
  return unwritten("_gate_cost_home");
}

export function _gate_class_heavy(st: State, class_: string): StatusOnly {
  return unwritten("_gate_class_heavy");
}

export function _gate_cores_for(st: State, kind: string, class_?: string, key?: string, project?: string, b?: string, f?: string): Prints {
  return unwritten("_gate_cores_for");
}

export function _gate_ratio(st: State, promise: string): Acts {
  return unwritten("_gate_ratio");
}

export function _gate_cost_runs(st: State, arg1: string, arg2 = ""): Prints {
  return unwritten("_gate_cost_runs");
}

export function _gate_cost_cores(st: State, key: string, project: string, k: string): Prints {
  return unwritten("_gate_cost_cores");
}

export function _gate_factor_put(st: State): Acts {
  return unwritten("_gate_factor_put");
}

export function _gate_seconds(st: State, key: string, project: string, now?: string, blob?: string): Prints {
  return unwritten("_gate_seconds");
}

export function _gate_promise(st: State, key: string, tree: string, kind: string, class_: string, busy: string, faded: string): Prints {
  return unwritten("_gate_promise");
}

export function _gate_scan(st: State): PrintsSets<"_G_LASTIN" | "_G_UNF" | "_G_WHOLE"> {
  return unwritten("_gate_scan");
}

export function _gate_reach(st: State, now?: string, keep?: string): Sets<"_G_FULL" | "_G_LASTIN" | "_G_PATHS" | "_G_T0"> {
  return unwritten("_gate_reach");
}

export function _gate_gone(st: State, file: string, now: string, why: string): Sets<"_R_ended"> {
  return unwritten("_gate_gone");
}

export function _gate_landing_end(st: State, file: string): PrintsStatus {
  return unwritten("_gate_landing_end");
}

export function _gate_row_done(st: State, record: string, row: string, asked_epoch: string): PrintsSets<"_G_DONE" | "_G_DONE_FOR", number> {
  return unwritten("_gate_row_done");
}

export function _gate_head(st: State, passed = ""): Prints {
  return unwritten("_gate_head");
}

export function _gate_reading(st: State): Prints {
  return unwritten("_gate_reading");
}

export function _gate_idle(st: State, reading: string, load = ""): Sets<"_G_IDLE" | "_G_IDLE_LOAD"> {
  return unwritten("_gate_idle");
}

export function gate_usage(st: State, reading: string): Prints {
  return unwritten("gate_usage");
}

export function _gate_faded(st: State, now: string, busy: string, ebb = ""): Prints {
  return unwritten("_gate_faded");
}

export function _gate_decide(st: State, id: string): PrintsSets<"_G_HD", 0 | 1> {
  return unwritten("_gate_decide");
}

export function _gate_head_put(st: State, arg1: string, arg2: string): Acts {
  return unwritten("_gate_head_put");
}

export function _gate_fits(st: State, id: string, reading: string): SetsStatus<"_G_BUSY" | "_G_NOW" | "_G_P", number> {
  return unwritten("_gate_fits");
}

export function _gate_behind(st: State, id: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_gate_behind");
}

export function _gate_enter(st: State, kind: string, key: string, who: string, landing: string, within: string, record: string, class_: string, run: string): PrintsSets<"_GATE_ID" | "_GATE_LINEAGE"> {
  return unwritten("_gate_enter");
}

export function _gate_believe(st: State, id: string): SetsStatus<"_G_HP" | "_G_LEG"> {
  return unwritten("_gate_believe");
}

export function _gate_admit(st: State, kind: string, key: string, within: string): SetsStatus<"_GATE_REFUSED_LINE" | "_G_ADMIT_T0", 0 | 1 | 75> {
  return unwritten("_gate_admit");
}

export function _gate_store(st: State): SetsStatus<"_GD", 0 | 2> {
  return unwritten("_gate_store");
}

export function _gate_place(st: State): Sets<"_GATE_COMMON" | "_GATE_GITDIR" | "_GATE_TREE"> {
  return unwritten("_gate_place");
}

export function gate_name(st: State, sid: string, agent: string): Sets<"GATE_NAME"> {
  return unwritten("gate_name");
}

export function _gate_who(st: State): Sets<"_GATE_AGENT"> {
  return unwritten("_gate_who");
}

export function _gate_marker(st: State): Sets<"_GATE_AGENT"> {
  return unwritten("_gate_marker");
}

export function gate_refusal(st: State, kind = "", key = ""): PrintsStatus<0 | 75> {
  return unwritten("gate_refusal");
}

export function gate_order_of(st: State, plan: string): PrintsStatus<number> {
  return unwritten("gate_order_of");
}

export function gate_order_plan(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("gate_order_plan");
}

export function _gate_plan(st: State, root: string): SetsStatus<"_G_PLAN" | "_G_ROOT"> {
  return unwritten("_gate_plan");
}

export function gate_order(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("gate_order");
}

export function gate_settled(st: State, arg1 = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("gate_settled");
}

export function gate_build_open(st: State, arg1: string, arg2 = ""): StatusOnly<number> {
  return unwritten("gate_build_open");
}

export function gate_mark_put(st: State, agent: string): PrintsStatus {
  return unwritten("gate_mark_put");
}

export function gate_mark_held(st: State): StatusOnly {
  return unwritten("gate_mark_held");
}

export function _gate_term_arm(st: State): Sets<"_GATE_TERMED"> {
  return unwritten("_gate_term_arm");
}

export function _gate_term_disarm(st: State): Sets<"_GATE_TERM_ARMED"> {
  return unwritten("_gate_term_disarm");
}

export function _gate_term_end(st: State, id: string, admitted: string): StatusOnly {
  return unwritten("_gate_term_end");
}

export function _gate_landing_ok(st: State, key: string): PrintsStatus {
  return unwritten("_gate_landing_ok");
}

export function _gate_ahead(st: State, id: string, now: string): SetsStatus<"_G_AHEAD" | "_G_FIRST" | "_G_LOOKS" | "_G_MARK" | "_G_PASS" | "_G_SINCE"> {
  return unwritten("_gate_ahead");
}

export function _gate_mark(st: State, id: string): Sets<"_G_HN" | "_G_HPID" | "_G_MK"> {
  return unwritten("_gate_mark");
}

export function _gate_stopped(st: State, pid: string): StatusOnly {
  return unwritten("_gate_stopped");
}

export function _gate_late(st: State, arg1: string, arg2: string, arg3: string, arg4: string): StatusOnly<number> {
  return unwritten("_gate_late");
}

export async function gate_ask(st: State & Voice, kind: string, key: string, ...args: string[]): Later<SetsStatus<"_GATE_PLACED" | "_GATE_REFUSED_FOR" | "_GATE_REFUSED_LINE" | "_G_ADMIT_T0" | "_G_AHEAD" | "_G_GAP" | "_G_PASS" | "_G_UNIT", 0 | 2 | 75 | 143>> {
  return unwritten("gate_ask");
}

export function _gate_cpu(st: State): Sets<"_G_CPU"> {
  return unwritten("_gate_cpu");
}

export function gate_end(st: State, id: string, rc: string, ...args: string[]): PrintsStatus<0 | 2> {
  return unwritten("gate_end");
}

export function gate_state(st: State): PrintsStatus<0 | 1 | 2> {
  return unwritten("gate_state");
}

export function gate_idle(st: State): SetsStatus<"GATE_BUSY"> {
  return unwritten("gate_idle");
}

export function _gate_plan_key(st: State, arg1: string): Prints {
  return unwritten("_gate_plan_key");
}

export function gate_landed(st: State, plan: string, sid: string): SetsStatus<"_GD", number> {
  return unwritten("gate_landed");
}

export function gate_owed(st: State, plan: string, ...args: string[]): PrintsSets<"_GD"> {
  return unwritten("gate_owed");
}

export function _gate_room_line(st: State, reading: string, owed: string, plan = ""): PrintsStatus<number> {
  return unwritten("_gate_room_line");
}

export function gate_room(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("gate_room");
}

export function _gate_lease_file(st: State, landing: string): Prints {
  return unwritten("_gate_lease_file");
}

export function _gate_lease_read(st: State, file: string): SetsStatus<"_L_carrier" | "_L_first" | "_L_seq" | "_L_span"> {
  return unwritten("_gate_lease_read");
}

export function _gate_lease_state(st: State): PrintsSets<"_L_state"> {
  return unwritten("_gate_lease_state");
}

export function _gate_lease_carrier(st: State, carrier: string): SetsStatus<"_G_CARRIER"> {
  return unwritten("_gate_lease_carrier");
}

export function _gate_lease_put(st: State, landing: string, carrier: string, first: string, seq: string, span: string): StatusOnly {
  return unwritten("_gate_lease_put");
}

export function _gate_lease_args(st: State, verb: string, landing: string, carrier: string): PrintsSets<"_G_CARRIER", 0 | 2> {
  return unwritten("_gate_lease_args");
}

export function gate_landing_open(st: State, landing: string, carrier: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("gate_landing_open");
}

export function gate_landing_close(st: State, landing: string, carrier: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("gate_landing_close");
}

export function gate_width_ask(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("gate_width_ask");
}

export function _gate_width(st: State, land: string): PrintsStatus<number> {
  return unwritten("_gate_width");
}

export async function gate_ask_into(st: State, _gaf: string, ...args: string[]): Later<SetsStatus<"GATE_ASK_FILE" | "GATE_ASK_ID", 0 | 2 | 75 | 143>> {
  return unwritten("gate_ask_into");
}

export async function gate_ask_here(st: State, _gap: string, given: { readonly BIONIC_GATE_LANDING?: string; readonly BIONIC_GATE_RECORD?: string } = {}, ...args: string[]): Later<SetsStatus<"GATE_ASK_ID", 0 | 2 | 75 | 143>> {
  return unwritten("gate_ask_here");
}

export function gate_asked(st: State, input: string): PrintsSets<"_GD", 0 | 1> {
  return unwritten("gate_asked");
}

export function gate_run_times(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("gate_run_times");
}

export function gate_list(st: State): PrintsStatus<number> {
  return unwritten("gate_list");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
