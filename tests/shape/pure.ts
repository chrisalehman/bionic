// What decides reads nothing: outside the system folder no file of the program reaches the machine, and the parts that hold types, the
// formats, the rules and the wordings do not name the system folder either, so what they work on is handed to them.
import * as is from "typescript/ast/is";
import { FOLDERS } from "./imports.ts";
import { importsOf, nodesOf, PROGRAM, reading, runtimeNames, shown, textOf } from "./program.ts";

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

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const found: string[] = [];
  for (const source of program) {
    const reaches = source.path.startsWith(SYSTEM);
    for (const { node, from, file } of importsOf(source)) {
      if (file === null && from !== null && !(reaches && /^(node:|bun$|bun:)/.test(from)) && !(source.path === DIGEST.file && from === DIGEST.from)) found.push(shown(source, node, OUTSIDE));
      if (file?.startsWith(SYSTEM) === true && PURE.some((folder) => source.path.startsWith(folder))) found.push(shown(source, node, HANDED));
    }
    if (reaches) continue;
    for (const node of nodesOf(source)) if (is.isPropertyAccessExpression(node) && textOf(source, node) === "Math.random") found.push(shown(source, node, OUTSIDE));
    for (const node of await runtimeNames(project, source)) if (!LANGUAGE.has(textOf(source, node))) found.push(shown(source, node, OUTSIDE));
  }
  return found;
});
