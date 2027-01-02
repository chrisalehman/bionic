// The core answers every guardrail in one thread, so while it stands still none is answered. A read of a file or a start of a process in
// its blocking form stands still for as long as the disk or the other program likes, and each of them has a form that waits instead. So no
// file of the program names a blocking form. What only looks at a name, and reads nothing that stands in a file, is let pass.
import * as is from "typescript/ast/is";
import { behind, functionsOver, isOfRuntime, isValue, membersOf, nodesOf, PROGRAM, reading, runtimeNames, shown, type Source, textOf } from "./program.ts";
import type { Node } from "typescript/ast";

const WHY = "nothing in the core waits in the blocking form";

/** The runtime's own mark of a blocking form is the end of its name. These have no such mark: they wait for another thread, load a file, open a database or wait for a person. */
const BLOCKS = /Sync$|^(?:Atomics|require|Database|alert|confirm|prompt)$/;
/** What looks at a name in a folder. It costs as long as one look at the disk, whatever stands there. */
const LOOKS = new Set(["accessSync", "existsSync", "lstatSync", "readdirSync", "readlinkSync", "realpathSync", "statSync"]);
const isBlocking = (name: string): boolean => BLOCKS.test(name) && !LOOKS.has(name);

/** A place that may use a blocking form, by its file, its function and the name it uses. */
interface Exception {
  readonly file: string;
  readonly function: string;
  readonly name: string;
}
/**
 * The one line of git's own small file that says where a worktree's git folder is. Every question of where a path lies is asked with an
 * answer given at once, and each of those who ask would have to wait for it first. The file is a line long and is not opened where it is no file.
 */
export const EXCEPTIONS: readonly Exception[] = [{ file: `${PROGRAM}system/paths.ts`, function: "lineIn", name: "readFileSync" }];

const isNamed = (node: Node, name: string): boolean => "name" in node && typeof node.name === "object" && node.name !== null && "text" in node.name && node.name.text === name;
/** Whether a use stands in the function that may have it. The import that brings the name into that file is no use of it. */
const mayStand = (source: Source, node: Node, name: string): boolean => EXCEPTIONS.some((one) => one.file === source.path && one.name === name
  && (is.isImportSpecifier(node.parent) || functionsOver(node).some((each) => isNamed(each, one.function))));

interface Use {
  readonly node: Node;
  readonly name: string;
}
/** Every place of a file that names a blocking form of the runtime's, by whatever name it has there. */
async function usesIn(project: Parameters<typeof membersOf>[0], source: Source): Promise<readonly Use[]> {
  const words = nodesOf(source).filter((node) => is.isIdentifier(node) && (isValue(node) || is.isImportSpecifier(node.parent)));
  const symbols = await project.checker.getSymbolAtLocation(words);
  const imported = await Promise.all(words.map(async (node, i): Promise<readonly Use[]> => {
    const symbol = symbols[i];
    const real = symbol === undefined ? undefined : await behind(project, symbol);
    return real !== undefined && real !== symbol && isOfRuntime(real) ? [{ node, name: real.name }] : [];
  }));
  const own = (await runtimeNames(project, source)).map((node) => ({ node, name: textOf(source, node) }));
  const members = (await membersOf(project, source)).filter(({ symbol }) => isOfRuntime(symbol)).map(({ node, name }) => ({ node, name }));
  return [...imported.flat(), ...own, ...members].filter(({ name }) => isBlocking(name));
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const found: string[] = [];
  for (const source of program) for (const { node, name } of await usesIn(project, source)) if (!mayStand(source, node, name)) found.push(shown(source, node.parent, WHY));
  return [...new Set(found)];
});
