// payload/scripts/doctor.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _doctor_filtering(st: State): StatusOnly {
  return unwritten("_doctor_filtering");
}

export function _doctor_want(st: State, ...args: string[]): StatusOnly {
  return unwritten("_doctor_want");
}

export function _doctor_print_other_fixes(st: State): PrintsSets<"_fix_cmd" | "_fix_head" | "_fix_other"> {
  return unwritten("_doctor_print_other_fixes");
}

export function _doctor_self_dir(st: State): Prints {
  return unwritten("_doctor_self_dir");
}

export function _doctor_session_here(st: State, cwd: string): SetsStatus<"_DOCTOR_HERE_MEMO"> {
  return unwritten("_doctor_session_here");
}

export function _doctor_resolve_install_path(st: State): Sets<"DOCTOR_INSTALL_PATH"> {
  return unwritten("_doctor_resolve_install_path");
}

export function _doctor_restart_tree(st: State, record: string): Prints {
  return unwritten("_doctor_restart_tree");
}

export function _doctor_loaded_moved(st: State, rec: string, tree: string): PrintsStatus<number> {
  return unwritten("_doctor_loaded_moved");
}

export function _doctor_loaded_classes(st: State, moved_lines: string): Prints {
  return unwritten("_doctor_loaded_classes");
}

export function _doctor_registry_installed_at(st: State): Prints {
  return unwritten("_doctor_registry_installed_at");
}

export function _doctor_restart_stale(st: State): Prints {
  return unwritten("_doctor_restart_stale");
}

export function _doctor_rtrim(st: State, s: string): Prints {
  return unwritten("_doctor_rtrim");
}

export function _doctor_item(st: State, symbol: string, label: string, value: string): Prints {
  return unwritten("_doctor_item");
}

export function fix(st: State, line: string, arg2 = ""): Sets<"FIX_LINES_OTHER" | "FIX_NAMES_SETUP" | "N_FIX"> {
  return unwritten("fix");
}

export function _doctor_tilde(st: State, p: string): Prints {
  return unwritten("_doctor_tilde");
}

export function _doctor_file_age(st: State, file: string): Prints {
  return unwritten("_doctor_file_age");
}

export async function _doctor_pnpm_cause(st: State): Later<PrintsSets<"_DOCTOR_PNPM_CAUSE">> {
  return unwritten("_doctor_pnpm_cause");
}

export async function _doctor_unknown_cause(st: State, kind: string): Later<Prints> {
  return unwritten("_doctor_unknown_cause");
}

export function _doctor_cell(st: State, s: string, w: string): Prints {
  return unwritten("_doctor_cell");
}

export function _doctor_native_row(st: State, symbol: string, component: string, count: string, detail: string, arg5 = ""): Prints {
  return unwritten("_doctor_native_row");
}

export function _doctor_third_row(st: State, symbol: string, name: string, version: string, source: string, state: string, instruction = ""): Prints {
  return unwritten("_doctor_third_row");
}

export function _doctor_env_row(st: State, symbol: string, arg2: string, state: string, instruction: string): Prints {
  return unwritten("_doctor_env_row");
}

export function _doctor_source_of(st: State, name: string): Prints {
  return unwritten("_doctor_source_of");
}

export function _doctor_no_version_reason(st: State, kind: string): Prints {
  return unwritten("_doctor_no_version_reason");
}

export function _doctor_sha8(st: State, arg1: string): Prints {
  return unwritten("_doctor_sha8");
}

export function _patrol_add(st: State, arg1: string): Sets<"PATROL_ROWS"> {
  return unwritten("_patrol_add");
}

export function _doctor_watch_row(st: State, sid: string): Acts {
  return unwritten("_doctor_watch_row");
}

export function _patrol_flush(st: State): Acts {
  return unwritten("_patrol_flush");
}

export function _run_add(st: State, arg1: string): Sets<"RUN_ROWS"> {
  return unwritten("_run_add");
}

export function _doctor_iso_short(st: State, arg1: string): Prints {
  return unwritten("_doctor_iso_short");
}

export function _res_add(st: State, arg1: string): Sets<"RESOURCES_ROWS"> {
  return unwritten("_res_add");
}

export function _p_get(st: State, arg1: string): Prints {
  return unwritten("_p_get");
}

export function _g_f(st: State, arg1: string): Prints {
  return unwritten("_g_f");
}

export function _doctor_env3(st: State, symbol: string, setting: string, value: string, state: string, instruction = ""): Prints {
  return unwritten("_doctor_env3");
}

export function _doctor_row_version(st: State, want: string): Prints {
  return unwritten("_doctor_row_version");
}

export async function _doctor_updates_brew(st: State): Later<Prints> {
  return unwritten("_doctor_updates_brew");
}

export async function _doctor_updates_npm(st: State): Later<Prints> {
  return unwritten("_doctor_updates_npm");
}

export async function _doctor_render_updates(st: State): Later<Prints> {
  return unwritten("_doctor_render_updates");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
