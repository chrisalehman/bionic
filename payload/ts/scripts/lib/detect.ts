// payload/scripts/lib/detect.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsStatus, Sets, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _detect_shell_rc(st: State): Prints {
  return unwritten("_detect_shell_rc");
}

export function detect_plugin_integrity(st: State, given: { readonly BIONIC_PLUGIN_ROOT?: string } = {}): Prints {
  return unwritten("detect_plugin_integrity");
}

export function detect_hook_wiring(st: State): Prints {
  return unwritten("detect_hook_wiring");
}

export function _detect_sha256(st: State, file: string): PrintsStatus {
  return unwritten("_detect_sha256");
}

export function detect_agent_integrity(st: State): Prints {
  return unwritten("detect_agent_integrity");
}

export function detect_dep(st: State, name: string): PrintsStatus {
  return unwritten("detect_dep");
}

export function detect_env_todo_tools(st: State): Prints {
  return unwritten("detect_env_todo_tools");
}

export function detect_rc_claude_proxy(st: State): Prints {
  return unwritten("detect_rc_claude_proxy");
}

export function detect_working_principles(st: State): Prints {
  return unwritten("detect_working_principles");
}

export function detect_share_file(st: State): Prints {
  return unwritten("detect_share_file");
}

export function detect_share(st: State): Prints {
  return unwritten("detect_share");
}

export function detect_pre_plugin(st: State): StatusOnly<number> {
  return unwritten("detect_pre_plugin");
}

export function bionic_rc_line_bare(st: State, l: string): Sets<"BIONIC_RC_BARE"> {
  return unwritten("bionic_rc_line_bare");
}

export function bionic_todo_export_ours(st: State, line: string): StatusOnly {
  return unwritten("bionic_todo_export_ours");
}

export function bionic_todo_export_lines(st: State, file = ""): Prints {
  return unwritten("bionic_todo_export_lines");
}

export function project_slug(st: State, p: string): PrintsStatus<number> {
  return unwritten("project_slug");
}

export function detect_auto_memory(st: State, given: { readonly BIONIC_ROOT?: string } = {}): Prints {
  return unwritten("detect_auto_memory");
}

export function detect_statusline_npx_command(st: State): Prints {
  return unwritten("detect_statusline_npx_command");
}

export function _detect_installed_plugins_file(st: State): Prints {
  return unwritten("_detect_installed_plugins_file");
}

export function _detect_known_marketplaces_file(st: State): Prints {
  return unwritten("_detect_known_marketplaces_file");
}

export function _detect_marketplace_name(st: State): Prints {
  return unwritten("_detect_marketplace_name");
}

export function detect_marketplace_feed_kind(st: State): Prints {
  return unwritten("detect_marketplace_feed_kind");
}

export function detect_marketplace_source_path(st: State): PrintsStatus {
  return unwritten("detect_marketplace_source_path");
}

export function _detect_git_common_dir(st: State, dir: string): Prints {
  return unwritten("_detect_git_common_dir");
}

export function _detect_marketplace_is_github(st: State): StatusOnly {
  return unwritten("_detect_marketplace_is_github");
}

export function detect_checkout_verdict(st: State, compare_root: string, project_root = ""): Prints {
  return unwritten("detect_checkout_verdict");
}

export function _detect_live_ids(st: State): PrintsStatus {
  return unwritten("_detect_live_ids");
}

export function detect_loaded_record(st: State, project_root: string): PrintsStatus {
  return unwritten("detect_loaded_record");
}

export function detect_loaded_field(st: State, record: string, key: string): Prints {
  return unwritten("detect_loaded_field");
}

export function detect_loaded_line(st: State, project_root: string): PrintsStatus {
  return unwritten("detect_loaded_line");
}

export function detect_plugin_registered(st: State): Prints {
  return unwritten("detect_plugin_registered");
}

export function _detect_registry_install_path(st: State, name: string): PrintsStatus<0 | 2 | 3> {
  return unwritten("_detect_registry_install_path");
}

export function detect_plugin_install_path(st: State, plugin_name: string): PrintsStatus<0 | 2 | 3 | 4> {
  return unwritten("detect_plugin_install_path");
}

export function _detect_plugin_root_refuse(st: State, arg1: string): StatusOnly<1> {
  return unwritten("_detect_plugin_root_refuse");
}

export function detect_plugin_root(st: State): PrintsStatus {
  return unwritten("detect_plugin_root");
}

export function detect_registry_sha_lag(st: State, dir: string): Prints {
  return unwritten("detect_registry_sha_lag");
}

export function detect_reconverge_hint(st: State, state: string): Prints {
  return unwritten("detect_reconverge_hint");
}

export function version_compare(st: State, a: string, b: string): Prints {
  return unwritten("version_compare");
}

export function detect_plugin_latest(st: State): Prints {
  return unwritten("detect_plugin_latest");
}

export function detect_probe_seconds(st: State): Prints {
  return unwritten("detect_probe_seconds");
}

export function _detect_bound_read(st: State, file: string): Prints {
  return unwritten("_detect_bound_read");
}

export function _detect_bound_kill_tree(st: State, root: string): Acts {
  return unwritten("_detect_bound_kill_tree");
}

export function _detect_bound_kill(st: State, pid: string): Acts {
  return unwritten("_detect_bound_kill");
}

export async function detect_bounded(st: State & Voice, limit: string, ...args: string[]): Later<StatusOnly<number>> {
  return unwritten("detect_bounded");
}

export function detect_plugin_load_state(st: State, id = ""): Prints {
  return unwritten("detect_plugin_load_state");
}

export function _detect_duplicate_fix(st: State, ids: string): Prints {
  return unwritten("_detect_duplicate_fix");
}

export async function detect_plugin_duplicates(st: State): Later<Prints> {
  return unwritten("detect_plugin_duplicates");
}

export function _detect_plugin_duplicates_probe(st: State): Prints {
  return unwritten("_detect_plugin_duplicates_probe");
}

export function detect_half_uninstalled(st: State): Prints {
  return unwritten("detect_half_uninstalled");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
