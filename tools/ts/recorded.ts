// Which shell is the definition of right: the one git holds at the commit tools/record/COMMIT names. The table of functions is
// made from it, every translation is compared with it, and the launchers take their words from it, so all ask here.
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./sandbox.ts";

/** The commit whose shell is the definition of right. */
export function recordedCommit(): string {
  const commit = readFileSync(join(ROOT, "tools/record/COMMIT"), "utf8").trim();
  if (!/^[0-9a-f]{40}$/.test(commit)) throw new Error(`tools/record/COMMIT names no commit: ${commit}`);
  return commit;
}

/** The path of every file the repository holds at a commit. */
export const filesAt = (commit: string): readonly string[] => git("ls-tree", "-r", "--name-only", commit).split("\n").filter((path) => path !== "");
/** A file as the repository holds it at a commit. */
export const fileAt = (commit: string, path: string): string => git("show", `${commit}:${path}`);

function git(...args: readonly string[]): string {
  const ran = spawnSync("git", args, { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 28 });
  if (ran.status !== 0) throw new Error(`git ${args.join(" ")}: ${ran.stderr}`);
  return ran.stdout;
}
