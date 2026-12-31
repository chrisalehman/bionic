// payload/scripts/lib/deps.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _dep_claude_home(st: State): Prints {
  return unwritten("_dep_claude_home");
}

export function _dep_settings_file(st: State): Prints {
  return unwritten("_dep_settings_file");
}

export function _dep_installed_json(st: State): Prints {
  return unwritten("_dep_installed_json");
}

export function _dep_ccstatusline_config_source(st: State): Prints {
  return unwritten("_dep_ccstatusline_config_source");
}

export function _dep_ccstatusline_config_target(st: State): Prints {
  return unwritten("_dep_ccstatusline_config_target");
}

export function _dep_ccstatusline_config_dir(st: State): Prints {
  return unwritten("_dep_ccstatusline_config_dir");
}

export function _dep_ccstatusline_layout_match(st: State, shipped: string, installed: string): StatusOnly<number> {
  return unwritten("_dep_ccstatusline_layout_match");
}

export function _dep_known_marketplaces(st: State): Prints {
  return unwritten("_dep_known_marketplaces");
}

export function _dep_skills_dir(st: State): Prints {
  return unwritten("_dep_skills_dir");
}

export function dep_names(st: State): PrintsStatus {
  return unwritten("dep_names");
}

export function dep_names_class(st: State, want: string): Prints {
  return unwritten("dep_names_class");
}

export function dep_names_kind(st: State, want: string): Prints {
  return unwritten("dep_names_kind");
}

export function dep_row(st: State, want: string): PrintsStatus {
  return unwritten("dep_row");
}

export function dep_field(st: State, name: string, field: string): PrintsStatus {
  return unwritten("dep_field");
}

export function dep_marketplace(st: State, name: string): PrintsStatus {
  return unwritten("dep_marketplace");
}

export function dep_marketplace_source(st: State, name: string): PrintsStatus {
  return unwritten("dep_marketplace_source");
}

export function dep_plugin_id(st: State): Prints {
  return unwritten("dep_plugin_id");
}

export function dep_core_repair_route(st: State): Prints {
  return unwritten("dep_core_repair_route");
}

export function _dep_semver_cmp(st: State, a: string, b: string): Prints {
  return unwritten("_dep_semver_cmp");
}

export function _dep_is_semver(st: State, arg1: string): StatusOnly {
  return unwritten("_dep_is_semver");
}

export function dep_constraint_verdict(st: State, c: string, v: string): Prints {
  return unwritten("dep_constraint_verdict");
}

export function _dep_locator_target(st: State, loc: string): Prints {
  return unwritten("_dep_locator_target");
}

export function _dep_pkg_unversioned(st: State, pkg: string): Prints {
  return unwritten("_dep_pkg_unversioned");
}

export function _dep_have(st: State, arg1: string): StatusOnly {
  return unwritten("_dep_have");
}

export function _dep_version_from_probe(st: State, ...args: string[]): Prints {
  return unwritten("_dep_version_from_probe");
}

export function dep_npx_version(st: State, pkg: string): Prints {
  return unwritten("dep_npx_version");
}

export function _dep_check_native(st: State, name: string): Prints {
  return unwritten("_dep_check_native");
}

export function _dep_check_brew_dep(st: State, name: string): Prints {
  return unwritten("_dep_check_brew_dep");
}

export function _dep_check_brew_cask(st: State, ...args: string[]): Prints {
  return unwritten("_dep_check_brew_cask");
}

export function _dep_check_uv_tool(st: State, name: string): Prints {
  return unwritten("_dep_check_uv_tool");
}

export function _dep_check_npm_global(st: State, name: string): Prints {
  return unwritten("_dep_check_npm_global");
}

export function _dep_check_mcp_server(st: State, name: string): Prints {
  return unwritten("_dep_check_mcp_server");
}

export function _dep_check_pnpm_store(st: State, name: string): Prints {
  return unwritten("_dep_check_pnpm_store");
}

export function _dep_check_github_skill(st: State, name: string): Prints {
  return unwritten("_dep_check_github_skill");
}

export function _dep_check_statusline(st: State, name: string): Prints {
  return unwritten("_dep_check_statusline");
}

export function check_dep(st: State, name: string): PrintsStatus {
  return unwritten("check_dep");
}

export function _dep_indent(st: State): Prints {
  return unwritten("_dep_indent");
}

/** Reads standard input. */
export function _dep_consent(st: State & Voice, prompt: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_dep_consent");
}

