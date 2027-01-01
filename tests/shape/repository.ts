// What a tree's repository says of it.
import { dirname } from "node:path";
import { commonFolder } from "../../tools/ts/record.ts";
import { git } from "../support/host.ts";

/** What git answers, or null where it refuses the question. */
function orNone(ask: () => string): string | null {
  try {
    return ask();
  } catch {
    return null;
  }
}

/** The main checkout of a tree's repository, which has the project's settings and its records, or null for a tree that is in none. */
export function mainCheckout(root: string): string | null {
  const common = orNone(() => commonFolder(root));
  return common === null ? null : dirname(common);
}

/** The files that stand in the tree as a commit has them, or null where there is no such commit. */
export function sameAsIn(root: string, commit: string): ReadonlySet<string> | null {
  const changed = /^[0-9a-f]{7,40}$/.test(commit) ? orNone(() => git(root, "diff", "--name-only", commit, "--")) : null;
  const known = orNone(() => git(root, "ls-files"));
  if (changed === null || known === null) return null;
  const files = new Set(known.split("\n"));
  for (const path of changed.split("\n")) files.delete(path);
  return files;
}
