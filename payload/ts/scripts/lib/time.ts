// payload/scripts/lib/time.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _time_epoch(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_time_epoch");
}

export function iso_epoch(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("iso_epoch");
}

export function iso_now(st: State): PrintsStatus<number> {
  return unwritten("iso_now");
}

export function clock_epoch(st: State): PrintsStatus<number> {
  return unwritten("clock_epoch");
}

export function time_local(st: State, arg1: string, arg2: string, given: { readonly TZ?: string } = {}): PrintsStatus {
  return unwritten("time_local");
}

export function _time_fmt(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_time_fmt");
}

export function epoch_iso(st: State, epoch: string): PrintsStatus<number> {
  return unwritten("epoch_iso");
}

export function time_now(st: State): PrintsStatus<number> {
  return unwritten("time_now");
}

export function file_mtime(st: State, path: string): PrintsStatus<number> {
  return unwritten("file_mtime");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
