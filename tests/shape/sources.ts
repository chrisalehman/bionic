// The source as text, for the sections of tests/shape.test.ts.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** Every TypeScript file under the folders, by its path in the repository. */
export function sources(...folders: readonly string[]): Map<string, string> {
  const found = new Map<string, string>();
  for (const folder of folders) {
    for (const name of readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" })) {
      if (name.endsWith(".ts")) found.set(`${folder}/${name}`, readFileSync(join(ROOT, folder, name), "utf8"));
    }
  }
  return found;
}
