// agents-src/render.sh as a module.
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import type { Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, Status, Voice } from "../../payload/ts/shapes.ts";
import type { State } from "../../payload/ts/state.ts";

export function derive_roots(st: State): Sets<"BLOCK_DIR" | "MANIFEST"> {
  return unwritten("derive_roots");
}

/** Can end the program with 1. */
export function die(st: State, arg1: string): Ends {
  return unwritten("die");
}

export function plugin_version(st: State): PrintsSets<"PLUGIN_VERSION", 0 | 1> {
  return unwritten("plugin_version");
}

export function fill_line(st: State, text: string): SetsStatus<"FILLED"> {
  return unwritten("fill_line");
}

export function sha256_of(st: State, file: string): PrintsStatus {
  return unwritten("sha256_of");
}

export function plugin_rel(st: State, arg1: string): Prints {
  return unwritten("plugin_rel");
}

export function manifest_of_rendered(st: State, dir: string, rels: string): PrintsStatus {
  return unwritten("manifest_of_rendered");
}

export function generated_header(st: State, arg1: string): Prints {
  return unwritten("generated_header");
}

export function render_one(st: State, tmpl: string, tmpl_rel: string): PrintsStatus {
  return unwritten("render_one");
}

/** The script's own lines. */
export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {
  return unwritten("door");
}
