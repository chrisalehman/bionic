// payload/scripts/lib/handoff.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _handoff_root(st: State, plan: string, root: string): PrintsStatus {
  return unwritten("_handoff_root");
}

export function handoff_home_file(st: State, root: string, slug: string): Prints {
  return unwritten("handoff_home_file");
}

export function handoff_slug(st: State, text: string): Prints {
  return unwritten("handoff_slug");
}

export function handoff_pointer_of(st: State, plan: string, root = ""): Prints {
  return unwritten("handoff_pointer_of");
}

export function handoff_default_of(st: State, plan: string, root: string): PrintsStatus {
  return unwritten("handoff_default_of");
}

export function handoff_compose(st: State, input: string): Prints {
  return unwritten("handoff_compose");
}

export function handoff_steps_typed(st: State, composed: string): PrintsStatus<number> {
  return unwritten("handoff_steps_typed");
}

export function handoff_redact(st: State, input: string, count_file: string): Prints {
  return unwritten("handoff_redact");
}

export function handoff_line(st: State, arg1: string, arg2: string): Prints {
  return unwritten("handoff_line");
}

export function handoff_is_one(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("handoff_is_one");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
