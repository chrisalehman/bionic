// payload/scripts/lib/write-gate.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function write_gate_pipe(st: State, list: string): Prints {
  return unwritten("write_gate_pipe");
}

export function write_gate_or(st: State, list: string): Prints {
  return unwritten("write_gate_or");
}

export function write_gate_has(st: State, word: string, list: string): StatusOnly {
  return unwritten("write_gate_has");
}

export function write_gate_say(st: State, key: string, BASENAME: string, FILE_PATH: string, arg4: string, arg5: string, arg6: string): SetsStatus<"WG_DETAIL" | "WG_FACT" | "WG_FIX", 0 | 2> {
  return unwritten("write_gate_say");
}

export function write_gate_header_fault(st: State, mode: string, intent: string, rigor: string, scale: string, walk: string, arg6: string, cad: string, has_policy: string, pol: string, reg: string, architecture: string): SetsStatus<"WG_FAULT"> {
  return unwritten("write_gate_header_fault");
}

export function _write_gate_frame(st: State, fact: string, fix: string, arg3: string): Sets<"WG_FACT"> {
  return unwritten("_write_gate_frame");
}

export function write_gate_in_seal_home(st: State, home: string, W: string, path: string): StatusOnly {
  return unwritten("write_gate_in_seal_home");
}

export function write_gate_settings(st: State, root: string, path: string): StatusOnly {
  return unwritten("write_gate_settings");
}

export function write_gate_edit(st: State, file: string): Sets<"CONTENT" | "EDIT_APPLIED"> {
  return unwritten("write_gate_edit");
}

/** Can end the program with 0, 2. */
export function write_gate_refuse(st: State & Voice, ...args: string[]): Ends {
  return unwritten("write_gate_refuse");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
