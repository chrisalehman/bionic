// The program is no copy of the shell: no module gives out one shell file's functions under their names, and no file of the repository
// says which function became which place of the program.
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import type { Project, Type } from "typescript/async";
import { FINAL_BUILD, run } from "../../tools/ts/recorded.ts";
import { FOLDERS } from "./imports.ts";
import { holds, ownMembers, PROGRAM, reading, valuesOf } from "./program.ts";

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

/** What nobody wrote for a reader of the repository: what git and the tools keep, and what is kept for a test, be it a past document or a tree with a fault. */
const KEPT = [".git", ".bionic", ".worktrees", "node_modules", "tests/fixtures", "tests/shape/breach"];
/** What a person wrote of the repository, in any kind of file but the shell's own. */
function written(root: string, folder = ""): readonly string[] {
  return readdirSync(join(root, folder), { withFileTypes: true }).flatMap((one) => {
    const path = join(folder, one.name);
    if (KEPT.includes(path) || one.name === "node_modules") return [];
    if (one.isDirectory()) return written(root, path);
    return one.isFile() && !one.name.endsWith(".sh") ? [path] : [];
  });
}
/** The names side by side in each object a value is, holds or gives back, and in what a class gives each object it makes together with what it keeps for all of them. */
async function groupsIn(project: Project, type: Type): Promise<readonly (readonly string[])[]> {
  const found: (readonly string[])[] = [];
  const met = new Set<number>();
  const visit = (one: Type): Promise<boolean> => holds(project, one, async (each) => {
    const made = await Promise.all((await each.getConstructSignatures()).map((how) => how.getReturnType()));
    found.push((await Promise.all([each, ...made].map(ownMembers))).flat().map(({ name }) => name));
    for (const given of [...made, ...(await Promise.all((await each.getCallSignatures()).map((how) => how.getReturnType())))]) await visit(given);
    return false;
  }, met);
  await visit(type);
  return found;
}

/** A place of the program: a file of it, by its path from the repository's root or from the program's folder. */
const PLACE = new RegExp(`(?:^|[^\\w/-])(?:${PROGRAM}|(?:${Object.keys(FOLDERS).join("|")})/)[\\w/-]+\\.ts\\b`);
/** The places from which a file is a table of them, and no sentence or comment that speaks of one. A place and its function stand on one line, or on two that follow each other. */
const A_TABLE = 3;

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const functions = shellFunctions();
  const copies = (await Promise.all(program.map(async (source) => {
    const given = await valuesOf(project, source);
    // An object or a class may hold them as a module does.
    const groups = [given.map(({ name }) => name), ...(await Promise.all(given.map(({ type }) => groupsIn(project, type)))).flat()].map((names) => names.map(bare));
    return [...functions].filter(([, theirs]) => {
      const own = new Set(theirs.map(bare));
      return groups.some((names) => {
        const shared = names.filter((name) => own.has(name)).length;
        // One name alone is a word two writers may both have chosen.
        return shared > 1 && shared * 2 > names.length;
      });
    }).map(([file]) => `${source.path}: gives out the functions of ${file}`);
  }))).flat();
  // A name of one word is a word of any sentence.
  const all = new Set([...functions.values()].flat().filter((name) => name.includes("_")));
  const tables = written(root).filter((path) => {
    const lines = readFileSync(join(root, path), "utf8").split("\n");
    const names = lines.map((line) => (line.match(/\w+/g) ?? []).some((word) => all.has(word)));
    return lines.filter((line, i) => PLACE.test(line) && names.slice(Math.max(i - 1, 0), i + 2).includes(true)).length >= A_TABLE;
  });
  return [...copies, ...tables.map((path) => `${path}: says which shell function became which place of the program`)];
});
