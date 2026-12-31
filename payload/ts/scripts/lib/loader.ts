// payload/scripts/lib/loader.sh as a module.
import { status } from "../../kit/codes.ts";
import { quiet } from "../../kit/out.ts";
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import { isDefined, LIBRARIES, type State } from "../../state.ts";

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

/** The program holds every library, so none is looked for in a folder, neither in `BIONIC_LIB` nor in the loader's own. */
export function bionic_need(st: State, lib: string, marker: string): StatusOnly {
  if (isDefined(st, marker)) return 0;
  const file = `payload/scripts/lib/${lib}`;
  const own = LIBRARIES.get(file);
  if (own === undefined) return 1;
  // Two libraries need each other. Each defines what the other asks for before it asks, so its functions count from the start.
  st.loaded = new Set([...st.loaded, file]);
  quiet(st, () => { own(st); });
  return status(isDefined(st, marker));
}

export function bionic_unread(st: State, arg1: string): Prints {
  return `${arg1} could not be read`;
}

export function bionic_unwritten(st: State, arg1: string): Prints {
  return `${arg1} could not be written`;
}

export function bionic_unloaded(st: State, arg1: string): Prints {
  return `${arg1} could not be loaded from ${st.BIONIC_LIB || st._bionic_loader_dir || "the plugin lib/"}; reinstall the plugin (claude plugin install bionic@bionic)`;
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
