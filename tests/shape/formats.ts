// One place for each kind of kept file: its name stands in its one module of the formats, and no text is turned into a value, or a
// value into a line that is kept, anywhere but there. Every kept file holds JSON, so the language's own reader and writer of it are what
// a second place would need.
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { isMember, nodesOf, PROGRAM, reading, runtimeNames, shown, type Source, takenFrom, textOf, type Tree } from "./program.ts";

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
/** Where the writers of a line and of a file of JSON stand, and the folders that may take them: the formats, and what speaks the harness's protocol. */
const WRITERS = `${PROGRAM}core/text/json.ts`;
const WRITE = ["core/", "formats/", "claude-code/"];

/** What makes an object a format: its form and its name. */
const PARTS = ["form", "name"];
/** The name of the format an object is, as it is written there: null where the object takes it from elsewhere, and undefined where it is no format. */
async function nameIn({ project: { checker } }: Tree, node: Node): Promise<Node | null | undefined> {
  if (!is.isObjectLiteralExpression(node)) return undefined;
  const type = await checker.getTypeAtLocation(node);
  if ((await Promise.all(PARTS.map((part) => type.getProperty(part)))).includes(undefined)) return undefined;
  const name = [...node.properties].find((one) => is.isPropertyAssignment(one) && (is.isIdentifier(one.name) || is.isStringLiteral(one.name)) && one.name.text === "name");
  return name !== undefined && is.isPropertyAssignment(name) && (is.isStringLiteral(name.initializer) || is.isNoSubstitutionTemplateLiteral(name.initializer)) ? name.initializer : null;
}
/** The folders whose functions take the kind of an id or the name of a folder. */
const MAKERS = ["core/", "formats/"].map((folder) => `${PROGRAM}${folder}`);
const KINDS = /^(?:parseId|id|idPart|fixedName)$/;
/** The same word may be the kind of an id or a folder's name, and is then not the format's. */
async function isOtherName(tree: Tree, node: Node): Promise<boolean> {
  const up = node.parent;
  if (is.isLiteralTypeNode(up)) return true;
  if (!is.isCallExpression(up)) return false;
  const made = (await tree.project.checker.getResolvedSignature(up)).declaration;
  const by = tree.program.find(({ file }) => file.path === made?.path);
  const name = is.isIdentifier(up.expression) ? up.expression.text : is.isPropertyAccessExpression(up.expression) ? up.expression.name.text : "";
  return by !== undefined && MAKERS.some((folder) => by.path.startsWith(folder)) && KINDS.test(name);
}

const READ = "text is read as JSON outside the formats";
const WRITTEN = "a value is written as JSON outside the formats";
const within = (source: Source, place: string): boolean => source.path.startsWith(`${PROGRAM}${place}`);

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { project, program } = tree;
  const found: string[] = [];
  const names = new Map<string, Source>();
  const second = new Set<Node>();
  for (const source of program.filter(({ path }) => path.startsWith(FORMATS))) {
    for (const node of nodesOf(source)) {
      const name = await nameIn(tree, node);
      if (name === undefined) continue;
      if (name === null) found.push(shown(source, node, "a format whose name is not written with it"));
      else if (is.isStringLiteral(name) || is.isNoSubstitutionTemplateLiteral(name)) {
        if (names.has(name.text)) {
          found.push(shown(source, name, "a second module of a format's name"));
          second.add(name);
        } else names.set(name.text, source);
      }
    }
  }
  const writers = program.find(({ path }) => path === WRITERS)?.file.path ?? "";
  for (const source of program) {
    for (const node of nodesOf(source)) {
      const word = is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node) ? node.text : null;
      if (word !== null && names.has(word) && names.get(word) !== source && !second.has(node) && !(await isOtherName(tree, node))) found.push(shown(source, node, "a format's name outside its module"));
      if ((word === "json" || (is.isIdentifier(node) && node.text === "json")) && isMember(node)) found.push(shown(source, node.parent, READ));
    }
    const own = (await runtimeNames(project, source)).filter((node) => textOf(source, node) === "JSON");
    // `globalThis.JSON` is the same one.
    const global = nodesOf(source).filter((node) => is.isPropertyAccessExpression(node) && node.name.text === "JSON");
    for (const node of [...own, ...global]) {
      const use = is.isPropertyAccessExpression(node.parent) ? node.parent.name.text : "";
      if (MAY.some(([place, may]) => within(source, place) && may === use)) continue;
      found.push(shown(source, is.isPropertyAccessExpression(node.parent) ? node.parent : node, use === "stringify" ? WRITTEN : READ));
    }
    // The runtime reads a file of data itself where it is imported.
    for (const { node, from } of source.imports) if (from !== null && /\.(?:jsonc?|jsonl|toml|ya?ml)$/.test(from)) found.push(shown(source, node, READ));
    if (!WRITE.some((place) => within(source, place))) for (const node of await takenFrom(project, source, writers)) found.push(shown(source, node.parent, WRITTEN));
  }
  return found;
});
