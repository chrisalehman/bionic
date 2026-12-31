// payload/scripts/lib/fold.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, Sets } from "../../shapes.ts";
import type { Duty, State } from "../../state.ts";

export function fold_block(st: State, arg1: string, arg2: string, arg3: string, arg4: string, arg5: string): Sets<"_BF_PEND_DETAIL" | "_BF_PEND_FACT" | "_BF_PEND_FIX" | "_BF_PEND_MODE" | "_BF_PEND_VERB"> {
  return unwritten("fold_block");
}

export function fold_context(st: State, text: string): Sets<"_BF_PEND_CONTEXT"> {
  return unwritten("fold_context");
}

export function fold_ask(st: State, words: string): Sets<"_BF_PEND_ASK"> {
  return unwritten("fold_ask");
}

export function fold_update_input(st: State, json_object: string): Sets<"_BF_PEND_UPDATED_INPUT"> {
  return unwritten("fold_update_input");
}

export function _fold_clear_pending(st: State): Sets<"_BF_PEND_ASK" | "_BF_PEND_CONTEXT" | "_BF_PEND_DETAIL" | "_BF_PEND_FACT" | "_BF_PEND_FIX" | "_BF_PEND_MODE" | "_BF_PEND_UPDATED_INPUT" | "_BF_PEND_VERB"> {
  return unwritten("_fold_clear_pending");
}

export function _fold_emit_context(st: State, _e: string, _c: string, _u = "", _a = ""): Prints {
  return unwritten("_fold_emit_context");
}

export function bionic_fold(st: State, event: string, ...duties: (readonly [name: string, duty: Duty])[]): PrintsSets<"BIONIC_FOLD_ASKED", 0 | 2 | 3> {
  return unwritten("bionic_fold");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
