// One place for each kind of kept file: its name stands in its one module of the formats, and no text is turned into a value, or a
// value into a line that is kept, anywhere but there. Every kept file holds JSON, so the language's own reader and writer of it are what
// a second place would need.
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { importsOf, nodesOf, PROGRAM, reading, runtimeNames, shown, type Source, textOf } from "./program.ts";

const FORMATS = `${PROGRAM}formats/`;

/** What may use the language's own JSON, and for what. Nothing else may: what is kept is read and written by its format. */
const MAY: readonly (readonly [place: string, use: "parse" | "stringify", why: string])[] = [
  ["formats/", "parse", "the one reader of every format"],
  ["core/text/json.ts", "stringify", "the one form of a kept line, which the writer of every format uses"],
  ["core/ids.ts", "stringify", "it quotes a name in the words of a fault of the program"],
  ["messages/", "stringify", "a wording quotes what a person wrote, and a wording is kept nowhere"],
  ["claude-code/protocol.ts", "parse", "the one reader of what Claude Code sends"],
  ["claude-code/", "stringify", "what Claude Code sent is handed on as it came"],
  ["system/gh.ts", "parse", "what gh prints, which is no file of bionic's"],
];
/** The writers of a line and of a file of JSON, and the folders that may take them: the formats, and what speaks the harness's protocol. */
const WRITERS = new Set(["jsonLine", "jsonFile", "*"]);
const WRITE = ["core/", "formats/", "claude-code/"];

/** A name of a format as it stands in its module: beside the word that says its form. */
function nameIn(node: Node): Node | null {
  if (!is.isObjectLiteralExpression(node)) return null;
  const part = (name: string): Node | undefined => [...node.properties].find((one) => is.isPropertyAssignment(one) && is.isIdentifier(one.name) && one.name.text === name);
  const name = part("name");
  return part("form") !== undefined && name !== undefined && is.isPropertyAssignment(name) && is.isStringLiteral(name.initializer) ? name.initializer : null;
}
/** The same word may be the kind of an id or a folder's name, and is then not the format's. */
function isOtherName(node: Node): boolean {
  const up = node.parent;
  return is.isLiteralTypeNode(up) || (is.isCallExpression(up) && is.isIdentifier(up.expression) && /^(?:parseId|id|idPart|fixedName)$/.test(up.expression.text));
}

const within = (source: Source, place: string): boolean => source.path.startsWith(`${PROGRAM}${place}`);

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project, program }) => {
  const found: string[] = [];
  const names = new Map<string, Node>();
  for (const source of program.filter(({ path }) => path.startsWith(FORMATS))) {
    for (const name of nodesOf(source).map(nameIn)) {
      if (name === null || !is.isStringLiteral(name)) continue;
      if (names.has(name.text)) found.push(shown(source, name, "a second module of a format's name"));
      else names.set(name.text, name);
    }
  }
  for (const source of program) {
    for (const node of nodesOf(source)) {
      if ((is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node)) && names.has(node.text) && names.get(node.text) !== node && nameIn(node.parent.parent) !== node && !isOtherName(node)) found.push(shown(source, node, "a format's name outside its module"));
      if (is.isPropertyAccessExpression(node) && node.name.text === "json") found.push(shown(source, node, "text is read as JSON outside the formats"));
    }
    for (const node of await runtimeNames(project, source)) {
      if (textOf(source, node) !== "JSON") continue;
      const use = is.isPropertyAccessExpression(node.parent) ? node.parent.name.text : "";
      if (MAY.some(([place, may]) => within(source, place) && may === use)) continue;
      found.push(shown(source, is.isPropertyAccessExpression(node.parent) ? node.parent : node, use === "stringify" ? "a value is written as JSON outside the formats" : "text is read as JSON outside the formats"));
    }
    for (const { node, file, names: taken } of importsOf(source)) {
      if (file === `${PROGRAM}core/text/json.ts` && taken.some((one) => WRITERS.has(one)) && !WRITE.some((place) => within(source, place))) found.push(shown(source, node, "a value is written as JSON outside the formats"));
    }
  }
  return found;
});
