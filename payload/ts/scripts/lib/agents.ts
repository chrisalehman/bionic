// payload/scripts/lib/agents.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _la_iso_epoch(st: State, ts: string): Prints {
  return unwritten("_la_iso_epoch");
}

export function _la_norm_ts(st: State, ts: string): Prints {
  return unwritten("_la_norm_ts");
}

export function _la_scan(st: State, transcript: string): PrintsStatus<number> {
  return unwritten("_la_scan");
}

export function _la_body(st: State, transcript: string, tool_use_id: string): PrintsStatus<number> {
  return unwritten("_la_body");
}

export function _la_parse_teammates(st: State, input: string): PrintsStatus<number> {
  return unwritten("_la_parse_teammates");
}

export function _la_cache_key(st: State, f: string): Prints {
  return unwritten("_la_cache_key");
}

export function _la_ensure(st: State, arg1: string): SetsStatus<"_LA_CACHE_KEY" | "_LA_STOPS_KEY", 0 | 3 | 4> {
  return unwritten("_la_ensure");
}

export function live_agents(st: State, arg1: string): PrintsStatus<0 | 3 | 4> {
  return unwritten("live_agents");
}

export function _la_calls_of(st: State, input: string, S: string): PrintsStatus<number> {
  return unwritten("_la_calls_of");
}

export function live_stops(st: State, arg1: string): Prints {
  return unwritten("live_stops");
}

export function live_messages(st: State, arg1: string): Prints {
  return unwritten("live_messages");
}

export function _la_read(st: State, transcript: string): Sets<"_LA_CACHE_ERR" | "_LA_CACHE_RC"> {
  return unwritten("_la_read");
}

export function live_agents_status(st: State, transcript: string, want: string): PrintsSets<"_LA_STATUS_WORD", 0 | 1 | 2 | 3 | 4> {
  return unwritten("live_agents_status");
}

export function live_row_open(st: State, arg1: string, name: string): StatusOnly<0 | 1 | 2 | 3 | 4> {
  return unwritten("live_row_open");
}

export function live_agents_since_answer(st: State, tr: string): PrintsStatus<0 | 3 | 4> {
  return unwritten("live_agents_since_answer");
}

export function live_agents_now(st: State, arg1: string): PrintsStatus<0 | 3 | 4> {
  return unwritten("live_agents_now");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
