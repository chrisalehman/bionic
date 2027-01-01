// A test file with several sections runs the files of the folder beside it, one section to a file, so that two writers never change
// one file. `tests/shape.test.ts` runs the section REMOVAL from `tests/shape/removal.ts`; tests/sections.tsv names them all.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

/** What a helper beside the sections may take of the test runner. A file that takes anything else of it holds tests. */
const HELPER = /^import \{ (?:(?:expect|(?:before|after)(?:All|Each))(?:, )?)+ \} from "bun:test";$/gm;

/** The folder that holds the sections of a test file. */
export const sectionFolder = (testFile: string): string => testFile.replace(/\.test\.ts$/, "");

/** The files of that folder that hold tests, in the order of their names. There is no folder until the first section is written. */
export function sectionFiles(testFile: string): readonly string[] {
  const folder = sectionFolder(testFile);
  if (!existsSync(folder)) return [];
  return readdirSync(folder).filter((name) => name.endsWith(".ts") && !name.endsWith(".test.ts")).sort().map((name) => join(folder, name))
    .filter((path) => /["'`]bun:test["'`]/.test(readFileSync(path, "utf8").replace(HELPER, "")));
}

/** Runs every section of the test file that calls this with its own path. */
export async function loadSections(testFile: string): Promise<void> {
  for (const path of sectionFiles(testFile)) await import(path);
}
