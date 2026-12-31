// payload/scripts/spawn-worktree.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, Sets, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function contract(st: State, ...args: string[]): Prints {
  return unwritten("contract");
}

export function _wt_undo(st: State, ...args: string[]): Acts {
  return unwritten("_wt_undo");
}

export function usage(st: State): Prints {
  return unwritten("usage");
}

/** Can end the program with 2. */
export function _wt_refuse(st: State & Voice, arg1: string): Ends {
  return unwritten("_wt_refuse");
}

export function cleanup_partial(st: State): Acts {
  return unwritten("cleanup_partial");
}

/** Can end the program with 1. */
export function abort_created(st: State & Voice, arg1: string): Ends {
  return unwritten("abort_created");
}

export function tree_parent_line(st: State, root: string, parent: string, tree: string): Prints {
  return unwritten("tree_parent_line");
}

export function exclude_lines(st: State, root: string, ...args: string[]): Acts {
  return unwritten("exclude_lines");
}

export function disk_room_refusal(st: State, root: string): Prints {
  return unwritten("disk_room_refusal");
}

/** Can end the program with 1, 2. */
export function cmd_create(st: State & Voice, ...args: string[]): Sets<"branch" | "created" | "main_root" | "wt"> {
  return unwritten("cmd_create");
}

/** Can end the program with 2. */
export function cmd_mark(st: State & Voice, ...args: string[]): Acts {
  return unwritten("cmd_mark");
}

/** Can end the program with 2. */
export function cmd_remove(st: State & Voice, target: string): Acts {
  return unwritten("cmd_remove");
}

/** Can end the program with 0, 2. */
export async function cmd_land(st: State & Voice, ...args: string[]): Later<Ends> {
  return unwritten("cmd_land");
}

/** Can end the program with 0, 1, 2. */
export function cmd_ready(st: State & Voice, ...args: string[]): Ends {
  return unwritten("cmd_ready");
}

/** Can end the program with 2. */
export function line_libs(st: State & Voice): Acts {
  return unwritten("line_libs");
}

/** Can end the program with 0, 1, 2, 3, 4. */
export async function cmd_check(st: State & Voice, arg1: string, arg2: string): Later<Ends> {
  return unwritten("cmd_check");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
