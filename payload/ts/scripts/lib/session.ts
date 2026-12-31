// payload/scripts/lib/session.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function session_id(st: State, payload_sid = ""): PrintsStatus {
  return unwritten("session_id");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
