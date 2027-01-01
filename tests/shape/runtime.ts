// What only Bun has stands in one file, so that another runtime changes that file alone. The compiler knows what is Bun's: what its own
// types declare, and Node's and the language's do not. A module of Bun's is known by its name, which those types need not know.
import * as is from "typescript/ast/is";
import type { Project, Symbol as Named } from "typescript/async";
import { membersOf, PROGRAM, reading, runtimeNames, shown, standsFor } from "./program.ts";

const ONE_FILE = `${PROGRAM}system/bun.ts`;
const WHY = "only system/bun.ts names what only Bun has";

/** Whether an import names Bun or a module of its own. */
export const isBunsModule = (from: string): boolean => /^bun(?::|\/|$)/.test(from);
/** What Node has as well, though its own types leave the members to those of whoever else declares them. The last is how Bun's types name their `EventTarget`. */
const NODES_TOO = ["AbortController", "AbortSignal", "BunEventTarget"];
async function isBuns(project: Project, symbol: Named | undefined): Promise<boolean> {
  if (symbol === undefined || symbol.declarations.length === 0 || !symbol.declarations.every(({ path }) => /\/node_modules\/(?:bun-types|@types\/bun)\//.test(path))) return false;
  const over = (await symbol.declarations[0]?.resolve(project))?.parent;
  return over === undefined || !is.isInterfaceDeclaration(over) || !NODES_TOO.includes(over.name.text);
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const found: string[] = [];
  for (const source of program.filter(({ path }) => path !== ONE_FILE)) {
    for (const { node, from } of source.imports) if (from !== null && isBunsModule(from)) found.push(shown(source, node, WHY));
    for (const node of await runtimeNames(project, source)) if (await isBuns(project, await standsFor(project, node))) found.push(shown(source, node, WHY));
    for (const { node, symbol } of await membersOf(project, source)) if (await isBuns(project, symbol)) found.push(shown(source, node.parent, WHY));
  }
  return found;
});
