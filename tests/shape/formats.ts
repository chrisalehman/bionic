// One place for each kind of kept file: its name stands in its one module of the formats, and no text is turned into a value, or a
// value into a line that is kept, anywhere but there. Every kept file holds JSON, so the language's own reader and writer of it are what
// a second place would need.
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { Flow, runtimesCalled } from "./flow.ts";
import { calledName, fileAt, type Import, isPlainText, keyOf, membersOf, nodesOf, ownMembers, PROGRAM, reading, runtimeNames, shown, type Source, standsIn, takenFrom, textOf, type Tree, wordOf } from "./program.ts";
import { textsOf } from "./texts.ts";

/** Where the modules of the formats stand. */
export const FORMATS = ["formats/"];

/** What looks for one member in the conversation Claude Code keeps, which is no file of bionic's. Its last line may be cut short, so it is searched as text and never read as JSON. */
const SEARCHES = "operations/events/before-task-stop.ts";
/** What shows a fresh model the form of the answer it is to give, which is read in the formats. */
const ASKS = "messages/second-opinion.ts";
/** What may use the language's own JSON, and for what. Nothing else may: what is kept is read and written by its format. */
const MAY: readonly (readonly [place: string, use: "parse" | "stringify", why: string])[] = [
  ["formats/", "parse", "the one reader of every format"],
  ["core/text/json.ts", "stringify", "the one form of a kept line, which the writer of every format uses"],
  ["core/ids.ts", "stringify", "it quotes a name in the words of a fault of the program"],
  ["messages/", "stringify", "a wording quotes what a person wrote, and a wording is kept nowhere"],
  ["claude-code/protocol.ts", "parse", "the one reader of what Claude Code sends"],
  ["claude-code/", "stringify", "what Claude Code sent is handed on as it came"],
  ["tool-calls/arguments.ts", "stringify", "two forms of one argument are the same where their texts are"],
  ["tool-calls/called.ts", "stringify", "each argument of a call is shown to the principal on one line, which another argument cannot look like"],
  [SEARCHES, "stringify", "what it looks for is written as Claude Code writes it"],
  ["system/gh.ts", "parse", "what gh prints, which is no file of bionic's"],
  ["system/harness-sessions.ts", "parse", "the file Claude Code keeps of each of its processes, which is no file of bionic's"],
];
/** Where the writers of a line and of a file of JSON stand, and what may take them: the formats, what speaks the harness's protocol, and the digest of a value, which is taken of its line. */
const WRITERS = `${PROGRAM}core/text/json.ts`;
const WRITE = ["formats/", "claude-code/", "core/text/digest.ts"];

/** What makes an object a format: its form and its name. */
const PARTS = ["form", "name"];
/** The name of the format an object is, as it is written there: null where the object takes it from elsewhere, and undefined where it is no format, or is made elsewhere. */
export async function nameIn(tree: Tree, node: Node): Promise<(Node & { readonly text: string }) | null | undefined> {
  const { checker } = tree.project;
  const isWritten = is.isObjectLiteralExpression(node);
  const isPutTogether = is.isNewExpression(node) || (await runtimesCalled(tree, node)) === "ObjectConstructor.assign";
  if (!isWritten && !isPutTogether) return undefined;
  const type = await checker.getTypeAtLocation(node);
  if ((await Promise.all(PARTS.map((part) => checker.getPropertyOfType(type, part)))).includes(undefined)) return undefined;
  const [name] = isWritten ? [...node.properties].flatMap((one) => (is.isPropertyAssignment(one) && wordOf(one.name) === "name" ? [one.initializer] : [])) : [];
  return name !== undefined && isPlainText(name) ? name : null;
}
/** The folders whose functions take the kind of an id or the name of a folder. */
const MAKERS = ["core/", "formats/"];
const KINDS = /^(?:parseId|id|idPart|fixedName)$/;
/** Where the type of an id stands, which holds the word of its kind. */
const IDS = `${PROGRAM}core/ids.ts`;
/** Whether a word is the name of a member that holds the id of that very kind, as an object of ids has its members: the type of what is held says so. */
async function isKeyOfItsId(tree: Tree, node: Node & { readonly text: string }): Promise<boolean> {
  const { checker } = tree.project;
  const member = await checker.getSymbolAtLocation(node);
  // The compiler knows no member for a word a value is taken out by, and the name that takes it has the member's type.
  const held = is.isBindingElement(node.parent) ? await checker.getTypeAtLocation(node.parent) : member === undefined ? null : await checker.getTypeOfSymbol(member);
  if (held === null) return false;
  const marks = (await ownMembers(held)).filter(({ declarations }) => declarations.some(({ path }) => path === keyOf(tree, IDS)));
  const kinds = await Promise.all(marks.map((one) => checker.getTypeOfSymbol(one)));
  return kinds.some((one) => one.isStringLiteralType() && one.value === node.text);
}
/** The same word may be the kind of an id or a folder's name, and is then not the format's. */
async function isOtherName(tree: Tree, node: Node): Promise<boolean> {
  const up = node.parent;
  if (is.isLiteralTypeNode(up) || (isPlainText(node) && (await isKeyOfItsId(tree, node)))) return true;
  if (!is.isCallExpression(up)) return false;
  const by = fileAt(tree, (await tree.project.checker.getResolvedSignature(up)).declaration?.path);
  return by !== undefined && standsIn(by, MAKERS) && KINDS.test(calledName(up) ?? "");
}

