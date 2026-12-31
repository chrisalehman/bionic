// payload/scripts/lib/dispatch.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, Sets, SetsStatus, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _dispatch_words(st: State, arg1: string, arg2: string, arg3: string): Sets<"DISPATCH_DETAIL" | "DISPATCH_FACT" | "DISPATCH_FIX"> {
  return unwritten("_dispatch_words");
}

export function _dispatch_role(st: State, arg1: string): Prints {
  return unwritten("_dispatch_role");
}

export function _dispatch_brief(st: State, fact: string, fix: string, why: string, name: string, bound: string, path: string, hook: string, frow: string): Acts {
  return unwritten("_dispatch_brief");
}

export function dispatch_say(st: State, key: string, facts: string, a: string, arg4: string, arg5: string, arg6: string, arg7 = "", arg8 = "", arg9 = "", arg10 = "", arg11 = ""): SetsStatus<"DISPATCH_DETAIL" | "DISPATCH_FACT" | "DISPATCH_FIX" | "DISPATCH_HOLDERS", 0 | 2> {
  return unwritten("dispatch_say");
}

/** Can end the program with 0, 2. */
export function dispatch_refuse(st: State & Voice, wire: string, ...args: string[]): Ends {
  return unwritten("dispatch_refuse");
}

export function dispatch_finding(st: State, ...args: string[]): Sets<"_DISPATCH_FIRST_DETAIL" | "_DISPATCH_LINES" | "_DISPATCH_N"> {
  return unwritten("dispatch_finding");
}

/** Can end the program with 0, 2. */
export function dispatch_refuse_findings(st: State & Voice): Acts {
  return unwritten("dispatch_refuse_findings");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
