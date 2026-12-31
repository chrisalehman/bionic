// hooks/poker/judge.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsStatus, Sets, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function cur8_owed_waivers(st: State, facts_state_output: string, arg2?: string): Acts {
  return unwritten("cur8_owed_waivers");
}

export function cur8_unruled(st: State, ...args: string[]): PrintsStatus<0 | 1 | 2> {
  return unwritten("cur8_unruled");
}

export function cur8_awaiting_line(st: State): PrintsStatus<0> {
  return unwritten("cur8_awaiting_line");
}

export function cur8_unruled_line(st: State, AC: string): Prints {
  return unwritten("cur8_unruled_line");
}

export function cover_basis(st: State, plan: string, a: string, b: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("cover_basis");
}

export function cur8_unapproved_line(st: State): PrintsStatus<0> {
  return unwritten("cur8_unapproved_line");
}

export function cur8_stale_line(st: State): PrintsStatus<0> {
  return unwritten("cur8_stale_line");
}

export function cur8_release_holds(st: State, approved_head: string, working_head: string): StatusOnly {
  return unwritten("cur8_release_holds");
}

/** Can end the program with 1. */
export function cur8_approved_head(st: State): Acts {
  return unwritten("cur8_approved_head");
}

/** Can end the program with 1, 2, 3. */
export function cur7_judge(st: State, step: string): Sets<"PV_HEAD8" | "PV_INTEG"> {
  return unwritten("cur7_judge");
}

/** Takes the place of owed_list while cur7_judge runs. */
export function cur7_judge__owed_list(st: State, given: { readonly OWED_PLAN?: string; readonly OWED_ROOT?: string; readonly OWED_SID?: string } = {}): PrintsStatus<number> {
  return unwritten("cur7_judge__owed_list");
}

/** Takes the place of poker_owed_close while cur7_judge runs. */
export function cur7_judge__poker_owed_close(st: State, root: string, key: string, by: string, message = ""): Acts {
  return unwritten("cur7_judge__poker_owed_close");
}

/** Can end the program with 1, 2, 3. */
export function current_admit(st: State): Sets<"PV_HOW"> {
  return unwritten("current_admit");
}

export function advance_judge(st: State, PV_KEY: string): PrintsStatus<0 | 1 | 2 | 3> {
  return unwritten("advance_judge");
}

/** Can end the program with 0, 1, 2, 3, a code worked out as it runs. */
export function poker_verb_current(st: State & Voice): Ends {
  return unwritten("poker_verb_current");
}

export function judge_gate_hold(st: State, ...args: string[]): Sets<"_WG_HELD"> {
  return unwritten("judge_gate_hold");
}

/** Can end the program with 0, 1, 2, 3, a code worked out as it runs. */
export function poker_verb_judge(st: State & Voice, ...args: string[]): Ends {
  return unwritten("poker_verb_judge");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
