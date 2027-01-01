// Words are made in one place, as an answer leaves the program. What a rule says is its name and its facts; no part that decides puts
// a sentence together; only the messages folder makes a wording; and nothing learns what happened from a wording's words. What a tool
// gives a program to read is no wording but a value of a format, which nothing but the formats can write: formats.ts holds that.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { SymbolFlags, type Type, TypeFlags } from "typescript/async";
import { nodesOf, partsOf, PROGRAM, reading, shown, type Source, takenFrom, type Tree } from "./program.ts";

const MESSAGES = `${PROGRAM}messages/`;
const DECIDES = ["core", "formats", "domain", "operations"].map((folder) => `${PROGRAM}${folder}/`);

/** What writes an answer in the harness's own fields, so it may take a wording for the text it is. */
const ADAPTER = `${PROGRAM}claude-code/`;
/** What carries a text out of the program or into a file, and knows no message: it may be handed a wording as text. */
const CARRIES = ["formats", "system"].map((folder) => `${PROGRAM}${folder}/`);

const MADE = "a wording is made outside the messages folder";
const READ = "a wording's words are read";

/** What a rule says and what a message is, whole: a member more could hold words. */
const RULES = `${PROGRAM}core/rule.ts`;
const SAID: Readonly<Record<string, readonly string[]>> = { Said: ["rule", "says", "facts"], Message: ["message", "facts"] };

// ---- a sentence, which is a sentence by its words alone: no type tells it from another text, so the words are what is read

/** Four words in a row are a sentence or a good part of one. A name, a command and a mark of a document are shorter. */
const SENTENCE = /[A-Za-z][a-z'’]*(?:,? [A-Za-z][a-z'’]*){3}/;
const isPlus = (node: Node | undefined): boolean => node !== undefined && is.isBinaryExpression(node) && node.operatorToken.kind === SyntaxKind.PlusToken;
/** The text an expression puts together, with a word for each value that is put into it, and null where it is no text that is written here. */
function textIn(node: Node): string | null {
  const part = (one: Node): string => textIn(one) ?? "value";
  if (is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node)) return node.text;
  if (is.isTemplateExpression(node)) return node.head.text + [...node.templateSpans].map((one) => part(one.expression) + one.literal.text).join("");
  if (is.isParenthesizedExpression(node)) return textIn(node.expression);
  if (is.isBinaryExpression(node) && isPlus(node)) return textIn(node.left) === null && textIn(node.right) === null ? null : part(node.left) + part(node.right);
  if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression)) return null;
  const { expression: object, name } = node.expression;
  if (name.text === "concat" && textIn(object) !== null) return [object, ...node.arguments].map(part).join("");
  if (name.text === "join" && is.isArrayLiteralExpression(object)) return [...object.elements].map(part).join(node.arguments[0] === undefined ? "," : part(node.arguments[0]));
  return null;
}
/** Whether a text is a part of a longer one that is put together round it. */
function isPart(node: Node): boolean {
  for (let up: Node | undefined = node.parent; up !== undefined && !is.isStatement(up); up = up.parent) if (is.isExpression(up) && textIn(up) !== null) return true;
  return false;
}
/** A sentence that is no wording: what a rule decides, which the printed list of rules shows, and the words of a fault of the program, which is thrown. */
async function isSaidToNobody({ project: { checker }, program }: Tree, node: Node): Promise<boolean> {
  const rules = program.find(({ path }) => path === RULES)?.file.path;
  for (let up: Node | undefined = node.parent; up !== undefined && !is.isStatement(up); up = up.parent) {
    if ((is.isNewExpression(up) || is.isCallExpression(up)) && is.isThrowStatement(up.parent)) {
      const error = await checker.resolveName("Error", SymbolFlags.Type);
      return error !== undefined && checker.isTypeAssignableTo(await checker.getTypeAtLocation(up), await checker.getDeclaredTypeOfSymbol(error));
    }
    if (is.isPropertyAssignment(up) && is.isIdentifier(up.name) && up.name.text === "decides" && is.isCallExpression(up.parent.parent)) {
      return rules !== undefined && (await checker.getResolvedSignature(up.parent.parent)).declaration?.path === rules;
    }
  }
  return false;
}

// ---- a wording

