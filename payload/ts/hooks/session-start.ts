// hooks/session-start.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, SetsStatus, Status, StatusOnly, Voice } from "../shapes.ts";
import type { Question, State } from "../state.ts";

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function _ss_tree(st: State, ...args: string[]): StatusOnly {
  return unwritten("_ss_tree");
}

export function pfield(st: State, jq_path: string): Prints {
  return unwritten("pfield");
}

export function ss_load_record(st: State): Acts {
  return unwritten("ss_load_record");
}

export function print_runs(st: State, runs: string): Prints {
  return unwritten("print_runs");
}

export function print_quiet_line(st: State): Prints {
  return unwritten("print_quiet_line");
}

export function ss_ask(st: State, plan: string, question: Question): SetsStatus<"SS_ANSWER", number> {
  return unwritten("ss_ask");
}

/** Takes the place of reader_facts while ss_ask runs. */
export function ss_ask__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("ss_ask__reader_facts");
}

export function print_bound_line(st: State, verdict: string): Prints {
  return unwritten("print_bound_line");
}

export function ss_bound_kill_tree(st: State, root: string): Acts {
  return unwritten("ss_bound_kill_tree");
}

export function ss_bound_kill(st: State, pid: string): Acts {
  return unwritten("ss_bound_kill");
}

export async function ss_bounded_sweep(st: State & Voice, poker: string, limit: string, ...args: string[]): Later<StatusOnly<number>> {
  return unwritten("ss_bounded_sweep");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
