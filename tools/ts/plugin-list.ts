// Writes the plugin's list of events, hooks/hooks.json, from the table of events. It is run by hand after the table changed: bun tools/ts/plugin-list.ts
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { pluginList } from "../../payload/ts/claude-code/list-source.ts";
import { jsonFile } from "../../payload/ts/core/text/json.ts";
import { ROOT } from "./sandbox.ts";

/** The file's place in the repository, where Claude Code looks for it. */
export const PLUGIN_LIST = "hooks/hooks.json";
export const printed = (): string => jsonFile(pluginList());

if (import.meta.main) writeFileSync(join(ROOT, PLUGIN_LIST), printed());
