// What setup's tools do.
import { failed, type Result, succeeded } from "../../core/result.ts";
import { BIONIC_VERSION } from "../../core/version.ts";
import type { Environment, NoFolder } from "../../system/environment.ts";

export interface RunningVersion {
  readonly version: string;
  readonly folder: string;
}
/** Which bionic runs in this session. The folder is the one the core was started from, so no registry of plugins is asked. */
export function runningVersion({ plugin }: Pick<Environment, "plugin">): Result<RunningVersion, NoFolder> {
  return plugin.ok ? succeeded({ version: BIONIC_VERSION, folder: plugin.value }) : failed(plugin.error);
}