/** The type of a wording, by which every other form of it is known. */
async function wordingOf({ project: { checker }, program }: Tree): Promise<Type | null> {
  const source = program.find(({ path }) => path === `${MESSAGES}wording.ts`);
  const module = source === undefined ? undefined : await checker.getSymbolOfSourceFile(source.file.fileName);
  const symbol = module === undefined ? undefined : await checker.getMemberInModuleExports(module, "Wording");
  return symbol === undefined ? null : checker.getDeclaredTypeOfSymbol(symbol);
}
/** What a type is of wordings: one, or none, or a list of them. A list may hold lists of its own kind without end. */
async function kindOf(tree: Tree, wording: Type, type: Type, met: ReadonlySet<number> = new Set()): Promise<"one" | "list" | null> {
  const { checker } = tree.project;
  for (const one of await partsOf(type)) {
    if (one.id === wording.id) return "one";
    if (met.has(one.id) || !one.isTypeReference() || !((await checker.isArrayType(one)) || (await checker.isTupleType(one)))) continue;
    for (const held of await checker.getTypeArguments(one)) if ((await kindOf(tree, wording, held, new Set([...met, one.id]))) !== null) return "list";
  }
  return null;
}

const COMPARES = new Set([
  SyntaxKind.EqualsEqualsEqualsToken, SyntaxKind.ExclamationEqualsEqualsToken, SyntaxKind.EqualsEqualsToken, SyntaxKind.ExclamationEqualsToken,
  SyntaxKind.LessThanToken, SyntaxKind.LessThanEqualsToken, SyntaxKind.GreaterThanToken, SyntaxKind.GreaterThanEqualsToken, SyntaxKind.PlusToken, SyntaxKind.InKeyword,
]);
/** The members of a list that make one text of what it holds. */
const JOINS = /^(?:join|toString|toLocaleString)$/;
/** Whether an expression hands on what stands in it as it is, so that its own place is the one to look at. */
const handsOn = (node: Node): boolean => is.isParenthesizedExpression(node) || is.isNonNullExpression(node) || is.isConditionalExpression(node) || is.isSatisfiesExpression(node)
  || (is.isBinaryExpression(node) && [SyntaxKind.QuestionQuestionToken, SyntaxKind.BarBarToken, SyntaxKind.AmpersandAmpersandToken].includes(node.operatorToken.kind));

/** Whether the place a wording stands at looks into its words. What writes an answer may put several into one text, and look into none. */
async function isLookedInto({ project: { checker } }: Tree, node: Node, kind: "one" | "list", writes: boolean): Promise<boolean> {
  const up = node.parent;
  if (writes && (kind === "list" || is.isTemplateSpan(up) || isPlus(up))) return false;
  if (is.isPropertyAccessExpression(up)) return up.expression === node && (kind === "one" || JOINS.test(up.name.text));
  if (is.isElementAccessExpression(up)) return up.expression === node && kind === "one";
  if (kind === "list") return is.isTemplateSpan(up);
  if (is.isBinaryExpression(up) && COMPARES.has(up.operatorToken.kind)) {
    // Whether there is one at all is no look at its words.
    const other = await checker.getTypeAtLocation(up.left === node ? up.right : up.left);
    return (other.flags & (TypeFlags.Null | TypeFlags.Undefined)) === 0;
  }
  return is.isTemplateSpan(up) || is.isSwitchStatement(up) || is.isCaseClause(up) || is.isSpreadElement(up) || (is.isForOfStatement(up) && up.expression === node)
    || (is.isVariableDeclaration(up) && !is.isIdentifier(up.name));
}
/** Whether a place asks for any text, so that what stands there is a wording no longer. */
async function takesAnyText({ project: { checker } }: Tree, node: Node, kind: "one" | "list"): Promise<boolean> {
  const wanted = is.isExpression(node) ? await checker.getContextualType(node) : undefined;
  if (wanted === undefined) return false;
  const text = await checker.getStringType();
  for (const one of await partsOf(wanted)) {
    if (one.isTypeParameter()) continue;
    const held = kind === "list" && one.isTypeReference() ? await checker.getTypeArguments(one) : [];
    for (const asked of held.length > 0 ? held : [one]) if (!asked.isTypeParameter() && (await checker.isTypeAssignableTo(text, asked))) return true;
  }
  return false;
}
/** Whether what takes it is a part that only carries it on. */
async function isCarried({ project: { checker }, program }: Tree, node: Node): Promise<boolean> {
  for (let up: Node | undefined = node.parent; up !== undefined && !is.isStatement(up) && !is.isArrowFunction(up); up = up.parent) {
    if (!is.isCallExpression(up)) continue;
    const taker = (await checker.getResolvedSignature(up)).declaration?.path;
    return program.some(({ path, file }) => file.path === taker && CARRIES.some((folder) => path.startsWith(folder)));
  }
  return false;
}

