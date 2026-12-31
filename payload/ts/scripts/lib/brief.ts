// payload/scripts/lib/brief.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function sanitize(st: State, value: string, max_chars: string, field_name = ""): PrintsStatus<number> {
  return unwritten("sanitize");
}

export function brief_contract(st: State, text: string): Prints {
  return unwritten("brief_contract");
}

export function brief_field(st: State, lines: string, kind: string): Prints {
  return unwritten("brief_field");
}

export function brief_sum(st: State, file: string): PrintsStatus {
  return unwritten("brief_sum");
}

export function brief_mark(st: State, row: string, name: string, sum: string): Prints {
  return unwritten("brief_mark");
}

export function brief_named(st: State, prompt: string): PrintsStatus {
  return unwritten("brief_named");
}

export function brief_file_read(st: State, root: string, p: string): Sets<"BRIEF_FILE_NAME" | "BRIEF_FILE_REL" | "BRIEF_FILE_ROW" | "BRIEF_FILE_STATE" | "BRIEF_FILE_SUM" | "BRIEF_FILE_TEXT"> {
  return unwritten("brief_file_read");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
