// What makes bionic heavier stands on one tracked list with its reason: what it depends on, the process it keeps, each kind of kept file,
// and each step the principal must take. What there is of these is read from the program, the plugin's declaration and the setup page.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import * as is from "typescript/ast/is";
import { rowsOf } from "../../tools/ts/record.ts";
import { FORMATS, nameIn } from "./formats.ts";
import { nodesOf, partsOf, PROGRAM, reading, standsIn, type Tree, typeGiven, wordOf } from "./program.ts";

const LIST = "rules/reasons.tsv";
const DECLARATION = "payload/.claude-plugin/plugin.json";
const SETUP = "payload/commands/setup.md";
/** Where the type of the programs bionic starts stands. § TOOLS of tests/starts/tools.test.ts holds that it starts no other. */
const START = `${PROGRAM}system/start.ts`;

const KINDS = ["dependency", "process", "file", "step"] as const;
type Kind = (typeof KINDS)[number];
type Thing = readonly [of: Kind, name: string];

interface Declaration {
  readonly mcpServers?: Readonly<Record<string, { readonly command: string }>>;
  readonly dependencies?: readonly { readonly name: string }[];
}
/** A tree that lacks one of the files asks for none of what stands in it. */
const textOf = (root: string, path: string): string => (existsSync(join(root, path)) ? readFileSync(join(root, path), "utf8") : "");

/** The programs the one function that starts any can be given, each by its word, or by the name of the type it is handed in as. */
async function started(tree: Tree): Promise<readonly string[]> {
  const type = await typeGiven(tree.project, tree.program.find(({ path }) => path === START), "Program");
  return type === null ? [] : Promise.all((await partsOf(type)).map(async (one) => (one.isStringLiteralType() ? one.value : ((await one.getSymbol())?.name ?? "").replace(/Program$/, "").toLowerCase())));
}
/** The programs bionic asks a version of, each by the name that holds the oldest it works with. */
const ofAVersion = ({ program }: Tree): readonly string[] => program.flatMap((source) => nodesOf(source).flatMap((node) =>
  (is.isVariableDeclaration(node) && is.isIdentifier(node.name) ? [/^OLDEST_(\w+)$/.exec(node.name.text)?.[1]?.toLowerCase().replaceAll("_", "-") ?? ""] : []))).filter((name) => name !== "");
/** What setup offers as a thing bionic does not work without. */
const ofTheCore = ({ program }: Tree): readonly string[] => program.filter((one) => standsIn(one, ["domain/install/"])).flatMap((source) => nodesOf(source).flatMap((node) => {
  if (!is.isPropertyAssignment(node) || !is.isObjectLiteralExpression(node.initializer)) return [];
  const isCore = [...node.initializer.properties].some((one) => is.isPropertyAssignment(one) && wordOf(one.name) === "class" && wordOf(one.initializer) === "core");
  return isCore ? [wordOf(node.name) ?? ""] : [];
}));

/** What a page asks the principal to do that only they can: a program to install, and a command of the harness's own to type. */
function stepsOf(page: string): readonly string[] {
  const installs = [...page.matchAll(/\b(?:must |to )?install (?:the )?`?([A-Z][\w-]*(?:\.\w+)*)|\b([A-Z][\w-]*(?:\.\w+)*)`?(?: of [^.\n]*?)? (?:must|has to|needs to) be installed\b/g)].map(([, one, other]) => `install ${(one ?? other ?? "").toLowerCase()}`);
  const typed = [...page.matchAll(/(?<![\w./}<-])\/(?!bionic:)[a-z][a-z-]+(?![\w/.-])/g)].map(([name]) => name);
  return [...installs, ...typed];
}

/** All there is that needs a reason, each thing once. */
export async function thingsOf(tree: Tree): Promise<readonly Thing[]> {
  const { mcpServers = {}, dependencies = [] } = JSON.parse(textOf(tree.root, DECLARATION) || "{}") as Declaration;
  const formats = (await Promise.all(tree.program.filter((one) => standsIn(one, FORMATS)).flatMap(nodesOf).map((node) => nameIn(tree, node)))).flatMap((name) => (name === null || name === undefined ? [] : [name.text]));
  const needed = [...Object.values(mcpServers).map(({ command }) => command), ...dependencies.map(({ name }) => name), ...(await started(tree)), ...ofAVersion(tree), ...ofTheCore(tree)];
  const all: readonly Thing[] = [
    ...needed.map((name): Thing => ["dependency", name]),
    ...Object.keys(mcpServers).map((name): Thing => ["process", name]),
    ...formats.map((name): Thing => ["file", name]),
    ...stepsOf(textOf(tree.root, SETUP)).map((name): Thing => ["step", name]),
    // No machine has Bun of itself, and the page that says so is read only once it is there.
    ...(needed.includes("bun") ? [["step", "install bun"] satisfies Thing] : []),
  ];
  return [...new Map(all.map((one) => [one.join("\t"), one])).values()];
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const things = await thingsOf(tree);
  const rows = existsSync(join(root, LIST)) ? rowsOf(join(root, LIST)) : [];
  const isThere = (of: string, name: string): boolean => things.some((one) => one[0] === of && one[1] === name);
  const found: string[] = things.filter(([of, name]) => !rows.some((row) => row[0] === of && row[1] === name)).map(([of, name]) => `${LIST}: a ${of} with no reason: ${name}`);
  const met = new Set<string>();
  for (const [of = "", name = "", reason = "", ...more] of rows) {
    const shown = `${of} ${name}`;
    if (!KINDS.some((kind) => kind === of)) found.push(`${LIST}: a line of no kind that needs a reason: ${shown}`);
    else if (!isThere(of, name)) found.push(`${LIST}: a reason for what is not there: ${shown}`);
    if (met.has(shown)) found.push(`${LIST}: a second line: ${shown}`);
    met.add(shown);
    if (!/^[A-Z].*\.$/.test(reason) || more.length > 0) found.push(`${LIST}: a reason that is not one sentence or more in its one column: ${shown}`);
  }
  return found;
});
