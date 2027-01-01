// The one reader of the shell as git holds it at a commit, and the two commits that are read: the one the new code is compared
// with, and the one the recordings are made from, which tools/record/COMMIT names.
import { spawnSync } from "node:child_process";
import { mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./sandbox.ts";

/** The commit of the shell the new code is compared with. This is the one place to change when that commit moves. */
export const FINAL_BUILD = "50e7c13e285284e823e425fbeade6be033b7d424";

/** The commit whose shell is recorded. */
export function recordedCommit(): string {
  const commit = readFileSync(join(ROOT, "tools/record/COMMIT"), "utf8").trim();
  if (!/^[0-9a-f]{40}$/.test(commit)) throw new Error(`tools/record/COMMIT names no commit: ${commit}`);
  return commit;
}

/** The path of every file the repository holds at a commit. */
export const filesAt = (commit: string): readonly string[] => git("ls-tree", "-r", "--name-only", commit).split("\n").filter((path) => path !== "");
/** A file as the repository holds it at a commit. */
export const fileAt = (commit: string, path: string): string => git("show", `${commit}:${path}`);
/** Writes every file of a commit into a new folder: the files alone, with no git directory, and so no remote. */
export function writeTree(commit: string, folder: string): void {
  const packed = run("git", ["archive", "--format=tar", commit]);
  mkdirSync(folder);
  run("tar", ["-xf", "-", "-C", folder], packed);
}

const git = (...args: readonly string[]): string => run("git", args).toString();
function run(program: string, args: readonly string[], input?: Buffer): Buffer {
  const ran = spawnSync(program, args, { cwd: ROOT, maxBuffer: 1 << 28, ...(input === undefined ? {} : { input }) });
  if (ran.status !== 0) throw new Error(`${program} ${args.join(" ")}: ${ran.error?.message ?? ran.stderr.toString()}`);
  return ran.stdout;
}
