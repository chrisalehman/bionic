// payload/scripts/lib/checks.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _bionic_checks_self_dir(st: State): Prints {
  return unwritten("_bionic_checks_self_dir");
}

export function bionic_check_route(st: State, setup: string): PrintsStatus {
  return unwritten("bionic_check_route");
}

export function _bionic_check_walls_file(st: State): Prints {
  return unwritten("_bionic_check_walls_file");
}

export function bionic_check_wall_roster(st: State): Prints {
  return unwritten("bionic_check_wall_roster");
}

export function bionic_check_wall_carrier(st: State): Prints {
  return unwritten("bionic_check_wall_carrier");
}

export function bionic_check_payload_root(st: State): Prints {
  return unwritten("bionic_check_payload_root");
}

export function bionic_check_wall_want(st: State, f: string): Prints {
  return unwritten("bionic_check_wall_want");
}

export function bionic_check_wall_libs(st: State, w: string): Prints {
  return unwritten("bionic_check_wall_libs");
}

export function bionic_check_wall_file(st: State, w: string): Prints {
  return unwritten("bionic_check_wall_file");
}

export function bionic_check_wall_missing_lib(st: State, wanted_basenames: string): Prints {
  return unwritten("bionic_check_wall_missing_lib");
}

export function bionic_check_wall_probe(st: State, hook_file: string, wanted_basenames: string): PrintsSets<"_BIONIC_CHECKS_LOADER_PROBE", number> {
  return unwritten("bionic_check_wall_probe");
}

export function bionic_check_start_cost_us(st: State): Prints {
  return unwritten("bionic_check_start_cost_us");
}

export function bionic_check_slow_walls(st: State, us: string): Prints {
  return unwritten("bionic_check_slow_walls");
}

export function bionic_cli_plugin_state(st: State, name: string): Prints {
  return unwritten("bionic_cli_plugin_state");
}

export async function bionic_check_duplicate_lines(st: State): Later<PrintsSets<"_BIONIC_CHECKS_DUPS" | "_BIONIC_CHECKS_DUPS_READ">> {
  return unwritten("bionic_check_duplicate_lines");
}

export function bionic_check_plugin_absent(st: State): StatusOnly {
  return unwritten("bionic_check_plugin_absent");
}

export function bionic_check_duplicate(st: State): StatusOnly<0> {
  return unwritten("bionic_check_duplicate");
}

export function bionic_check_plugin_disabled(st: State, arg1 = ""): StatusOnly {
  return unwritten("bionic_check_plugin_disabled");
}

export function bionic_check_dep_absent(st: State, arg1 = ""): StatusOnly {
  return unwritten("bionic_check_dep_absent");
}

export function bionic_check_registry_row_dropped(st: State, arg1: string): StatusOnly {
  return unwritten("bionic_check_registry_row_dropped");
}

export function bionic_check_env_unwritten(st: State, arg1 = ""): StatusOnly {
  return unwritten("bionic_check_env_unwritten");
}

export function bionic_check_claude_proxy(st: State): StatusOnly {
  return unwritten("bionic_check_claude_proxy");
}

export function bionic_check_working_principles(st: State): StatusOnly {
  return unwritten("bionic_check_working_principles");
}

export function bionic_check_notify_state(st: State): Prints {
  return unwritten("bionic_check_notify_state");
}

export function bionic_check_notify(st: State): StatusOnly {
  return unwritten("bionic_check_notify");
}

export function bionic_check_permission_mode(st: State): StatusOnly {
  return unwritten("bionic_check_permission_mode");
}

export function bionic_check_statusline_npx(st: State): StatusOnly {
  return unwritten("bionic_check_statusline_npx");
}

export function bionic_check_wall_state(st: State, w: string): PrintsSets<"_bcw_f"> {
  return unwritten("bionic_check_wall_state");
}

export function bionic_check_wall_missing(st: State): StatusOnly {
  return unwritten("bionic_check_wall_missing");
}

export function bionic_check_wall_unloadable(st: State): StatusOnly {
  return unwritten("bionic_check_wall_unloadable");
}

export function bionic_check_dead_session_state(st: State): StatusOnly {
  return unwritten("bionic_check_dead_session_state");
}

export function _bionic_check_sweep_failed_marker(st: State): Prints {
  return unwritten("_bionic_check_sweep_failed_marker");
}

export function _bionic_check_am_root(st: State): Prints {
  return unwritten("_bionic_check_am_root");
}

export function bionic_check_auto_memory_fact(st: State): Prints {
  return unwritten("bionic_check_auto_memory_fact");
}

export function _bionic_check_am_field(st: State, fact: string, override: string): PrintsStatus {
  return unwritten("_bionic_check_am_field");
}

export function bionic_check_auto_memory(st: State): StatusOnly {
  return unwritten("bionic_check_auto_memory");
}

export function bionic_check_auto_memory_hint(st: State): Prints {
  return unwritten("bionic_check_auto_memory_hint");
}

export function bionic_check_sweep_failed_rc(st: State): PrintsStatus<number> {
  return unwritten("bionic_check_sweep_failed_rc");
}

export function _bionic_checks_emit(st: State, id: string, label: string, detector: string, party: string, item: string, hint: string): Prints {
  return unwritten("_bionic_checks_emit");
}

export async function _bionic_checks_build(st: State): Later<Prints> {
  return unwritten("_bionic_checks_build");
}

export async function _bionic_checks_ensure(st: State): Later<Sets<"_BIONIC_CHECKS_TABLE">> {
  return unwritten("_bionic_checks_ensure");
}

export async function _bionic_check_field(st: State, id: string, want: string): Later<PrintsStatus> {
  return unwritten("_bionic_check_field");
}

export async function bionic_check_label(st: State, arg1: string): Later<PrintsStatus> {
  return unwritten("bionic_check_label");
}

export async function bionic_check_detector(st: State, arg1: string): Later<PrintsStatus> {
  return unwritten("bionic_check_detector");
}

export async function bionic_check_hint(st: State, arg1: string): Later<PrintsStatus> {
  return unwritten("bionic_check_hint");
}

export async function bionic_check_dep_hint(st: State, n: string): Later<PrintsStatus> {
  return unwritten("bionic_check_dep_hint");
}

export async function bionic_check_items(st: State): Later<Prints> {
  return unwritten("bionic_check_items");
}

export async function bionic_check_item_pending(st: State, want: string): Later<StatusOnly> {
  return unwritten("bionic_check_item_pending");
}

export async function bionic_check_fires(st: State, arg1: string): Later<StatusOnly> {
  return unwritten("bionic_check_fires");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
