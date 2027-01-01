// What a tree's repository says of it.
import { spawnSync } from "node:child_process";
import { dirname } from "node:path";

function asked(root: string, ...words: readonly string[]): string | null {
  const ran = spawnSync("git", words, { cwd: root, encoding: "utf8", maxBuffer: 1 << 26 });
  return ran.status === 0 ? ran.stdout.trim() : null;
}

/** The main checkout of a tree's repository, which has the project's settings and its records, or null for a tree that is in none. */
export function mainCheckout(root: string): string | null {
  const common = asked(root, "rev-parse", "--path-format=absolute", "--git-common-dir");
  return common === null ? null : dirname(common);
}

/** The files that stand in the tree as a commit has them, or null where there is no such commit. */
export function sameAsIn(root: string, commit: string): ReadonlySet<string> | null {
  const changed = /^[0-9a-f]{7,40}$/.test(commit) ? asked(root, "diff", "--name-only", commit, "--") : null;
  const known = asked(root, "ls-files");
  if (changed === null || known === null) return null;
  const files = new Set(known.split("\n"));
  for (const path of changed.split("\n")) files.delete(path);
  return files;
}
