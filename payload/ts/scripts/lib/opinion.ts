// payload/scripts/lib/opinion.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Later, Prints, PrintsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _opinion_arg(st: State, fact: string): Prints {
  return unwritten("_opinion_arg");
}

export function opinion_prompt(st: State, cause: string, decided: string, belongs: string): Prints {
  return unwritten("opinion_prompt");
}

export function opinion_sum(st: State, ...args: string[]): Prints {
  return unwritten("opinion_sum");
}

export function _opinion_said(st: State, answer: string, reason: string, secs = "", cost = "", existing = "", searched = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("_opinion_said");
}

export async function opinion_ask(st: State & Voice, ...args: string[]): Later<StatusOnly<0 | 1 | 2>> {
  return unwritten("opinion_ask");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
