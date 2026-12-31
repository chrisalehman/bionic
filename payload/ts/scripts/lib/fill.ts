// payload/scripts/lib/fill.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function fill_current_forget(st: State): Sets<"_FILL_CURRENT_VALUE"> {
  return unwritten("fill_current_forget");
}

export function fill_facts_load(st: State, plan: string, build = ""): SetsStatus<"_FILL_CURRENT_VALUE"> {
  return unwritten("fill_facts_load");
}

export function _fill_facts(st: State, plan = "", arg2 = ""): PrintsStatus<0> {
  return unwritten("_fill_facts");
}

export function fill_build(st: State, plan: string): Prints {
  return unwritten("fill_build");
}

export function _fill_held(st: State, plan: string): StatusOnly {
  return unwritten("_fill_held");
}

export function fill_places(st: State, arg1: string): SetsStatus<"_FILL_PLACES_PLAN"> {
  return unwritten("fill_places");
}

export function fill_review_at(st: State, plan: string): PrintsStatus {
  return unwritten("fill_review_at");
}

export function _fill_current_load(st: State, plan: string): SetsStatus<"_FILL_APPROVED" | "_FILL_CURRENT_VALUE"> {
  return unwritten("_fill_current_load");
}

export function fill_place_unread(st: State, plan: string): StatusOnly {
  return unwritten("fill_place_unread");
}

export function _fill_current_field(st: State, plan_path: string): Prints {
  return unwritten("_fill_current_field");
}

export function fill_ledger_live(st: State, plan: string): StatusOnly {
  return unwritten("fill_ledger_live");
}

export function fill_order_open(st: State, plan: string): PrintsStatus<number> {
  return unwritten("fill_order_open");
}

export function fill_plan_approved(st: State, arg1: string): StatusOnly {
  return unwritten("fill_plan_approved");
}

export function fill_step_token(st: State, plan: string): Prints {
  return unwritten("fill_step_token");
}

export function fill_ready_set(st: State, plan: string, rung: string, open: string): Prints {
  return unwritten("fill_ready_set");
}

export function _fill_ready_rows(st: State, plan = "", gap = "", tag = ""): PrintsStatus<0> {
  return unwritten("_fill_ready_rows");
}

export function fill_chain_order(st: State, plan: string, ids: string): Prints {
  return unwritten("fill_chain_order");
}

export function fill_start_free(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string): SetsStatus<"FILL_SAID" | "FILL_WHY"> {
  return unwritten("fill_start_free");
}

export function fill_writers_open(st: State, input: string | undefined, f: string): Prints {
  return unwritten("fill_writers_open");
}

export function fill_gate_width(st: State, open: string, owed: string, want: string, cap = ""): Prints {
  return unwritten("fill_gate_width");
}

export function fill_cap(st: State, plan: string): Prints {
  return unwritten("fill_cap");
}

export function fill_gate_owed(st: State, input: string | undefined, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("fill_gate_owed");
}

export function fill_ready_tagged(st: State, plan: string, all = "", given: { readonly UNITS_FACTS_STATE?: string; readonly UNITS_LIVE_HEAD?: string } = {}): Prints {
  return unwritten("fill_ready_tagged");
}

export function fill_ready_ids(st: State, plan = ""): Prints {
  return unwritten("fill_ready_ids");
}

export function fill_readonly_ids(st: State, plan: string): PrintsStatus<number> {
  return unwritten("fill_readonly_ids");
}

export function fill_name(st: State, f: string, id: string): Prints {
  return unwritten("fill_name");
}

export function fill_row_launched(st: State, id: string, names: string): StatusOnly {
  return unwritten("fill_row_launched");
}

export function fill_launched_rows(st: State, roster: string, sid: string, names: string): Prints {
  return unwritten("fill_launched_rows");
}

export function fill_roster_walk(st: State, d: string, skip = ""): Prints {
  return unwritten("fill_roster_walk");
}

export function adopt_cross_acks(st: State, d: string): Prints {
  return unwritten("adopt_cross_acks");
}

export function adopt_acked_elsewhere(st: State, cross_acks: string, origin_sid: string, name: string, id: string, launched_ISO: string): StatusOnly<number> {
  return unwritten("adopt_acked_elsewhere");
}

export function roster_closure_begin(st: State, arg1: string, arg2?: string, arg3?: string, arg4?: string): Sets<"_RRO_DIR" | "_RRO_KEPT" | "_RRO_LIVE" | "_RRO_LIVE_READ" | "_RRO_NOW" | "_RRO_PLAN" | "_RRO_PLAN_RC" | "_RRO_ROOT" | "_RRO_SWEPT" | "_RRO_WINDOW" | "_RRO_XACKS"> {
  return unwritten("roster_closure_begin");
}

export function _rro_window(st: State): Prints {
  return unwritten("_rro_window");
}

export function _rro_swept(st: State, s: string): SetsStatus<"_RRO_KEPT" | "_RRO_LIVE" | "_RRO_LIVE_READ" | "_RRO_NOW" | "_RRO_SWEPT" | "_RRO_WINDOW"> {
  return unwritten("_rro_swept");
}

export function roster_row_open(st: State, rs: string, rn: string, ri: string, rl: string, rp: string): SetsStatus<"ROSTER_ROW_WHY", 0 | 1 | 2> {
  return unwritten("roster_row_open");
}

export function fill_open_agents(st: State, roster: string, ack_ledger: string, sid = ""): Prints {
  return unwritten("fill_open_agents");
}

export function fill_state_dir(st: State, d: string): Prints {
  return unwritten("fill_state_dir");
}

export function _fill_plan_key(st: State, p: string, project_root: string): Prints {
  return unwritten("_fill_plan_key");
}

export function fill_roster_holds(st: State, d: string, plan = ""): Prints {
  return unwritten("fill_roster_holds");
}

export function fill_plan_holds(st: State, arg1: string, arg2 = ""): PrintsSets<"_FILL_HOLDS" | "_FILL_HOLDS_PLAN"> {
  return unwritten("fill_plan_holds");
}

export function fill_integrate_ids(st: State, plan: string): PrintsStatus<number> {
  return unwritten("fill_integrate_ids");
}

export function fill_merge_hold(st: State, plan: string): PrintsStatus {
  return unwritten("fill_merge_hold");
}

export function fill_merge_hold_keep(st: State, plan: string): Sets<"_FILL_MH" | "_FILL_MH_PLAN" | "_FILL_MH_RC"> {
  return unwritten("fill_merge_hold_keep");
}

export function fill_held_ids(st: State, plan: string, ids: string): Prints {
  return unwritten("fill_held_ids");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
