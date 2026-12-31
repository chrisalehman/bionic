// hooks/permission-answer.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1: string): Ends {
  return unwritten("loader_fail_closed");
}

export function _pa_field(st: State, jq_path: string): Prints {
  return unwritten("_pa_field");
}

export function _pa_clean(st: State, v: string, max_chars = ""): Prints {
  return unwritten("_pa_clean");
}

export function _pa_emit(st: State, ...args: string[]): PrintsSets<"PA_ANSWERED"> {
  return unwritten("_pa_emit");
}

export function _pa_log(st: State, decision: string, reason: string): StatusOnly {
  return unwritten("_pa_log");
}

/** Can end the program with 0. */
export function _pa_finish(st: State & Voice, d: string, r: string, m = ""): Ends {
  return unwritten("_pa_finish");
}

/** Can end the program with 0. */
export function _pa_fail(st: State & Voice, ...args: string[]): Ends {
  return unwritten("_pa_fail");
}

/** Can end the program with 0. */
export function _pa_on_exit(st: State & Voice): Acts {
  return unwritten("_pa_on_exit");
}

export function _pa_root(st: State, key: string, path: string): Sets<"PA_FACTS"> {
  return unwritten("_pa_root");
}

export function _pa_record_dir(st: State, plan: string): Prints {
  return unwritten("_pa_record_dir");
}

export function _pa_bytes(st: State, text: string): Prints {
  return unwritten("_pa_bytes");
}

export function _pa_more_than(st: State, lines: string, n: string): StatusOnly {
  return unwritten("_pa_more_than");
}

export function _pa_gate(st: State, category: string): StatusOnly {
  return unwritten("_pa_gate");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