/** Reads standard input. */
export function _dep_asked(st: State & Voice, question: string, name: string, no_leaves: string, arg4 = ""): StatusOnly<0 | 1 | 2> {
  return unwritten("_dep_asked");
}

export function _dep_plugin_id(st: State, arg1: string): Prints {
  return unwritten("_dep_plugin_id");
}

export function _dep_plugin_changed(st: State): PrintsSets<"SETUP_PLUGIN_CHANGED"> {
  return unwritten("_dep_plugin_changed");
}

export function dep_record_file(st: State): Prints {
  return unwritten("dep_record_file");
}

export function dep_record_add(st: State, name: string): StatusOnly {
  return unwritten("dep_record_add");
}

export function dep_record_kind(st: State, want: string): PrintsStatus {
  return unwritten("dep_record_kind");
}

export function dep_record_rows(st: State): Prints {
  return unwritten("dep_record_rows");
}

export function dep_record_drop(st: State, want: string): StatusOnly {
  return unwritten("dep_record_drop");
}

export function _dep_install_argv(st: State, name: string): PrintsStatus {
  return unwritten("_dep_install_argv");
}

export function bionic_link_target(st: State, p: string): Prints {
  return unwritten("bionic_link_target");
}

export function _dep_settings_write_jq(st: State, settings: string, program: string, ...args: string[]): StatusOnly {
  return unwritten("_dep_settings_write_jq");
}

export function _dep_install_statusline(st: State & Voice): StatusOnly<number> {
  return unwritten("_dep_install_statusline");
}

/** Reads standard input. */
export function install_dep(st: State & Voice, name: string): StatusOnly<0 | 1 | 2> {
  return unwritten("install_dep");
}

export function _dep_record_installed(st: State, name: string): Acts {
  return unwritten("_dep_record_installed");
}

export function _dep_marketplace_known(st: State, catalog: string): StatusOnly {
  return unwritten("_dep_marketplace_known");
}

export function _dep_plugin_cache_dir(st: State, name: string): PrintsStatus {
  return unwritten("_dep_plugin_cache_dir");
}

export function dep_cached_build(st: State, name: string): PrintsStatus {
  return unwritten("dep_cached_build");
}

export function dep_registry_row_restorable(st: State, name: string): StatusOnly {
  return unwritten("dep_registry_row_restorable");
}

export function dep_marketplace_sha(st: State, name: string): PrintsStatus<number> {
  return unwritten("dep_marketplace_sha");
}

/** Reads standard input. */
export function restore_plugin_row(st: State & Voice, name: string): StatusOnly<0 | 1 | 2> {
  return unwritten("restore_plugin_row");
}

/** Reads standard input. */
export function install_plugin_native(st: State & Voice, name: string): StatusOnly<0 | 1 | 2> {
  return unwritten("install_plugin_native");
}

/** Reads standard input. */
export function remove_plugin_native(st: State & Voice, name: string): StatusOnly<0 | 1 | 2> {
  return unwritten("remove_plugin_native");
}

export function _dep_native_registry_state(st: State, name: string): Prints {
  return unwritten("_dep_native_registry_state");
}

export function _dep_remove_plan(st: State, name: string): PrintsStatus {
  return unwritten("_dep_remove_plan");
}

export function _dep_home_form(st: State, text: string): Prints {
  return unwritten("_dep_home_form");
}

export function _dep_statusline_leftovers(st: State, name: string): StatusOnly {
  return unwritten("_dep_statusline_leftovers");
}

export function dep_teardown_state(st: State, name = ""): PrintsStatus {
  return unwritten("dep_teardown_state");
}

export function dep_named_only(st: State, name = ""): StatusOnly {
  return unwritten("dep_named_only");
}

export function _dep_shared_cache(st: State, name: string): StatusOnly {
  return unwritten("_dep_shared_cache");
}

export function _dep_rm_owned(st: State, path: string): StatusOnly<number> {
  return unwritten("_dep_rm_owned");
}

export function _dep_remove_act(st: State & Voice, name: string): StatusOnly<number> {
  return unwritten("_dep_remove_act");
}

/** Reads standard input. */
export function _dep_remove_recorded(st: State & Voice, name: string, plan: string): StatusOnly {
  return unwritten("_dep_remove_recorded");
}

/** Reads standard input. */
export function remove_dep(st: State & Voice, name = ""): StatusOnly<0 | 1 | 2> {
  return unwritten("remove_dep");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
