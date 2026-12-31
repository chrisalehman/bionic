// payload/scripts/lib/loader.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _bl_try(st: State, arg1: string): SetsStatus<"BIONIC_LIB"> {
  return unwritten("_bl_try");
}

export function bionic_load(st: State): Sets<"BIONIC_LIB" | "BIONIC_LIB_MISSING" | "_bl_dir"> {
  return unwritten("bionic_load");
}

/** Can end the program with 0. */
export function loader_fail_open(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_open");
}

/** Can end the program with 2. */
export function loader_fail_closed(st: State, arg1 = ""): Ends {
  return unwritten("loader_fail_closed");
}

export function bionic_need(st: State, lib: string, marker: string): StatusOnly {
  return unwritten("bionic_need");
}

export function bionic_unread(st: State, arg1: string): Prints {
  return unwritten("bionic_unread");
}

export function bionic_unwritten(st: State, arg1: string): Prints {
  return unwritten("bionic_unwritten");
}

export function bionic_unloaded(st: State, arg1: string): Prints {
  return unwritten("bionic_unloaded");
}

export function log_text(st: State, arg1: string): Prints {
  return unwritten("log_text");
}

export function text_fold(st: State, text: string): PrintsStatus<number> {
  return unwritten("text_fold");
}

export function person_name(st: State, root: string): SetsStatus<"PERSON_NAME" | "PERSON_SAID"> {
  return unwritten("person_name");
}

export function bionic_loader_pin(st: State): Prints {
  return unwritten("bionic_loader_pin");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
