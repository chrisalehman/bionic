// The order of the imports: which folder of the program may import which, and which module of the domain which. An import against it
// is how two parts come to need each other.
import { relative } from "node:path";
import { importsOf, PROGRAM, reading, shown, type Source } from "./program.ts";

/** The domain's modules in their order: a module imports only the ones before it. */
export const MODULES = ["shell-command", "plan", "run", "agents", "evidence", "admission", "steps", "landing", "permissions", "install", "report", "monitor", "close-out"] as const;

interface May {
  readonly import: readonly string[];
  /** Of these it takes types and nothing that runs. */
  readonly types?: readonly string[];
}
/** What the files of each folder may import beside their own. */
const FOLDERS: Readonly<Record<string, May>> = {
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
  /** The place of a module in the domain's order. What stands beside the modules gathers them all, so it comes after them. */
  readonly at: number;
}
function placeOf(path: string): Place | null {
  const [folder = "", module = "", ...rest] = relative(PROGRAM, path).split("/");
  if (!Object.hasOwn(FOLDERS, folder) || module === "") return null;
  if (folder !== "domain" || rest.length === 0) return { folder, at: MODULES.length };
  const at = MODULES.findIndex((one) => one === module);
  return at === -1 ? null : { folder, at };
}

function why(from: Place, to: string, typesOnly: boolean): string | null {
  const there = placeOf(to);
  if (there === null) return "an import of what stands in none of the program's folders";
  if (from.folder === there.folder) return from.folder === "domain" && there.at > from.at ? "a module imports only the modules before it" : null;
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

export const faults = (root: string): Promise<readonly string[]> => reading(root, ({ program }) => {
  const found: string[] = [];
  const edges = new Map<string, ReadonlySet<string>>();
  for (const source of program) {
    const all = importsOf(source);
    edges.set(source.path, new Set(all.flatMap(({ file }) => (file === null ? [] : [file]))));
    found.push(...faultsIn(source, all));
  }
  const circle = inCircles(edges);
  return circle.length === 0 ? found : [...found, `imports go round in a circle: ${circle.join(", ")}`];
});

function faultsIn(source: Source, all: ReturnType<typeof importsOf>): readonly string[] {
  if (source.path === ENTRY) return [];
  const from = placeOf(source.path);
  if (from === null) return [`${source.path}: stands in none of the program's folders`];
  return all.flatMap(({ node, from: written, file, typesOnly }) => {
    if (written === null) return [shown(source, node, "an import that names no file")];
    const said = file?.startsWith(PROGRAM) === true ? why(from, file, typesOnly) : null;
    return said === null ? [] : [shown(source, node, said)];
  });
}
