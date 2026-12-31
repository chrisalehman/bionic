// Which shell is the definition of right: the one git holds at the commit tools/record/COMMIT names. The table of functions is
// made from it and every translation is compared with it, so both ask here.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./fenced.ts";

/** The commit whose shell is the definition of right. */
export function recordedCommit(): string {
  const commit = readFileSync(join(ROOT, "tools/record/COMMIT"), "utf8").trim();
  if (!/^[0-9a-f]{40}$/.test(commit)) throw new Error(`tools/record/COMMIT names no commit: ${commit}`);
  return commit;
}
