// payload/scripts/lib/suite.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function bionic_job(st: State & Voice, ...args: string[]): Sets<"BIONIC_JOB_PID"> {
  return unwritten("bionic_job");
}

/** Can end the program with 126. */
export function _bionic_suite_env(st: State, admission: string, tree: string): Sets<"BIONIC_GATE_ADMIT"> {
  return unwritten("_bionic_suite_env");
}

/** Can end the program with 126, another program's code. */
export function _bionic_suite_run(st: State & Voice, admission: string, tree: string, suite: string, ...args: string[]): Ends {
  return unwritten("_bionic_suite_run");
}

export function _bionic_suite_args(st: State, me: string, arg2: string, arg3: string, arg4: string, arg5: string): SetsStatus<"_BIONIC_SUITE_ADMIT" | "_BIONIC_SUITE_SHIFT", 0 | 2> {
  return unwritten("_bionic_suite_args");
}

export function bionic_suite_start(st: State & Voice, given: { readonly BIONIC_SUITE_SCRUB?: string } = {}, ...args: string[]): SetsStatus<"BIONIC_SUITE_PID", 0 | 2> {
  return unwritten("bionic_suite_start");
}

export function bionic_suite_exec(st: State & Voice, ...args: string[]): StatusOnly<number> {
  return unwritten("bionic_suite_exec");
}

export function bionic_fork_refused(st: State, log: string): StatusOnly<number> {
  return unwritten("bionic_fork_refused");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
