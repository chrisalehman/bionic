// What decides reads nothing: outside the system folder no file of the program reaches the machine, and the parts that hold types, the
// formats, the rules and the wordings do not name the system folder either, so what they work on is handed to them.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { TypeFlags } from "typescript/async";
import { FOLDERS } from "./imports.ts";
import { nodesOf, PROGRAM, reading, runtimeNames, shown, type Source, textOf, type Tree } from "./program.ts";

/** The folders that may not import the system folder. */
const PURE = Object.entries(FOLDERS).filter(([folder, may]) => folder !== "system" && !may.import.includes("system")).map(([folder]) => `${PROGRAM}${folder}/`);
const SYSTEM = `${PROGRAM}system/`;

const OUTSIDE = "only the system folder reaches the machine";
const HANDED = "what decides is handed what the system folder reads";
/** The one file elsewhere that imports a module of the runtime, and that module: a digest is worked out from a text alone. */
const DIGEST = { file: `${PROGRAM}core/text/digest.ts`, from: "node:crypto" };
// The names of the language a module may use. A name outside this list reaches the machine, so it stands in
// the system folder, where one file alone names what only Bun has. Two are no part of the language itself and reach nothing
// outside their argument: TextDecoder turns bytes into text, and AbortController tells that an answer is no longer wanted.
const LANGUAGE = new Set([
  "AbortController", "Array", "BigInt", "Boolean", "Error", "Infinity", "JSON", "Map", "Math", "NaN", "Number", "Object",
  "Promise", "RegExp", "Set", "String", "TextDecoder", "undefined",
]);

/** Of what those names give, this asks the machine which language it speaks, and a function's own maker makes one of any text. */
const ASKS = /^(?:localeCompare|toLocale[A-Z]\w*|constructor)$/;

/** Whether a name of the language is used for what reaches the machine after all. `Math` gives chance too, so nothing but another member of it may be asked. */
function isChance(source: Source, name: Node): boolean {
  const up = name.parent;
  return textOf(source, name) === "Math" && !(is.isPropertyAccessExpression(up) && up.name.text !== "random");
}
/** What a file only says is there, and the runtime is to give. A mark that exists in the types alone is nothing of the runtime's. */
async function saysIsThere({ project: { checker } }: Tree, node: Node): Promise<boolean> {
  if (!(is.isVariableStatement(node) || is.isFunctionDeclaration(node) || is.isClassDeclaration(node) || is.isModuleDeclaration(node))) return false;
  if (![...(node.modifiers ?? [])].some((one) => one.kind === SyntaxKind.DeclareKeyword)) return false;
  if (!is.isVariableStatement(node)) return true;
  const types = await checker.getTypeAtLocation([...node.declarationList.declarations]);
  return types.some(({ flags }) => (flags & TypeFlags.UniqueESSymbol) === 0);
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { project, program } = tree;
  const found: string[] = [];
  for (const source of program) {
    const reaches = source.path.startsWith(SYSTEM);
    for (const { node, from, file } of source.imports) {
      if (file === null && from !== null && !(reaches && /^(node:|bun$|bun:)/.test(from)) && !(source.path === DIGEST.file && from === DIGEST.from)) found.push(shown(source, node, OUTSIDE));
      if (file?.startsWith(SYSTEM) === true && PURE.some((folder) => source.path.startsWith(folder))) found.push(shown(source, node, HANDED));
    }
    if (reaches) continue;
    for (const node of nodesOf(source)) {
      const asks = (is.isIdentifier(node) || is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node)) && ASKS.test(node.text);
      if (asks || is.isMetaProperty(node) || (await saysIsThere(tree, node))) found.push(shown(source, node, OUTSIDE));
    }
    for (const node of await runtimeNames(project, source)) if (!LANGUAGE.has(textOf(source, node)) || isChance(source, node)) found.push(shown(source, node, OUTSIDE));
  }
  return found;
});
