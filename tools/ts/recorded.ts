// The one reader of the shell as git holds it at a commit, and of which commit that is: the one the new code is compared with
// and the recordings are made from.
import { spawnSync } from "node:child_process";
import { mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { ROOT } from "./sandbox.ts";

/** The commit a repository names in tools/record/COMMIT. That file is the one place to change when the commit moves. */
export function namedCommit(repository: string): string {
  const commit = readFileSync(join(repository, "tools/record/COMMIT"), "utf8").trim();
  if (!/^[0-9a-f]{40}$/.test(commit)) throw new Error(`tools/record/COMMIT names no whole commit: ${commit}`);
  return commit;
}
/** The commit of the shell that is recorded and that the new code is compared with. */
export const FINAL_BUILD = namedCommit(ROOT);

/** The lines of what a program prints, or of a table, without the empty ones. */
export const linesOf = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "");
/** The path of every file the repository holds at a commit. */
export const filesAt = (commit: string): readonly string[] => linesOf(git("ls-tree", "-r", "--name-only", commit));
/** A file as the repository holds it at a commit. */
export const fileAt = (commit: string, path: string): string => git("show", `${commit}:${path}`);
/** Writes every file of a commit into a new folder: the files alone, with no git directory, and so no remote. */
export function writeTree(commit: string, folder: string): void {
  const packed = run("git", ["archive", "--format=tar", commit]);
  mkdirSync(folder);
  run("tar", ["-xf", "-", "-C", folder], packed);
}

const git = (...args: readonly string[]): string => run("git", args).toString();
/** What a program prints that is started in the repository's folder, or in the one given. One that fails is an error with what it says. */
export function run(program: string, args: readonly string[], input?: Buffer, at: { readonly cwd: string; readonly env?: NodeJS.ProcessEnv } = { cwd: ROOT }): Buffer {
  const ran = spawnSync(program, args, { ...at, maxBuffer: 1 << 30, ...(input === undefined ? {} : { input }) });
  if (ran.status !== 0) throw new Error(`${program} ${args.join(" ")}: ${ran.error?.message ?? ran.stderr.toString()}`);
  return ran.stdout;
}
