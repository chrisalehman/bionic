// payload/scripts/booked.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, Status, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

/** Can end the program with 2. */
export function booked_usage(st: State): Ends {
  return unwritten("booked_usage");
}

export function booked_one_line(st: State, s: string, n: string): Prints {
  return unwritten("booked_one_line");
}

export function booked_stamp(st: State, rc: string): Acts {
  return unwritten("booked_stamp");
}

/** Can end the program with 0, 1, 75, a code worked out as it runs. */
export function booked_exit(st: State, rc: string): Ends {
  return unwritten("booked_exit");
}

export function booked_tree(st: State, pid: string): Prints {
  return unwritten("booked_tree");
}

export async function booked_kill_tree(st: State, pid: string): Later<Acts> {
  return unwritten("booked_kill_tree");
}

export function booked_over_limit(st: State): Acts {
  return unwritten("booked_over_limit");
}

/** Reads standard input. */
export async function booked_run(st: State & Voice): Later<Sets<"RUN_RC">> {
  return unwritten("booked_run");
}

export function booked_end(st: State): SetsStatus<"BOOKED_OWN", 0 | 2> {
  return unwritten("booked_end");
}

/** Can end the program with a code worked out as it runs. */
export async function booked_on_signal(st: State, signal_number: string): Later<Ends> {
  return unwritten("booked_on_signal");
}

export function booked_req_field(st: State, id: string, field: string): Prints {
  return unwritten("booked_req_field");
}

/** Can end the program with 0, 75. */
export function booked_not_admitted(st: State): Ends {
  return unwritten("booked_not_admitted");
}

/** Can end the program with 0, 75. */
export function booked_not_run_end(st: State): Ends {
  return unwritten("booked_not_run_end");
}

export function booked_cd_dir(st: State): Prints {
  return unwritten("booked_cd_dir");
}

/** Can end the program with 0, 75. */
export async function booked_ask(st: State, work: string): Later<Sets<"BIONIC_GATE_ADMIT" | "BOOKED_ID" | "BOOKED_OWN">> {
  return unwritten("booked_ask");
}

export function booked_project_root(st: State): Prints {
  return unwritten("booked_project_root");
}

export function booked_runs_dir(st: State): Prints {
  return unwritten("booked_runs_dir");
}

export function booked_run_id(st: State): Prints {
  return unwritten("booked_run_id");
}

export function booked_claim_log(st: State, arg1: string, arg2: string): SetsStatus<"BOOKED_CLAIM"> {
  return unwritten("booked_claim_log");
}

export function booked_rc_of(st: State, log: string): PrintsStatus {
  return unwritten("booked_rc_of");
}

export function booked_key(st: State): Prints {
  return unwritten("booked_key");
}

export function booked_find_live(st: State, arg1: string, arg2: string): SetsStatus<"BOOKED_CLAIM" | "BOOKED_LIVE_PID"> {
  return unwritten("booked_find_live");
}

export function booked_mtime_utc(st: State, file: string): Prints {
  return unwritten("booked_mtime_utc");
}

/** Can end the program with 0, 1, 70, 75, a code worked out as it runs. */
export async function booked_follow(st: State & Voice, log: string, pid: string): Later<Ends> {
  return unwritten("booked_follow");
}

/** Can end the program with 0, 1, 70, 71, 75, a code worked out as it runs. */
export async function booked_detach(st: State & Voice): Later<Ends> {
  return unwritten("booked_detach");
}

export function booked_run_open(st: State): Sets<"BIONIC_TEST_PROGRESS"> {
  return unwritten("booked_run_open");
}

export function booked_starter(st: State): Prints {
  return unwritten("booked_starter");
}

export function booked_run_line(st: State, arg1: string): Acts {
  return unwritten("booked_run_line");
}

export function booked_run_close(st: State, rc: string): Acts {
  return unwritten("booked_run_close");
}

export function booked_suite_rc(st: State): Sets<"RUN_RC"> {
  return unwritten("booked_suite_rc");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
