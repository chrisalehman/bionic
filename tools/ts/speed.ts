// tools/speed.sh as a module.
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../../payload/ts/shapes.ts";
import type { State } from "../../payload/ts/state.ts";

/** Can end the program with 1. */
export function sp_die(st: State, ...args: string[]): Ends {
  return unwritten("sp_die");
}

export function sp_env(st: State & Voice, input: string | undefined, d: string, ...args: string[]): StatusOnly<number> {
  return unwritten("sp_env");
}

export function sp_log(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("sp_log");
}

export function sp_snap(st: State, d: string): StatusOnly<number> {
  return unwritten("sp_snap");
}

export function sp_restore(st: State, d: string): StatusOnly<number> {
  return unwritten("sp_restore");
}

export function sp_settle(st: State, copy: string): StatusOnly {
  return unwritten("sp_settle");
}

/** Can end the program with 1. */
export function sp_bind(st: State, arg1: string): Acts {
  return unwritten("sp_bind");
}

/** Can end the program with 1. */
export function sp_build(st: State & Voice, rows: string, lines: string): Acts {
  return unwritten("sp_build");
}

/** Can end the program with 1. */
export function sp_ready_setup(st: State, d: string, arg2 = ""): StatusOnly<number> {
  return unwritten("sp_ready_setup");
}

export function sp_tree_link(st: State, proj: string, n: string, link: string): StatusOnly<number> {
  return unwritten("sp_tree_link");
}

/** Can end the program with 1. */
export function sp_shell(st: State, file: string): Sets<"SP_SHELL"> {
  return unwritten("sp_shell");
}

/** Can end the program with 1, 64. */
export function sp_cmd(st: State, command: string, d: string): Sets<"SP_CMD" | "SP_COPY" | "SP_SHELL"> {
  return unwritten("sp_cmd");
}

export function sp_hook(st: State, arg1: string): Prints {
  return unwritten("sp_hook");
}

export function sp_input(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("sp_input");
}

export function sp_load1(st: State): Prints {
  return unwritten("sp_load1");
}

export function sp_voidness(st: State, label: string, out: string, err: string): Prints {
  return unwritten("sp_voidness");
}

export async function sp_timeit(st: State & Voice, d: string, lb: string, in_: string, ...args: string[]): Later<Acts> {
  return unwritten("sp_timeit");
}

/** Can end the program with 1. */
export function sp_look(st: State, arg1: string): Sets<"SP_CMD"> {
  return unwritten("sp_look");
}

export function sp_median(st: State, input: string, name: string): Prints {
  return unwritten("sp_median");
}

/** Can end the program with 1, 64. */
export async function sp_time(st: State & Voice, name: string, runs: string): Later<StatusOnly<number>> {
  return unwritten("sp_time");
}

/** Can end the program with 1, 64. */
export function sp_count(st: State & Voice, name: string): StatusOnly<number> {
  return unwritten("sp_count");
}

export function sp_count_env(st: State, file: string): Acts {
  return unwritten("sp_count_env");
}

export function sp_count_awk(st: State, file: string): Acts {
  return unwritten("sp_count_awk");
}

export function sp_traced(st: State, c: string, name: string, in_: string, ...args: string[]): Prints {
  return unwritten("sp_traced");
}

/** Can end the program with 1, 64. */
export async function sp_parts(st: State & Voice, rows: string, arg2: string, arg3: string, ...args: string[]): Later<Acts> {
  return unwritten("sp_parts");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
