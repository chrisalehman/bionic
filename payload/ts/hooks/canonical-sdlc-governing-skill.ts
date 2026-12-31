// hooks/canonical-sdlc-governing-skill.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function fold_dots(st: State, arg1: string): Prints {
  return unwritten("fold_dots");
}

export function physicalize(st: State, arg1: string): Prints {
  return unwritten("physicalize");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1: string): Ends {
  return unwritten("loader_fail_closed");
}

/** Can end the program with 0, 2. */
export function _gs_refuse(st: State & Voice, key: string, ...args: string[]): Ends {
  return unwritten("_gs_refuse");
}

export function bionic_finding_root(st: State): Prints {
  return unwritten("bionic_finding_root");
}

export function gs_bind_fold(st: State, t: string, root: string): PrintsStatus {
  return unwritten("gs_bind_fold");
}

export function gs_bind_decline(st: State, guard: string): Acts {
  return unwritten("gs_bind_decline");
}

export function gs_bind_decline_unengaged(st: State, guard: string): Acts {
  return unwritten("gs_bind_decline_unengaged");
}

/** Can end the program with 0, 2. */
export function _gs_page(st: State & Voice): Sets<"GS_PAGE"> {
  return unwritten("_gs_page");
}

export function yaml_get(st: State, key: string): Prints {
  return unwritten("yaml_get");
}

export function gs_has_key(st: State, key: string): StatusOnly {
  return unwritten("gs_has_key");
}

export function rigor_rank(st: State, arg1: string): Prints {
  return unwritten("rigor_rank");
}

export function log_floor_finding(st: State, arg1: string, arg2: string): Acts {
  return unwritten("log_floor_finding");
}

export function rigor_minimum_of(st: State, text: string): Prints {
  return unwritten("rigor_minimum_of");
}

/** Can end the program with 0, 2. */
export function block_design(st: State & Voice, arg1: string): Ends {
  return unwritten("block_design");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
