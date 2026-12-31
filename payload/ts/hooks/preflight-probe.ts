// hooks/preflight-probe.sh as a module.
import { unwritten } from "../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, Status, StatusOnly, Voice } from "../shapes.ts";
import type { State } from "../state.ts";

export function say(st: State, arg1: string): Prints {
  return unwritten("say");
}

export function warn(st: State, arg1: string): Prints {
  return unwritten("warn");
}

export function die(st: State, arg1: string): Acts {
  return unwritten("die");
}

export function attestation_version_supported(st: State, version_string: string): StatusOnly {
  return unwritten("attestation_version_supported");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1: string): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function fail_probe(st: State, message: string): PrintsSets<"BLOCKING_FAILED"> {
  return unwritten("fail_probe");
}

export function pass_probe(st: State, arg1: string): Prints {
  return unwritten("pass_probe");
}

export function prune_stale_attestations(st: State): Acts {
  return unwritten("prune_stale_attestations");
}

export function report_roster_coverage(st: State, sid: string, tdir: string): PrintsStatus {
  return unwritten("report_roster_coverage");
}

export function _pf(st: State, arg1: string): Prints {
  return unwritten("_pf");
}

export function release_lock(st: State): Sets<"LOCK_HELD"> {
  return unwritten("release_lock");
}

/** Can end the program with 2. */
export function abort_write(st: State, message: string): Ends {
  return unwritten("abort_write");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
