// What setup's tools do.
import { failed, type Result, succeeded } from "../../core/result.ts";
import { PLUGIN_DECLARATION, versionIn } from "../../formats/documents/plugin-declaration.ts";
import type { Environment, NoFolder } from "../../system/environment.ts";
import { readBytes } from "../../system/files.ts";

export interface RunningVersion {
  /** Null where the plugin's declaration names none. */
  readonly version: string | null;
  readonly folder: string;
}
/** Which bionic runs in this session. The folder is the one the core was started from, so no registry of plugins is asked. */
export async function runningVersion({ plugin }: Pick<Environment, "plugin">): Promise<Result<RunningVersion, NoFolder>> {
  if (!plugin.ok) return failed(plugin.error);
  return succeeded({ version: versionIn(await readBytes(`${plugin.value}/${PLUGIN_DECLARATION}`)), folder: plugin.value });
}
