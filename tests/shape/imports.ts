// The order of the imports: which folder of the program may import which, and which module of the domain which. An import against it
// is how two parts come to need each other.
import { readdirSync } from "node:fs";
import { join, relative } from "node:path";
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import type { Project } from "typescript/async";
import { MODULES } from "../../tools/ts/modules.ts";
import { LIST } from "./helpers.ts";
import { isValue, membersOf, nodesOf, PROGRAM, reading, shown, type Source } from "./program.ts";

interface May {
  readonly import: readonly string[];
  /** Of these it takes types and nothing that runs. */
  readonly types?: readonly string[];
}
/** The folders of the program, and what the files of each may import beside their own. */
export const FOLDERS: Readonly<Record<string, May>> = {
  core: { import: [] },
  formats: { import: ["core"] },
  domain: { import: ["core", "formats"] },
  messages: { import: ["core"], types: ["formats", "domain"] },
  system: { import: ["core"] },
  operations: { import: ["core", "formats", "domain", "messages", "system"] },
  "tool-calls": { import: ["core", "formats", "domain", "messages", "system", "operations"] },
  events: { import: ["core", "formats", "domain", "messages", "system", "operations"] },
  "claude-code": { import: ["core", "formats", "domain", "messages", "system", "operations", "tool-calls", "events"] },
};
/** The program's entry, which stands in no folder: it loads all the rest, and nothing loads it. */
const ENTRY = `${PROGRAM}main.ts`;

interface Place {
  readonly folder: string;
  /**
   * The place of a module in the order of the domain's modules, each of which imports only the ones before it. What stands beside the
   * modules gathers them all, so it comes after them.
   */
  readonly at: number;
}
function placeOf(path: string): Place | null {
  const [folder = "", module = "", ...rest] = relative(PROGRAM, path).split("/");
  if (!Object.hasOwn(FOLDERS, folder)) return null;
  if (folder !== "domain" || rest.length === 0) return { folder, at: MODULES.length };
  const at = MODULES.findIndex((one) => one === module);
  return at === -1 ? null : { folder, at };
}

function why(from: Place, to: string, typesOnly: boolean): string | null {
  const there = placeOf(to);
  if (there === null) return "an import of what stands in none of the program's folders";
  if (from.folder === there.folder) return there.at > from.at ? "a module imports only the modules before it" : null;
  const { import: whole, types = [] } = FOLDERS[from.folder] ?? { import: [] };
  if (whole.includes(there.folder) || (typesOnly && types.includes(there.folder))) return null;
  return types.includes(there.folder) ? `${from.folder}/ takes only types from ${there.folder}/` : `${from.folder}/ may not import ${there.folder}/`;
}

/** The files that import each other in a circle, or stand between two circles. */
function inCircles(edges: ReadonlyMap<string, ReadonlySet<string>>): readonly string[] {
  let left = new Map(edges);
  for (let before = -1; before !== left.size; ) {
    before = left.size;
    const imported = new Set([...left.values()].flatMap((all) => [...all]));
    left = new Map([...left].filter(([path, all]) => imported.has(path) && [...all].some((one) => left.has(one))));
  }
  return [...left.keys()].sort();
}

/** What stands in the program's folder and is no source: its settings, and the list beside the helpers for text. */
const BESIDE = [`${PROGRAM}tsconfig.json`, LIST];
/** The files of the program's folder that the compiler does not take in, so that no test of the source reads them. */
function unread(root: string, program: readonly Source[]): readonly string[] {
  const read = new Set([...program.map(({ path }) => path), ...BESIDE]);
  return readdirSync(join(root, PROGRAM), { recursive: true, withFileTypes: true }).filter((one) => !one.isDirectory()).map((one) => relative(root, join(one.parentPath, one.name))).filter((one) => !read.has(one)).sort();
}
/** Where a file takes hold of what loads another, without saying there which: what it loads later cannot be followed. */
async function loaders(project: Project, source: Source): Promise<readonly Node[]> {
  const named = nodesOf(source).flatMap((node) => (is.isIdentifier(node) && (isValue(node) || is.isImportSpecifier(node.parent)) ? [{ name: node.text, at: node }] : []));
  const members = (await membersOf(project, source)).map(({ node, name }) => ({ name, at: node.parent }));
  return [...named, ...members].filter(({ name, at }) => name === "createRequire" || (name === "require" && !(is.isCallExpression(at.parent) && at.parent.expression === at))).map(({ at }) => at);
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const found = unread(root, program).map((path) => `${path}: no test of the source reads it`);
  const edges = new Map<string, ReadonlySet<string>>();
  for (const source of program) {
    edges.set(source.path, new Set(source.imports.flatMap(({ file }) => (file === null ? [] : [file]))));
    found.push(...(await faultsIn(project, source)));
  }
  const circle = inCircles(edges);
  return circle.length === 0 ? found : [...found, `imports go round in a circle: ${circle.join(", ")}`];
});

async function faultsIn(project: Project, source: Source): Promise<readonly string[]> {
  if (source.path === ENTRY) return [];
  const from = placeOf(source.path);
  if (from === null) return [`${source.path}: stands in none of the program's folders`];
  return [...(await loaders(project, source)).map((node) => shown(source, node, "an import that names no file")), ...source.imports.flatMap(({ node, from: written, file, typesOnly }) => {
    if (written === null) return [shown(source, node, "an import that names no file")];
    const said = file?.startsWith(PROGRAM) === true ? why(from, file, typesOnly) : null;
    return said === null ? [] : [shown(source, node, said)];
  })];
}
