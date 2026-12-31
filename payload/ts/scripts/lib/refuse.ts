// payload/scripts/lib/refuse.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _refuse_fold_detail(st: State, _d: string): Prints {
  return unwritten("_refuse_fold_detail");
}

export function refuse_channel(st: State, mode: string, field: string): PrintsStatus {
  return unwritten("refuse_channel");
}

export function refuse_modes(st: State): Prints {
  return unwritten("refuse_modes");
}

export function refuse_ordinary(st: State): Prints {
  return unwritten("refuse_ordinary");
}

export function refuse_ordinary_exit(st: State, key: string, code: string): Prints {
  return unwritten("refuse_ordinary_exit");
}

export function _refuse_words(st: State, string: string): Prints {
  return unwritten("_refuse_words");
}

export function _refuse_json_escape(st: State, s: string): Prints {
  return unwritten("_refuse_json_escape");
}

/** Can end the program with 2. */
export function _refuse_selfrefuse(st: State, fact: string, fix: string): Ends {
  return unwritten("_refuse_selfrefuse");
}

export function _refuse_bytecut(st: State, s: string, n: string): Prints {
  return unwritten("_refuse_bytecut");
}

export function _refuse_log_need(st: State, verb: string, fix: string, fact: string): Acts {
  return unwritten("_refuse_log_need");
}

export function refuse_duty_path(st: State, root: string, sid: string): PrintsStatus {
  return unwritten("refuse_duty_path");
}

export function _refuse_duty_keep(st: State, text: string): StatusOnly {
  return unwritten("_refuse_duty_keep");
}

/** Can end the program with 0, 2. */
export function refuse(st: State & Voice, mode: string, verb: string, fact: string, fix: string, detail: string): Ends {
  return unwritten("refuse");
}

export function refuse_plugin_root(st: State): Prints {
  return unwritten("refuse_plugin_root");
}

export function refuse_quote(st: State, word: string): Prints {
  return unwritten("refuse_quote");
}

export function refuse_shell_word(st: State, word: string, placeholder = ""): Prints {
  return unwritten("refuse_shell_word");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
