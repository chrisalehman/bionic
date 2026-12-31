// payload/scripts/lib/cmd-class.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function cmd_case_blind(st: State, d: string): SetsStatus<"_CMD_CB_DIR" | "_CMD_CB_RC"> {
  return unwritten("cmd_case_blind");
}

export function cmd_class_heavy(st: State, class_: string): StatusOnly {
  return unwritten("cmd_class_heavy");
}

export function cmd_class_fills(st: State, class_: string): StatusOnly {
  return unwritten("cmd_class_fills");
}

export function _cmd_door(st: State, arg1: string): Sets<"_CMD_DOOR" | "_CMD_NAMED"> {
  return unwritten("_cmd_door");
}

export function _cmd_class_awk(st: State, input: string, mode: string, given: { readonly _CMD_FX_READS?: string; readonly _CMD_PLACE_CWD?: string; readonly _CMD_PLACE_TARGET?: string; readonly _CMD_SCRIPT_CWD?: string; readonly _CMD_SCRIPT_ROOT?: string; readonly _CMD_WT_CWD?: string } = {}): PrintsStatus<number> {
  return unwritten("_cmd_class_awk");
}

export function cmd_strip_heredocs(st: State, command: string): Prints {
  return unwritten("cmd_strip_heredocs");
}

export function cmd_unwrap_head(st: State, command: string): Prints {
  return unwritten("cmd_unwrap_head");
}

export function cmd_write_targets(st: State, command: string, cwd: string): Prints {
  return unwritten("cmd_write_targets");
}

export function cmd_effects(st: State, command: string, cwd: string, reads = ""): Prints {
  return unwritten("cmd_effects");
}

export function cmd_backgrounded(st: State, command: string): StatusOnly {
  return unwritten("cmd_backgrounded");
}

export function cmd_class_lines(st: State, command: string): Prints {
  return unwritten("cmd_class_lines");
}

export function cmd_expect(st: State, command: string): Prints {
  return unwritten("cmd_expect");
}

export function cmd_suite_claims(st: State, command: string, _root = "", cwd = ""): Prints {
  return unwritten("cmd_suite_claims");
}

export function cmd_claim_scope(st: State, repo_root: string, basename: string, path: string): StatusOnly<0 | 1 | 2> {
  return unwritten("cmd_claim_scope");
}

export function cmd_class_pick(st: State, class_lines: string): Sets<"CMD_CLASS_PICKED"> {
  return unwritten("cmd_class_pick");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
