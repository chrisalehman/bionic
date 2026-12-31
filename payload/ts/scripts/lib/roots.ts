// payload/scripts/lib/roots.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _roots_self_dir(st: State): Prints {
  return unwritten("_roots_self_dir");
}

export function config_value(st: State, root: string, key: string, default_: string): Prints {
  return unwritten("config_value");
}

export function config_read(st: State, input: string | undefined, arg1: string, arg2: string): SetsStatus<"CONFIG_VALUE"> {
  return unwritten("config_read");
}

export function landing_command(st: State, arg1: string): Prints {
  return unwritten("landing_command");
}

export function landing_fail(st: State, arg1: string): Prints {
  return unwritten("landing_fail");
}

export function landing_generated(st: State, arg1: string, arg2: string): Prints {
  return unwritten("landing_generated");
}

export function test_command(st: State, arg1: string): Prints {
  return unwritten("test_command");
}

export function heavy_commands(st: State, arg1: string): Prints {
  return unwritten("heavy_commands");
}

export function decision_line(st: State, arg1: string): Prints {
  return unwritten("decision_line");
}

export function test_files(st: State, arg1: string): Prints {
  return unwritten("test_files");
}

export function pr_template(st: State, root: string): Prints {
  return unwritten("pr_template");
}

export function pr_draft(st: State, root: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("pr_draft");
}

export function _roots_join(st: State, root: string, value: string): Prints {
  return unwritten("_roots_join");
}

export function bionic_root(st: State, arg1: string): Prints {
  return unwritten("bionic_root");
}

export function docs_root(st: State, root: string): Prints {
  return unwritten("docs_root");
}

export function docs_root_retired(st: State, root: string): PrintsStatus {
  return unwritten("docs_root_retired");
}

export function tmp_root(st: State, arg1: string): Prints {
  return unwritten("tmp_root");
}

export function scratch_home(st: State, arg1: string): Sets<"SCRATCH_HOME" | "SCRATCH_SESSION"> {
  return unwritten("scratch_home");
}

export function scratch_home_ours(st: State): StatusOnly {
  return unwritten("scratch_home_ours");
}

export function archive_root(st: State, root: string): Prints {
  return unwritten("archive_root");
}

export function docs_tracked(st: State, root: string): Prints {
  return unwritten("docs_tracked");
}

export function promote_target(st: State, root: string, kind: string, src: string): PrintsStatus {
  return unwritten("promote_target");
}

export function claude_home(st: State): Prints {
  return unwritten("claude_home");
}

export function transcripts_dir(st: State): Prints {
  return unwritten("transcripts_dir");
}

export function plugin_root(st: State): Prints {
  return unwritten("plugin_root");
}

export function plugin_version(st: State, f = ""): Prints {
  return unwritten("plugin_version");
}

export function worktree_root(st: State, d = ""): PrintsStatus {
  return unwritten("worktree_root");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
