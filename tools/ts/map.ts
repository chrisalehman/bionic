// Writes the map of functions: for each function of the shipped shell at the commit tools/record/COMMIT names, the file and name
// it has there and the module and name of its place in the translation.
//
//   bun tools/ts/map.ts
//
// A place that is a shell file is a function of the one script that stays shell. Two forms of one function, of which bash takes
// the one for its version, have a line each and one place.
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { type Place, places } from "./declare.ts";
import { ROOT } from "./fenced.ts";
import { recordedCommit } from "./recorded.ts";
import { shellAt, tableOf } from "./table.ts";

export const MAP = "payload/ts/MAP.tsv";
const COLUMNS = ["file", "function", "module", "name"];

export function mapText(found: readonly Place[], commit: string): string {
  const rows = found.map(({ file, name, module, as }) => [file, name, module, as].join("\t"));
  return [
    "# Written by tools/ts/map.ts, never by hand: where each function of the shipped shell is in the translation.",
    `# Shell of commit ${commit}`,
    `# Functions: ${found.length}`,
    COLUMNS.join("\t"),
    ...rows,
    "",
  ].join("\n");
}

if (import.meta.main) {
  const commit = recordedCommit();
  const found = places(tableOf(shellAt(commit)));
  writeFileSync(join(ROOT, MAP), mapText(found, commit));
  process.stdout.write(`${found.length} functions in ${MAP}\n`);
}