/** Where a file outside the folder makes a wording: with what makes one, or by vouching that a text is one. */
async function makes(tree: Tree, source: Source, wording: Type): Promise<readonly Node[]> {
  const { project: { checker }, program } = tree;
  const maker = program.find(({ path }) => path === `${MESSAGES}wording.ts`)?.file.path ?? "";
  const vouched = await Promise.all(nodesOf(source).map(async (node): Promise<readonly Node[]> => {
    if (is.isTypePredicateNode(node) && node.type !== undefined) return (await kindOf(tree, wording, await checker.getTypeFromTypeNode(node.type))) === null ? [] : [node];
    // A function that only says what it gives: the compiler lets its one body give any text.
    if (!(is.isFunctionDeclaration(node) || is.isMethodDeclaration(node)) || node.body !== undefined || node.type === undefined) return [];
    return (await kindOf(tree, wording, await checker.getTypeFromTypeNode(node.type))) === null ? [] : [node];
  }));
  return [...(await takenFrom(tree.project, source, maker)).map((node) => node.parent), ...vouched.flat()];
}
/** Where a file reads the words of one, or hands it on as any text. */
async function looks(tree: Tree, source: Source, wording: Type): Promise<readonly Node[]> {
  const all = nodesOf(source).filter((node) => is.isExpression(node) && !handsOn(node) && !isNamed(node));
  const types = all.length === 0 ? [] : await tree.project.checker.getTypeAtLocation(all);
  const found = await Promise.all(all.map(async (node, i): Promise<readonly Node[]> => {
    const type = types[i];
    const kind = type === undefined ? null : await kindOf(tree, wording, type);
    if (kind === null) return [];
    let at = node;
    while (handsOn(at.parent)) at = at.parent;
    if (await isLookedInto(tree, at, kind, source.path.startsWith(ADAPTER))) return [at.parent];
    return !source.path.startsWith(ADAPTER) && (await takesAnyText(tree, at, kind)) && !(await isCarried(tree, at)) ? [at] : [];
  }));
  return [...new Set(found.flat())];
}
/** A word that names a thing where it is declared or taken, and is no value there. */
function isNamed(node: Node): boolean {
  const up = node.parent;
  if (is.isPropertyAccessExpression(up) || is.isPropertyAssignment(up)) return up.name === node;
  return is.isImportSpecifier(up) || is.isExportSpecifier(up) || is.isBindingElement(up) || is.isParameterDeclaration(up) || ("name" in up && up.name === node && !is.isShorthandPropertyAssignment(up));
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const found: string[] = [];
  const wording = await wordingOf(tree);
  for (const source of tree.program) {
    if (source.path === RULES) found.push(...(await moreThanFacts(tree, source)));
    if (wording !== null && !source.path.startsWith(MESSAGES)) {
      for (const node of await makes(tree, source, wording)) found.push(shown(source, node, MADE));
      for (const node of await looks(tree, source, wording)) found.push(shown(source, node, READ));
    }
    if (!DECIDES.some((folder) => source.path.startsWith(folder))) continue;
    for (const node of nodesOf(source)) {
      const text = textIn(node);
      if (text !== null && SENTENCE.test(text) && !isPart(node) && !(await isSaidToNobody(tree, node))) found.push(shown(source, node, "words are put together where something is decided"));
    }
  }
  return found;
});

/** Where the type of what a rule says, or of a message, has another member than its name, its kind and its facts, by whatever way it got it. */
async function moreThanFacts({ project }: Tree, source: Source): Promise<readonly string[]> {
  const { checker } = project;
  const module = await checker.getSymbolOfSourceFile(source.file.fileName);
  const all = await Promise.all(Object.entries(SAID).map(async ([name, members]): Promise<readonly string[]> => {
    const symbol = module === undefined ? undefined : await checker.getMemberInModuleExports(module, name);
    if (symbol === undefined) return [`${source.path}: has no type ${name}`];
    const types = await partsOf(await checker.getDeclaredTypeOfSymbol(symbol));
    const more = (await Promise.all(types.map((one) => one.getProperties()))).flat().filter((one) => !members.includes(one.name));
    return Promise.all([...new Set(more)].map(async (one) => {
      const declared = await one.declarations[0]?.resolve(project);
      const why = "what is said has a member beside its name and its facts";
      return declared?.getSourceFile() === source.file ? shown(source, declared, why) : `${source.path}: ${why}: ${one.name}`;
    }));
  }));
  return all.flat();
}
