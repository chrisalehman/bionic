// The handlers of setup's tools.
import { runningVersion } from "../operations/tools/setup.ts";
import { readEnvironment } from "../system/environment.ts";
import type { ToolHandler } from "./handler.ts";

export const setupVersion: ToolHandler = async () => {
  const found = await runningVersion(readEnvironment());
  if (!found.ok) return { did: false, says: { message: "setup-version-no-folder", facts: { name: found.error.name } } };
  const { version, folder } = found.value;
  return { did: true, says: { message: "setup-version", facts: { version: version ?? "", folder } } };
};
