// payload/scripts/lib/release-early.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Question, State } from "../../state.ts";

export function _re_phys(st: State, path: string): PrintsStatus {
  return unwritten("_re_phys");
}

export function _re_ctx(st: State, arg1: string): SetsStatus<"CF_ERR" | "CF_PLAN"> {
  return unwritten("_re_ctx");
}

export function _re_poke(st: State, ...args: string[]): PrintsStatus<number> {
  return unwritten("_re_poke");
}

export function _re_judge(st: State & Voice): StatusOnly<number> {
  return unwritten("_re_judge");
}

export function _re_early(st: State): SetsStatus<"CF_SETTLE" | "RE_WHY"> {
  return unwritten("_re_early");
}

export function _re_t4_confirm_key(st: State): PrintsStatus {
  return unwritten("_re_t4_confirm_key");
}

export function _re_judge_line(st: State, line: Question): PrintsStatus<number> {
  return unwritten("_re_judge_line");
}

export function _re_walls(st: State, question: Question, ...args: string[]): PrintsStatus<number> {
  return unwritten("_re_walls");
}

export function _re_fmt_is(st: State, f: string, l: string): StatusOnly {
  return unwritten("_re_fmt_is");
}

export function _re_waiver(st: State, question: string): SetsStatus<"CF_SETTLE"> {
  return unwritten("_re_waiver");
}

export function _re_settles(st: State, arg1: string): SetsStatus<"CF_SETTLE"> {
  return unwritten("_re_settles");
}

export function release_early(st: State, plan: string, given: { readonly CLAUDE_CODE_SESSION_ID?: string } = {}): PrintsStatus<number> {
  return unwritten("release_early");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
