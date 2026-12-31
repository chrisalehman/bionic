// payload/scripts/lib/resources.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function _res_suite_cores(st: State): Prints {
  return unwritten("_res_suite_cores");
}

export function _res_hundredths(st: State, v: string): Prints {
  return unwritten("_res_hundredths");
}

export function _res_clamp(st: State, n: string, min: string, max: string): Prints {
  return unwritten("_res_clamp");
}

export function _res_is_uint(st: State, string: string): StatusOnly {
  return unwritten("_res_is_uint");
}

export function _res_load_1m(st: State): Prints {
  return unwritten("_res_load_1m");
}

export function _res_free_pct(st: State): Prints {
  return unwritten("_res_free_pct");
}

export function _res_swap_pct(st: State): Prints {
  return unwritten("_res_swap_pct");
}

export function _res_is_pct(st: State, arg1: string): StatusOnly {
  return unwritten("_res_is_pct");
}

export function _res_cores(st: State): Prints {
  return unwritten("_res_cores");
}

export function _res_host_cores(st: State): Prints {
  return unwritten("_res_host_cores");
}

export function _res_cgroup_root(st: State): PrintsStatus {
  return unwritten("_res_cgroup_root");
}

export function _res_quota_bound(st: State): PrintsStatus {
  return unwritten("_res_quota_bound");
}

export function _res_cpu_quota(st: State, cgroup_root: string): PrintsStatus {
  return unwritten("_res_cpu_quota");
}

export function _res_now(st: State): PrintsStatus<number> {
  return unwritten("_res_now");
}

export function _res_used_pct(st: State): Prints {
  return unwritten("_res_used_pct");
}

export function _res_busy_now(st: State, span: string, nofeed = ""): PrintsStatus<number> {
  return unwritten("_res_busy_now");
}

export function _res_busy_cores(st: State): PrintsStatus<number> {
  return unwritten("_res_busy_cores");
}

export function _res_running(st: State): PrintsStatus<number> {
  return unwritten("_res_running");
}

export function _res_busy_cores_5m(st: State): PrintsStatus<number> {
  return unwritten("_res_busy_cores_5m");
}

export function _res_cgroup_usage(st: State, cgroup_root: string): PrintsStatus {
  return unwritten("_res_cgroup_usage");
}

export function _res_cgroup_busy(st: State, span: string, cores: string, arg3: string): PrintsStatus {
  return unwritten("_res_cgroup_busy");
}

export function resources_probe(st: State): Prints {
  return unwritten("resources_probe");
}

export function resources_budget(st: State, cores: string, mem_gb: string, disk_gb: string): PrintsStatus<0 | 2> {
  return unwritten("resources_budget");
}

export function _pressure_ring_path(st: State): Prints {
  return unwritten("_pressure_ring_path");
}

export function _pressure_window_lines(st: State, ring: string, now: string): PrintsStatus<number> {
  return unwritten("_pressure_window_lines");
}

export function _pressure_ring_lines(st: State, arg1: string): Prints {
  return unwritten("_pressure_ring_lines");
}

export function pressure_sample(st: State, cores = ""): StatusOnly<0 | 2> {
  return unwritten("pressure_sample");
}

export function pressure_level(st: State, ceiling = ""): PrintsStatus<0 | 2> {
  return unwritten("pressure_level");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
