// The handlers of setup's tools.
import { runningVersion } from "../operations/tools/setup.ts";
import { readEnvironment } from "../system/environment.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const setup = {
  setup_run: NOT_BUILT,
  setup_list: NOT_BUILT,
  setup_doctor: NOT_BUILT,
  setup_dependency: NOT_BUILT,
  setup_version: async () => {
    const found = runningVersion(readEnvironment());
    if (!found.ok) return { did: false, says: [{ message: "setup-version-no-folder", facts: { name: found.error.name } }] };
    return { did: true, says: [{ message: "setup-version", facts: found.value }] };
  },
} as const satisfies HandlersIn<"setup">;
