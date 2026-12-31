// payload/scripts/lib/observe.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function file_size(st: State, path: string): Prints {
  return unwritten("file_size");
}

export function agent_log_newest(st: State, id: string, proj: string): PrintsStatus {
  return unwritten("agent_log_newest");
}

export function slugify(st: State, arg1: string): Prints {
  return unwritten("slugify");
}

export function fmt_epoch(st: State, arg1: string): Prints {
  return unwritten("fmt_epoch");
}

export function fmt_age(st: State, s: string): Prints {
  return unwritten("fmt_age");
}

export function observe_claims_live(st: State, pat: string): StatusOnly<number> {
  return unwritten("observe_claims_live");
}

export function parse_seconds(st: State, raw: string): PrintsStatus {
  return unwritten("parse_seconds");
}

export function observe_abs_path(st: State, path: string): Prints {
  return unwritten("observe_abs_path");
}

export function observe_roster_walk(st: State, key: string): Sets<"OBS_ROW_BY_ID" | "OBS_ROW_BY_NAME" | "OBS_ROW_WITH_ID"> {
  return unwritten("observe_roster_walk");
}

export function observe_agent(st: State, target: string, ...args: string[]): SetsStatus<"OBS_ADOPTED_FROM" | "OBS_CADENCE" | "OBS_CADENCE_S" | "OBS_CADENCE_SOURCE" | "OBS_CLAIMS" | "OBS_CLAIMS_NAMED" | "OBS_CLAIMS_SOURCE" | "OBS_CLASS" | "OBS_DELIVERABLES" | "OBS_DELIV_MISMATCH" | "OBS_DELIV_PATHS" | "OBS_DELIV_STATE" | "OBS_DESC" | "OBS_ID" | "OBS_LOG" | "OBS_LOG_AGE" | "OBS_LOG_MTIME" | "OBS_LOG_SIZE" | "OBS_MODEL" | "OBS_NAME" | "OBS_NOW" | "OBS_OK" | "OBS_OURS_BECAUSE" | "OBS_PROGRESS" | "OBS_PROGRESS_ABS" | "OBS_PROGRESS_AGE" | "OBS_PROGRESS_MISMATCH" | "OBS_PROGRESS_MTIME" | "OBS_PROGRESS_NAMED" | "OBS_PROGRESS_STATE" | "OBS_ROW" | "OBS_SESSION" | "OBS_TYPE"> {
  return unwritten("observe_agent");
}

export function observe_class(st: State): PrintsSets<"OBS_CLASS"> {
  return unwritten("observe_class");
}

export function observe_machine_line(st: State): Prints {
  return unwritten("observe_machine_line");
}

export function observe_look_line(st: State): Prints {
  return unwritten("observe_look_line");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
