// payload/scripts/lib/host.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, PrintsStatus, SetsStatus } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function host_gh(st: State, given: { readonly GH_TOKEN?: string; readonly GITHUB_TOKEN?: string } = {}, ...args: string[]): PrintsStatus<number> {
  return unwritten("host_gh");
}

export function host_account(st: State, repo: string, push = ""): SetsStatus<"HOST_ACCOUNT" | "HOST_WHY", 0 | 1 | 3> {
  return unwritten("host_account");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
