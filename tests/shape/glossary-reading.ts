// The named reader's reading. A test finds only the words it is given; whether one thing has two names, and whether a word that was
// replaced in one sense stands in that sense, a person or an agent reads. The record of that reading names the commit that was read, and
// it is worth nothing for a file that has changed since.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { mainCheckout, sameAsIn } from "./repository.ts";

const RECORDS = ".bionic/docs/record";
const NAME = "glossary-reading.md";
/** A line of the record: the commit that was read, and the files where it was not all of them. */
const READ = /^read: (\S+)((?: \S+)*)$/gm;

/** What is wrong with the readings that are kept, or why there is nothing to hold the files to. */
export function readingFaults(root: string, files: readonly string[]): { readonly faults: readonly string[] } | { readonly none: string } {
  const project = mainCheckout(root);
  if (project === null) return { none: "the tree is in no repository" };
  const records = join(project, RECORDS);
  const kept = (existsSync(records) ? readdirSync(records) : []).map((folder) => `${folder}/${NAME}`).filter((path) => existsSync(join(records, path))).sort();
  if (kept.length === 0) return { none: "no reading is kept yet" };

  const faults: string[] = [];
  const waiting = new Set(files);
  for (const path of kept) {
    const lines = [...readFileSync(join(records, path), "utf8").matchAll(READ)];
    if (lines.length === 0) faults.push(`${RECORDS}/${path}: has no line that says what commit was read`);
    for (const [, commit = "", named = ""] of lines) {
      const same = sameAsIn(root, commit);
      if (same === null) faults.push(`${RECORDS}/${path}: was made of a commit that is not here: ${commit}`);
      else for (const file of named === "" ? files : named.trim().split(" ")) if (same.has(file)) waiting.delete(file);
    }
  }
  return { faults: [...faults, ...[...waiting].map((file) => `${file}: is newer than the named reader's reading`)] };
}
