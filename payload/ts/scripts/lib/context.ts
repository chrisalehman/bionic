// payload/scripts/lib/context.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { Handed, Part, State } from "../../state.ts";

export function _bionic_jq_fill(st: State): SetsStatus<"_BIONIC_JQ_AGENTID" | "_BIONIC_JQ_AGENTTYPE" | "_BIONIC_JQ_BG" | "_BIONIC_JQ_BTIDS" | "_BIONIC_JQ_CWD" | "_BIONIC_JQ_EVENT" | "_BIONIC_JQ_HASBT" | "_BIONIC_JQ_SID" | "_BIONIC_JQ_STATE" | "_BIONIC_JQ_STOPACT" | "_BIONIC_JQ_TIMEOUT" | "_BIONIC_JQ_TOOL" | "_BIONIC_JQ_TRANSCR"> {
  return unwritten("_bionic_jq_fill");
}

export function bionic_jq(st: State, arg1: string): Prints {
  return unwritten("bionic_jq");
}

/** Reads standard input. */
export function bionic_context(st: State): SetsStatus<"BIONIC_CWD" | "BIONIC_ENGAGED" | "BIONIC_INPUT" | "BIONIC_ROOT" | "BIONIC_RUN_PLAN" | "BIONIC_RUN_WORD" | "BIONIC_SID"> {
  return unwritten("bionic_context");
}

export function _bionic_walk(st: State, dir: string): Sets<"_BIONIC_ROOT_ANSWER" | "_BIONIC_ROOT_REPORT"> {
  return unwritten("_bionic_walk");
}

export function bionic_engaged_raw(st: State): StatusOnly {
  return unwritten("bionic_engaged_raw");
}

/** Can end the program with 0, 2. */
export function bionic_nothing_to_read(st: State & Voice, hook: string): Acts {
  return unwritten("bionic_nothing_to_read");
}

export function bionic_judged(st: State): StatusOnly {
  return unwritten("bionic_judged");
}

/** Can end the program with 0, 2. */
export async function _bionic_deadline_hit(st: State & Voice, handler: Handed, ...args: string[]): Later<Acts> {
  return unwritten("_bionic_deadline_hit");
}

export function _bionic_deadline_close(st: State): StatusOnly {
  return unwritten("_bionic_deadline_close");
}

export function _bionic_deadline_secs(st: State, arg1: string): SetsStatus<"BIONIC_DEADLINE_SECS"> {
  return unwritten("_bionic_deadline_secs");
}

export function _bionic_deadline_sleeper(st: State & Voice): Sets<"BIONIC_DEADLINE_PID"> {
  return unwritten("_bionic_deadline_sleeper");
}

export function bionic_deadline_arm(st: State & Voice, key: string, handler: Handed, ...args: string[]): StatusOnly {
  return unwritten("bionic_deadline_arm");
}

export function _bionic_late_count(st: State): SetsStatus<"_BIONIC_LATE_F" | "_BIONIC_LATE_N"> {
  return unwritten("_bionic_late_count");
}

export async function _bionic_deadline_child(st: State & Voice, body: Handed, ...args: string[]): Later<StatusOnly<number>> {
  return unwritten("_bionic_deadline_child");
}

export async function _bionic_deadline_recorder(st: State & Voice, recorder: Handed): Later<StatusOnly<number>> {
  return unwritten("_bionic_deadline_recorder");
}

/** Can end the program with 0, 2, 3. */
export async function bionic_deadline_group(st: State & Voice, key: string, body: Part, recorder: Part, verb: string, thing: string, fix: string): Later<StatusOnly<number>> {
  return unwritten("bionic_deadline_group");
}

export function bionic_deadline_passed(st: State, arg1: string): Prints {
  return unwritten("bionic_deadline_passed");
}

/** Can end the program with 0, 1, a code worked out as it runs. */
export function _bionic_deadline_late(st: State & Voice): Sets<"BIONIC_DEADLINE_LIVE"> {
  return unwritten("_bionic_deadline_late");
}

export function _bionic_deadline_words(st: State, arg1: string, arg2: string, arg3: string, arg4: string): Sets<"_BIONIC_DEADLINE_ERR"> {
  return unwritten("_bionic_deadline_words");
}

export function bionic_deadline_disarm(st: State): Sets<"BIONIC_DEADLINE_LIVE"> {
  return unwritten("bionic_deadline_disarm");
}

export function bionic_deadline_stop(st: State): Sets<"BIONIC_DEADLINE_LIVE" | "BIONIC_DEADLINE_PID"> {
  return unwritten("bionic_deadline_stop");
}

/** Can end the program with 0, 2. */
export function bionic_deadline_refuse(st: State & Voice, ...args: string[]): Ends {
  return unwritten("bionic_deadline_refuse");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