/** The runtime's readers and writers of what a kept file could be written in. */
const NOTATION = /^(?:JSON[5CL]?|TOML|YAML)$/;
/** A file of the program. What else is imported is read as data, and so is what an import says the kind of. */
const A_SOURCE = /\.[cm]?[jt]s$/;
const isOfData = ({ node, from, names }: Import): boolean => (from?.startsWith(".") === true && !A_SOURCE.test(from)) || ("attributes" in node && node.attributes !== undefined)
  || names.some((one) => NOTATION.test(one)) || /^(?:node:)?v8$/.test(from ?? "");

/** A member as a line of JSON has it: a text or a pattern with one in it writes or reads such a line by hand. */
const BY_HAND = /\\?"[\w$-]+\\?"\s*:/;

const READ = "text is read as JSON outside the formats";
const WRITTEN = "a value is written as JSON outside the formats";

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { project, program } = tree;
  const found: string[] = [];
  const names = new Map<string, Source>();
  const second = new Set<Node>();
  const flow = Flow.over(tree);
  for (const source of program.filter((one) => standsIn(one, FORMATS))) {
    for (const node of nodesOf(source)) {
      const name = await nameIn(tree, node);
      if (name === undefined) continue;
      if (name === null) found.push(shown(source, node, "a format whose name is not written with it"));
      else if (names.has(name.text)) {
        found.push(shown(source, name, "a second module of a format's name"));
        second.add(name);
      } else names.set(name.text, source);
    }
  }
  for (const source of program) {
    const isNamed = async (node: Node, text: string): Promise<boolean> => names.has(text) && names.get(text) !== source && !second.has(node) && !(await isOtherName(tree, node));
    const words = nodesOf(source).filter(isPlainText).map((node) => ({ node, text: node.text }));
    // A name that is put together of pieces is the name all the same.
    const texts = await textsOf(flow, source);
    const built = texts.filter(({ node }) => !isPlainText(node));
    for (const { node, text } of [...words, ...built]) if (await isNamed(node, text)) found.push(shown(source, node, "a format's name outside its module"));
    if (!standsIn(source, [...FORMATS, ...WRITE])) {
      if (!standsIn(source, [SEARCHES, ASKS])) for (const { node, text } of texts) if (BY_HAND.test(text)) found.push(shown(source, node, WRITTEN));
      for (const node of nodesOf(source)) if (is.isRegularExpressionLiteral(node) && BY_HAND.test(node.text)) found.push(shown(source, node, READ));
    }
    const members = await membersOf(project, source);
    for (const { node, name } of members) if (name === "json") found.push(shown(source, node.parent, READ));
    const own = (await runtimeNames(project, source)).map((node) => ({ name: textOf(source, node), at: node.parent }));
    // `globalThis.JSON` is the same one.
    const global = members.map(({ node, name }) => ({ name, at: node.parent.parent }));
    for (const { name, at } of [...own, ...global].filter((one) => NOTATION.test(one.name))) {
      const use = is.isPropertyAccessExpression(at) ? at.name.text : "";
      if (name === "JSON" && MAY.some(([place, may]) => standsIn(source, [place]) && may === use)) continue;
      found.push(shown(source, at, use === "stringify" ? WRITTEN : READ));
    }
    for (const one of source.imports) if (isOfData(one)) found.push(shown(source, one.node, READ));
    if (!standsIn(source, WRITE)) for (const node of await takenFrom(project, source, keyOf(tree, WRITERS))) found.push(shown(source, node.parent, WRITTEN));
  }
  return found;
});
