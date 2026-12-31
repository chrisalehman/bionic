// payload/scripts/setup.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsSets, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function _setup_self_dir(st: State): Prints {
  return unwritten("_setup_self_dir");
}

export function say(st: State, ...args: string[]): Prints {
  return unwritten("say");
}

export function _setup_self_path(st: State): Prints {
  return unwritten("_setup_self_path");
}

export async function _setup_item_ids(st: State): Later<Prints> {
  return unwritten("_setup_item_ids");
}

export function _setup_wants(st: State, name: string): StatusOnly {
  return unwritten("_setup_wants");
}

export function _setup_class_wanted(st: State, class_: string): StatusOnly {
  return unwritten("_setup_class_wanted");
}

export function _setup_item_verb(st: State, name: string): PrintsStatus {
  return unwritten("_setup_item_verb");
}

export async function _setup_item_pending(st: State, name: string): Later<StatusOnly> {
  return unwritten("_setup_item_pending");
}

export async function _setup_print_plan(st: State): Later<PrintsStatus> {
  return unwritten("_setup_print_plan");
}

export function _setup_answer_yes(st: State, name: string): Prints {
  return unwritten("_setup_answer_yes");
}

export function item(st: State, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("item");
}

export function action(st: State, arg1: string): Sets<"SETUP_ACTIONS"> {
  return unwritten("action");
}

/** Reads standard input. */
export function consent(st: State & Voice, arg1: string, given: { readonly RM_ALL?: string; readonly SETUP_ALL?: string } = {}): StatusOnly<0 | 1 | 2> {
  return unwritten("consent");
}

export function _setup_say_declined(st: State, rc: string, tail: string): Prints {
  return unwritten("_setup_say_declined");
}

export function _setup_stage_tmp(st: State, prefix: string): PrintsSets<"SETUP_TMP", 0 | 1> {
  return unwritten("_setup_stage_tmp");
}

export function _setup_publish_tmp(st: State, tmp: string, file: string): StatusOnly<number> {
  return unwritten("_setup_publish_tmp");
}

/** Reads standard input. */
export function setup_plugin_install(st: State & Voice): Acts {
  return unwritten("setup_plugin_install");
}

export async function setup_load_state(st: State): Later<Prints> {
  return unwritten("setup_load_state");
}

export function _setup_dup_uninstall_ids(st: State, fix: string): PrintsStatus {
  return unwritten("_setup_dup_uninstall_ids");
}

/** Reads standard input. */
export async function setup_duplicates(st: State & Voice): Later<Sets<"_setup_consent_rc">> {
  return unwritten("setup_duplicates");
}

/** Reads standard input. */
export function setup_dep_enable_verify(st: State & Voice): Sets<"_setup_consent_rc"> {
  return unwritten("setup_dep_enable_verify");
}

/** Reads standard input. */
export function _setup_install_one(st: State & Voice, name: string): StatusOnly<0 | 1 | 2> {
  return unwritten("_setup_install_one");
}

/** Reads standard input. */
export function _setup_install_class(st: State & Voice, class_: string): Acts {
  return unwritten("_setup_install_class");
}

export function _setup_extra_why(st: State, name: string): Prints {
  return unwritten("_setup_extra_why");
}

/** Reads standard input. */
export function setup_tools_loop(st: State & Voice): Acts {
  return unwritten("setup_tools_loop");
}

/** Reads standard input. */
export function setup_extras_loop(st: State & Voice): Acts {
  return unwritten("setup_extras_loop");
}

/** Reads standard input. */
export function setup_environment(st: State & Voice): Sets<"_setup_consent_rc"> {
  return unwritten("setup_environment");
}

export function _setup_env_why(st: State, key: string): Prints {
  return unwritten("_setup_env_why");
}

/** Reads standard input. */
export function setup_claude_proxy(st: State & Voice): Sets<"_setup_consent_rc" | "_setup_rc_lead" | "_setup_rc_line" | "_setup_rc_set_rc"> {
  return unwritten("setup_claude_proxy");
}

export function _setup_rc_say_changed(st: State, rc: string, item: string): Prints {
  return unwritten("_setup_rc_say_changed");
}

export function _setup_rc_changed_left(st: State): PrintsStatus {
  return unwritten("_setup_rc_changed_left");
}

export function _setup_rc_say_malformed(st: State, rc: string): Prints {
  return unwritten("_setup_rc_say_malformed");
}

export function _setup_say_not_a_file(st: State, item_label: string, path: string): Prints {
  return unwritten("_setup_say_not_a_file");
}

export function _setup_rc_why(st: State, item: string): Prints {
  return unwritten("_setup_rc_why");
}

/** Reads standard input. */
export function setup_permission_mode(st: State & Voice): Sets<"_setup_consent_rc"> {
  return unwritten("setup_permission_mode");
}

/** Reads standard input. */
export function setup_working_principles(st: State & Voice): Sets<"SETUP_UPDATED" | "_setup_consent_rc"> {
  return unwritten("setup_working_principles");
}

export function _setup_notify_write(st: State, file: string, arg2: string): PrintsSets<"SETUP_TMP", 0 | 1> {
  return unwritten("_setup_notify_write");
}

/** Reads standard input. */
export function _setup_notify_word(st: State & Voice, file: string): StatusOnly<0 | 1 | 2 | 3> {
  return unwritten("_setup_notify_word");
}

/** Reads standard input. */
export function setup_notify(st: State & Voice): Sets<"_setup_consent_rc"> {
  return unwritten("setup_notify");
}

export function setup_summary(st: State): Prints {
  return unwritten("setup_summary");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
