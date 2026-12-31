// payload/scripts/lib/notify.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, Sets, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function notify_file(st: State): Prints {
  return unwritten("notify_file");
}

export function notify_declared(st: State): StatusOnly {
  return unwritten("notify_declared");
}

export function notify_state(st: State): Prints {
  return unwritten("notify_state");
}

export function notify_why(st: State, ...args: string[]): Prints {
  return unwritten("notify_why");
}

export function notify_failed(st: State): PrintsStatus {
  return unwritten("notify_failed");
}

export function _notify_sum(st: State, topic: string, word = ""): Prints {
  return unwritten("_notify_sum");
}

export function _notify_value(st: State, file: string, key: string): Prints {
  return unwritten("_notify_value");
}

export function _notify_topic(st: State, from = ""): PrintsStatus {
  return unwritten("_notify_topic");
}

export function _notify_fail(st: State, why: string): Acts {
  return unwritten("_notify_fail");
}

export function notify_send(st: State, title: string, body: string, given: { readonly NOTIFY_KEY?: string; readonly NOTIFY_PRIORITY?: string } = {}): Sets<"NOTIFY_RC"> {
  return unwritten("notify_send");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
