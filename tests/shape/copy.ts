// The program is no copy of the shell: no module gives out one shell file's functions under their names, and no file of the repository
// says which function became which place of the program.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { FINAL_BUILD, run } from "../../tools/ts/recorded.ts";
import { FOLDERS } from "./imports.ts";
import { PROGRAM, reading, valuesOf } from "./program.ts";

/** A name as both languages write it: without its case, and without what stands between its words. */
const bare = (name: string): string => name.replaceAll(/[_-]/g, "").toLowerCase();

const DEFINITION = "^[[:blank:]]*(function[[:blank:]]+)?[A-Za-z_][A-Za-z0-9_-]*[[:blank:]]*\\(\\)";
/** The functions of each shell file of the last build in shell, but for its tests' own. */
function shellFunctions(): ReadonlyMap<string, readonly string[]> {
  const found = new Map<string, string[]>();
  for (const line of run("git", ["grep", "-oE", DEFINITION, FINAL_BUILD, "--", "*.sh", ":!tests"]).toString().split("\n")) {
    const [, file = "", name = ""] = /^[0-9a-f]+:([^:]+):\s*(?:function\s+)?([\w-]+)\s*\(\)$/.exec(line) ?? [];
    if (file !== "") found.set(file, [...(found.get(file) ?? []), name]);
  }
  return found;
}

const KEPT = ["tests/fixtures", "tests/shape/breach"];
/** What a person wrote of the repository, in the files that could hold a table: no shell, and nothing kept for a test, be it a past document or a tree with a fault. */
function written(root: string, folder = ""): readonly string[] {
  return readdirSync(join(root, folder), { withFileTypes: true }).flatMap((one) => {
    const path = join(folder, one.name);
    if (one.name.startsWith(".") || one.name === "node_modules" || KEPT.includes(path)) return [];
    if (one.isDirectory()) return written(root, path);
    return one.isFile() && /\.(?:ts|tsv|csv|json|jsonl|md|txt|ya?ml)$/.test(one.name) ? [path] : [];
  });
}
/** A place of the program: a file of it, by its path from the repository's root or from the program's folder. */
const PLACE = new RegExp(`(?:^|[^\\w/-])(?:${PROGRAM}|(?:${Object.keys(FOLDERS).join("|")})/)[\\w/-]+\\.ts\\b`);
/** The lines from which a file is a table of them, and no sentence or comment that speaks of one. */
const A_TABLE = 3;

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const functions = shellFunctions();
  const copies = (await Promise.all(program.map(async (source) => {
    const names = (await valuesOf(project, source)).map(({ name }) => bare(name));
    return [...functions].filter(([, theirs]) => {
      const own = new Set(theirs.map(bare));
      const shared = names.filter((name) => own.has(name)).length;
      // One name alone is a word two writers may both have chosen.
      return shared > 1 && shared * 2 > names.length;
    }).map(([file]) => `${source.path}: gives out the functions of ${file}`);
  }))).flat();
  // A name of one word is a word of any sentence.
  const all = new Set([...functions.values()].flat().filter((name) => name.includes("_")));
  const tables = written(root).filter((path) => {
    const lines = readFileSync(join(root, path), "utf8").split("\n").filter((line) => PLACE.test(line) && (line.match(/\w+/g) ?? []).some((word) => all.has(word)));
    return lines.length >= A_TABLE;
  });
  return [...copies, ...tables.map((path) => `${path}: says which shell function became which place of the program`)];
});
