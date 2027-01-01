// Words are made in one place, as an answer leaves the program. What a rule says is its name and its facts; no part that decides puts
// a sentence together; only the messages folder makes a wording; and nothing learns what happened from a wording's words. What a tool
// gives a program to read is no wording but a value of a format, which nothing but the formats can write: formats.ts holds that.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { importsOf, nodesOf, PROGRAM, reading, shown, type Source } from "./program.ts";

const MESSAGES = `${PROGRAM}messages/`;
const DECIDES = ["core", "formats", "domain", "operations"].map((folder) => `${PROGRAM}${folder}/`);

const MADE = "a wording is made outside the messages folder";

/** What a rule says and what a message is, whole: a member more could hold words. */
const RULES = `${PROGRAM}core/rule.ts`;
const SAID: Readonly<Record<string, readonly string[]>> = { Said: ["rule", "says", "facts"], Message: ["message", "facts"] };

/** Four words in a row are a sentence or a good part of one. A name, a command and a mark of a document are shorter. */
const SENTENCE = /[A-Za-z][a-z'’]*(?:,? [A-Za-z][a-z'’]*){3}/;
/** The text of a literal, with a word for each value that is put into it. */
function textIn(node: Node): string | null {
  if (is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node)) return node.text;
  return is.isTemplateExpression(node) ? [node.head.text, ...[...node.templateSpans].map((one) => one.literal.text)].join("value") : null;
}
/** A sentence that is no wording: what a rule decides, which the printed list of rules shows, and the words of a fault of the program. */
function isSaidToNobody(node: Node): boolean {
  for (let up: Node | undefined = node.parent; up !== undefined; up = up.parent) {
    if (is.isNewExpression(up) && is.isIdentifier(up.expression) && up.expression.text.endsWith("Error")) return true;
    if (is.isPropertyAssignment(up) && is.isIdentifier(up.name) && up.name.text === "decides") return true;
    if (is.isStatement(up)) return false;
  }
  return false;
}

/** Each place that looks into a text: a member of it, a comparison, a pattern tried on it. */
function looked(node: Node): readonly Node[] {
  if (is.isPropertyAccessExpression(node) || is.isElementAccessExpression(node)) return [node.expression];
  if (is.isBinaryExpression(node) && [SyntaxKind.EqualsEqualsEqualsToken, SyntaxKind.ExclamationEqualsEqualsToken, SyntaxKind.EqualsEqualsToken, SyntaxKind.ExclamationEqualsToken].includes(node.operatorToken.kind)) {
    // Whether there is one at all is no look at its words.
    return [node.left, node.right].some((one) => one.kind === SyntaxKind.NullKeyword || (is.isIdentifier(one) && one.text === "undefined")) ? [] : [node.left, node.right];
  }
  if (is.isSwitchStatement(node)) return [node.expression];
  if (is.isCallExpression(node) && is.isPropertyAccessExpression(node.expression) && /^(?:test|exec)$/.test(node.expression.name.text)) return [...node.arguments];
  return [];
}
/** Whether a type as the compiler writes it is a wording, or one that may be missing. */
const isWording = (type: string): boolean => /^(?:(?:null|undefined) \| )*Wording(?: \| (?:null|undefined))*$/.test(type);

export const faults = (root: string): Promise<readonly string[]> => reading(root, async ({ project: { checker }, program }) => {
  const found: string[] = [];
  for (const source of program) {
    if (source.path === RULES) found.push(...moreThanFacts(source));
    for (const { node, file, names } of importsOf(source)) {
      if (file === `${MESSAGES}wording.ts` && !source.path.startsWith(MESSAGES) && names.some((one) => one === "wording" || one === "*")) found.push(shown(source, node, MADE));
    }
    const decides = DECIDES.some((folder) => source.path.startsWith(folder));
    for (const node of nodesOf(source)) {
      const text = decides ? textIn(node) : null;
      if (text !== null && SENTENCE.test(text) && !isSaidToNobody(node)) found.push(shown(source, node, "words are put together where something is decided"));
      if (source.path.startsWith(MESSAGES)) continue;
      if (is.isTypePredicateNode(node) && node.type !== undefined && is.isTypeReferenceNode(node.type) && is.isIdentifier(node.type.typeName) && node.type.typeName.text === "Wording") found.push(shown(source, node, MADE));
      for (const one of looked(node)) if (isWording(await checker.typeToString(await checker.getTypeAtLocation(one)))) found.push(shown(source, node, "a wording's words are read"));
    }
  }
  return found;
});

/** Where the type of what a rule says, or of a message, has another member than its name, its kind and its facts. */
function moreThanFacts(source: Source): readonly string[] {
  const types = nodesOf(source).filter((node) => is.isInterfaceDeclaration(node));
  return Object.entries(SAID).flatMap(([name, members]) => {
    const type = types.find((one) => one.name.text === name);
    if (type === undefined) return [`${source.path}: has no type ${name}`];
    const more = [...type.members].filter((one) => !(is.isPropertySignatureDeclaration(one) && is.isIdentifier(one.name) && members.includes(one.name.text)));
    return more.map((one) => shown(source, one, "what is said has a member beside its name and its facts"));
  });
}
