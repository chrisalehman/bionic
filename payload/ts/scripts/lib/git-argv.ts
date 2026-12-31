// payload/scripts/lib/git-argv.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function git_argv_split_on(st: State): Sets<"_GIT_ARGV_SAVED_F" | "_GIT_ARGV_SAVED_IFS"> {
  return unwritten("git_argv_split_on");
}

export function git_argv_split_off(st: State): Acts {
  return unwritten("git_argv_split_off");
}

export function git_argv_words(st: State): SetsStatus<"GIT_ARGV_WORDS"> {
  return unwritten("git_argv_words");
}

export function git_argv_segments(st: State, command: string): PrintsStatus<number> {
  return unwritten("git_argv_segments");
}

export function _git_argv_fed_segments(st: State, arg1: string): Prints {
  return unwritten("_git_argv_fed_segments");
}

export function _git_argv_bare(st: State, word: string): Sets<"GIT_ARGV_WORD"> {
  return unwritten("_git_argv_bare");
}

export function _git_argv_tool(st: State, word: string, arg2 = "", arg3 = "", ...args: string[]): SetsStatus<"_GIT_ARGV_TOOL"> {
  return unwritten("_git_argv_tool");
}

export function _git_argv_skip(st: State, _line: string): Sets<"GIT_ARGV_ENV_CHDIR" | "GIT_ARGV_ENV_SPLIT" | "GIT_ARGV_RAN" | "GIT_ARGV_REST" | "GIT_ARGV_SSH" | "GIT_ARGV_XI"> {
  return unwritten("_git_argv_skip");
}

export function cmd_word_fold(st: State, arg1: string): Sets<"CMD_WORD_FOLDED"> {
  return unwritten("cmd_word_fold");
}

export function git_argv_is_git(st: State, word: string): StatusOnly {
  return unwritten("git_argv_is_git");
}

export function git_argv_parse(st: State, segment_line: string): SetsStatus<"GIT_ARGS" | "GIT_SUB"> {
  return unwritten("git_argv_parse");
}

export function git_argv_lang(st: State, arg1: string): SetsStatus<"GIT_ARGV_LANG"> {
  return unwritten("git_argv_lang");
}

export function git_argv_inner(st: State, _seg: string): SetsStatus<"GIT_ARGV_INNER", 0 | 1 | 2> {
  return unwritten("git_argv_inner");
}

export function _git_argv_sub(st: State, word: string): SetsStatus<"_fed"> {
  return unwritten("_git_argv_sub");
}

export function _git_argv_fed(st: State, arg1: string): SetsStatus<"GIT_ARGV_FED_TEXT", 0 | 1 | 2 | 3> {
  return unwritten("_git_argv_fed");
}

export function git_argv_expand(st: State, command: string): Prints {
  return unwritten("git_argv_expand");
}

export function _git_argv_expand_at(st: State, _cmd: string, _depth: string, arg3 = "", arg4?: string): Prints {
  return unwritten("_git_argv_expand_at");
}

export function git_argv_has_sub(st: State, _cmd: string, _want: string): StatusOnly {
  return unwritten("git_argv_has_sub");
}

export function git_argv_has_any_sub(st: State, _cmd: string, subs: string): StatusOnly {
  return unwritten("git_argv_has_any_sub");
}

export function git_push_targets(st: State): SetsStatus<"GIT_DRY" | "GIT_FILLED" | "GIT_FORCE" | "GIT_REFSPECS"> {
  return unwritten("git_push_targets");
}

export function git_commit_stage(st: State, command: string): Prints {
  return unwritten("git_commit_stage");
}

export function git_branch_protected(st: State, branch_name: string): StatusOnly {
  return unwritten("git_branch_protected");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
