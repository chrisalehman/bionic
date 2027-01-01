// The order of the imports: which folder of the program may import which, and which module of the domain which. An import against it
// is how two parts come to need each other.
import { readdirSync } from "node:fs";
import { join, relative } from "node:path";
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { type Project, type Type, TypeFlags } from "typescript/async";
import { MODULES } from "../../tools/ts/modules.ts";
import { LIST } from "./helpers.ts";
import { behind, type Import, isCalled, isList, isValue, membersOf, nodesOf, PROGRAM, reading, shown, type Source, standsFor } from "./program.ts";

interface May {
  readonly import: readonly string[];
  /** Of these it takes types and nothing that runs. */
  readonly types?: readonly string[];
  /** Of these it takes lists of words beside the types, so that a word a person may write is listed once. */
  readonly words?: readonly string[];
}
/** The folders of the program, and what the files of each may import beside their own. */
export const FOLDERS: Readonly<Record<string, May>> = {
  core: { import: [] },
  formats: { import: ["core"] },
  domain: { import: ["core", "formats"] },
  messages: { import: ["core"], types: ["formats", "domain"], words: ["formats"] },
  system: { import: ["core"] },
  operations: { import: ["core", "formats", "domain", "messages", "system"] },
  "tool-calls": { import: ["core", "formats", "domain", "messages", "system", "operations"] },
  events: { import: ["core", "formats", "domain", "messages", "system", "operations"] },
  "claude-code": { import: ["core", "formats", "domain", "messages", "system", "operations", "tool-calls", "events"] },
  /** The one file the harness loads into itself. It stands beside the program: it takes nothing from it, and no part of it takes this. */
  "hooks-module": { import: [] },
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

/** What an import takes: types alone, or lists of words and types, or anything else that runs. */
type Takes = "types" | "words" | "values";
function why(from: Place, to: string, takes: Takes): string | null {
  const there = placeOf(to);
  if (there === null) return "an import of what stands in none of the program's folders";
  if (from.folder === there.folder) return there.at > from.at ? "a module imports only the modules before it" : null;
  const { import: whole, types = [], words = [] } = FOLDERS[from.folder] ?? { import: [] };
  if (whole.includes(there.folder) || (takes === "types" && types.includes(there.folder)) || (takes === "words" && words.includes(there.folder))) return null;
  return types.includes(there.folder) ? `${from.folder}/ takes only types${words.includes(there.folder) ? " and lists of words" : ""} from ${there.folder}/` : `${from.folder}/ may not import ${there.folder}/`;
}

/** Whether a type is one of words alone: a list of them, or an object that has one under each name. */
async function isOfWords(project: Project, type: Type): Promise<boolean> {
  const isWords = async (one: Type): Promise<boolean> => (one.flags & TypeFlags.StringLike) !== 0 || isOfWords(project, one);
  const { checker } = project;
  if (!type.isObjectType() || (await isCalled(type)) || (await type.getConstructSignatures()).length > 0) return false;
  const held = type.isTypeReference() && (await isList(project, type)) ? await checker.getTypeArguments(type)
    : await Promise.all((await type.getProperties()).map((one) => checker.getTypeOfSymbol(one)));
  return held.length > 0 && (await Promise.all(held.map(isWords))).every(Boolean);
}
async function takes(project: Project, { node, typesOnly }: Import): Promise<Takes> {
  if (typesOnly) return "types";
  const clause = is.isImportDeclaration(node) ? node.importClause : undefined;
  const named = clause?.namedBindings;
  if (clause?.name !== undefined || named === undefined || !is.isNamedImports(named) || named.elements.length === 0) return "values";
  const taken = await Promise.all([...named.elements].filter((one) => !one.isTypeOnly).map(async ({ name }) => {
    const symbol = await standsFor(project, name);
    return symbol !== undefined && isOfWords(project, await project.checker.getTypeOfSymbol(await behind(project, symbol)));
  }));
  return taken.every(Boolean) ? "words" : "values";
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
  return [...(await loaders(project, source)).map((node) => shown(source, node, "an import that names no file")), ...(await Promise.all(source.imports.map(async (one) => {
    const { node, from: written, file } = one;
    if (written === null) return [shown(source, node, "an import that names no file")];
    const said = file?.startsWith(PROGRAM) === true ? why(from, file, await takes(project, one)) : null;
    return said === null ? [] : [shown(source, node, said)];
  }))).flat()];
}
