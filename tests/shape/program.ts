// The one reading of a tree through the compiler, for the tests of the source: the tree of this repository or a planted one. What
// more than one of them asks of it, its imports before all, is answered here. What a name stands for, where an import leads and what a
// file gives out is the compiler's to say: each can be written in more forms than a reader of the text would think of.
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { type Node, type SourceFile, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { API, type Checker, type Project, type Symbol as Named, SymbolFlags, type Type, TypeFlags } from "typescript/async";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** The folder of the program in the repository. */
export const PROGRAM = "payload/ts/";
/** Where the form of a rule stands, and of what it says. */
export const RULES = `${PROGRAM}core/rule.ts`;

/** A folder with the shape of this repository, holding only the files given, under the settings of the real one. */
export function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "tree-")));
  const config = {
    extends: join(ROOT, PROGRAM, "tsconfig.json"),
    compilerOptions: { typeRoots: [join(ROOT, "node_modules/@types")] },
    include: ["**/*.ts", "../../tests/**/*.ts"],
  };
  write(root, { ...files, "package.json": "{ \"type\": \"module\" }", [`${PROGRAM}tsconfig.json`]: JSON.stringify(config) });
  return root;
}
/** Writes files into a folder, each by its path from there. */
export function write(root: string, files: Readonly<Record<string, string>>): void {
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
}

export interface Source {
  /** From the tree's root. */
  readonly path: string;
  readonly file: SourceFile;
  readonly imports: readonly Import[];
}
export interface Tree {
  readonly root: string;
  readonly project: Project;
  /** Every TypeScript file of the tree's own that the compiler takes in, in the order of their paths. */
  readonly sources: readonly Source[];
  /** Those of the program. */
  readonly program: readonly Source[];
}

/** The compiler: one for all the trees of a process, for each start of it reads the language's own types again. It ends with the process. */
const compiler = new API({ cwd: ROOT });
/** Opens a tree. One with no program in it is none a rule can be held to, so it throws. */
async function open(root: string): Promise<{ readonly tree: Tree; readonly close: () => Promise<void> }> {
  const config = join(root, PROGRAM, "tsconfig.json");
  const snapshot = await compiler.createSnapshot({ openProjects: [config] });
  try {
    const project = snapshot.getConfiguredProject(config);
    if (project === undefined) throw new Error(`${config}: no project`);
    Object.defineProperty(project, "checker", { value: remembering(project.checker) });
    const files: Pick<Source, "path" | "file">[] = [];
    for (const name of [...(await project.program.getSourceFileNames())].sort()) {
      const path = relative(root, name);
      if (path.startsWith("..") || path.includes("node_modules/") || path.endsWith(".d.ts")) continue;
      const file = await project.program.getSourceFile(name);
      if (file !== undefined) files.push({ path, file });
    }
    const sources = await withImports(project, files);
    const program = sources.filter(({ path }) => path.startsWith(PROGRAM));
    if (program.length === 0) throw new Error(`${root}: holds no program`);
    return { tree: { root, project, sources, program }, close: () => snapshot.dispose() };
  } catch (error) {
    await snapshot.dispose();
    throw error;
  }
}
/** This repository's own tree, which every section reads. It is opened once for all the test files of a process, and is not closed. */
const own = once(() => open(ROOT));
/** Hands over a tree, and closes a planted one behind it. */
export async function reading<T>(root: string, use: (tree: Tree) => Promise<T> | T): Promise<T> {
  if (root === ROOT) return use((await own()).tree);
  const { tree, close } = await open(root);
  try {
    return await use(tree);
  } finally {
    await close();
  }
}

/** What was answered to one question, by what it was asked of: each word of a question leads on to the next. */
class Answers {
  private readonly next = new Map<unknown, Answers>();
  private given: { readonly answer: unknown } | null = null;
  behind(words: readonly unknown[]): Answers {
    return words.reduce<Answers>((at, word) => getOr(at.next, word, () => new Answers()), this);
  }
  get isOpen(): boolean {
    return this.given === null;
  }
  put(answer: unknown): void {
    this.given = { answer };
  }
  of(work: () => unknown): unknown {
    this.given ??= { answer: work() };
    return this.given.answer;
  }
}
/**
 * The compiler, asked each question once. It stands in another process, so a question costs the way there and back and hardly any work,
 * and a rule that follows values asks the same of the same few places thousands of times. A tree that is open does not change, and the
 * compiler hands out one object for one type, name or signature, so what it answered once stays true.
 */
function remembering(checker: Checker): Checker {
  const isAsked = (member: unknown): member is (...words: unknown[]) => unknown => typeof member === "function";
  const asked = new Map<keyof Checker, Answers>();
  return new Proxy(checker, {
    get(own, name: keyof Checker): unknown {
      const member: unknown = own[name];
      if (!isAsked(member)) return member;
      const answers = getOr(asked, name, () => new Answers());
      return (...words: unknown[]): unknown => {
        const [list] = words;
        if (!Array.isArray(list) || words.length > 1) return answers.behind(words).of(() => member.apply(own, words));
        // Of a list, each one is a question of its own, and those that are new go out together.
        const places: readonly unknown[] = list;
        const open = [...new Set(places)].filter((one) => answers.behind([one]).isOpen);
        const all = Promise.resolve(open.length === 0 ? [] : member.apply(own, [open]));
        for (const [i, one] of open.entries()) answers.behind([one]).put(all.then((found) => (Array.isArray(found) ? found[i] : undefined)));
        return Promise.all(places.map((one) => answers.behind([one]).of(() => undefined)));
      };
    },
  });
}

/** Every node of a file, each before what stands in it. */
export function nodesOf({ file }: Pick<Source, "file">): readonly Node[] {
  const all: Node[] = [];
  const visit = (node: Node): void => {
    all.push(node);
    node.forEachChild(visit);
  };
  visit(file);
  return all;
}
export const textOf = ({ file }: Source, node: Node): string => file.text.slice(node.getStart(file), node.end);

/** A fault as it is shown: the file, the line, why, and the first line of the text. */
export function shown(source: Source, node: Node, why: string): string {
  const { line } = source.file.getLineAndCharacterOfPosition(node.getStart(source.file));
  return `${source.path}:${line + 1}: ${why}: ${textOf(source, node).split("\n")[0]}`;
}

// ---- the imports

export interface Import {
  readonly node: Node;
  /** As it is written, and null where it is worked out while running. */
  readonly from: string | null;
  /** The path of the file it names from the tree's root, and null where it names no file of a tree: a package, a module of the system. */
  readonly file: string | null;
  /** It is gone once the types are. */
  readonly typesOnly: boolean;
  /** The names it takes, as the other file gives them. `*` is the whole module. */
  readonly names: readonly string[];
}

function specifiers(list: readonly Node[], whole: boolean): { readonly names: readonly string[]; readonly typesOnly: boolean } {
  const each = list.filter((one) => is.isImportSpecifier(one) || is.isExportSpecifier(one));
  return { names: each.map((one) => (one.propertyName ?? one.name).text), typesOnly: whole || (each.length > 0 && each.every((one) => one.isTypeOnly)) };
}

function bindings(node: Node): { readonly names: readonly string[]; readonly typesOnly: boolean } {
  if (is.isImportDeclaration(node)) {
    const clause = node.importClause;
    // An import that takes no name runs the file.
    if (clause === undefined) return { names: [], typesOnly: false };
    const whole = clause.phaseModifier === SyntaxKind.TypeKeyword;
    const named = clause.namedBindings;
    if (clause.name === undefined && named !== undefined && is.isNamedImports(named)) return specifiers(named.elements, whole);
    return { names: ["*"], typesOnly: whole };
  }
  if (is.isExportDeclaration(node) && node.exportClause !== undefined && is.isNamedExports(node.exportClause)) return specifiers(node.exportClause.elements, node.isTypeOnly);
  return { names: ["*"], typesOnly: is.isImportTypeNode(node) || is.isModuleDeclaration(node) || (is.isExportDeclaration(node) && node.isTypeOnly) };
}

/** What a place of a file names as another file: an import at its top, one passed on, one in a type, one made while running, and a module that is added to. */
function specifierOf(node: Node): Node | undefined {
  if (is.isImportDeclaration(node) || is.isExportDeclaration(node)) return node.moduleSpecifier;
  if (is.isImportTypeNode(node)) return is.isLiteralTypeNode(node.argument) ? node.argument.literal : node.argument;
  if (is.isExternalModuleReference(node)) return node.expression;
  if (is.isModuleDeclaration(node)) return is.isStringLiteral(node.name) ? node.name : undefined;
  if (!is.isCallExpression(node)) return undefined;
  return node.expression.kind === SyntaxKind.ImportKeyword || calledName(node) === "require" ? node.arguments[0] : undefined;
}
/** The files with their imports. Where one leads the compiler says, as it knows a file by more than one spelling; a file it has not stands where the words say. */
async function withImports(project: Project, files: readonly Pick<Source, "path" | "file">[]): Promise<readonly Source[]> {
  const named = files.map((one) => nodesOf(one).flatMap((node) => {
    const by = specifierOf(node);
    return by === undefined ? [] : [{ node, by }];
  }));
  const all = named.flat().map(({ by }) => by);
  const leadsTo = await project.checker.getSymbolAtLocation(all);
  const pathOf = new Map(files.map(({ path, file }) => [file.path, path]));
  const symbols = new Map(all.map((by, i) => [by, leadsTo[i]]));
  return files.map((one, i) => ({
    ...one,
    imports: (named[i] ?? []).map(({ node, by }) => {
      const from = isPlainText(by) ? by.text : null;
      const to = from === null ? undefined : symbols.get(by)?.declarations[0]?.path;
      const found = to === undefined ? undefined : pathOf.get(to);
      return { node, from, file: found ?? (from?.startsWith(".") === true ? join(dirname(one.path), from) : null), ...bindings(node) };
    }),
  }));
}

// ---- what a file gives out

export interface Given {
  readonly name: string;
  readonly type: Type;
  /** Where what the name stands for is declared: in this file, or in the one that passes it on to this. */
  readonly declared: Node;
}

/** What a symbol stands for, behind the names it is passed on by. */
export const behind = async ({ checker }: Project, symbol: Named): Promise<Named> => ((symbol.flags & SymbolFlags.Alias) === 0 ? symbol : checker.getAliasedSymbol(symbol));

/** The types a type may be, without the ones for there being none. */
export async function partsOf(type: Type): Promise<readonly Type[]> {
  const all = type.isUnionType() ? await type.getTypes() : [type];
  return all.filter(({ flags }) => (flags & (TypeFlags.Null | TypeFlags.Undefined)) === 0);
}

/**
 * Whether a type is, or holds, one that an answer is yes for: among what it may be, in what it is a list or a promise of, and in the
 * members the program gives it.
 */
export async function holds(project: Project, type: Type, asks: (one: Type) => Promise<boolean> | boolean, met = new Set<number>()): Promise<boolean> {
  const { checker } = project;
  for (const one of await partsOf(type)) {
    if (met.has(one.id)) continue;
    met.add(one.id);
    if (await asks(one)) return true;
    if (!one.isObjectType()) continue;
    const members = await ownMembers(one);
    const inner = [...(one.isTypeReference() ? await checker.getTypeArguments(one) : []), ...(await Promise.all(members.map((member) => checker.getTypeOfSymbol(member)))), ...(await checker.getIndexInfosOfType(one)).map(({ valueType }) => valueType)];
    for (const each of inner) if (await holds(project, each, asks, met)) return true;
  }
  return false;
}

/** The values a file gives out, by the names it gives them, in whatever form it does. A type is none. */
export async function valuesOf(project: Project, { file }: Source): Promise<readonly Given[]> {
  const { checker } = project;
  const module = await checker.getSymbolOfSourceFile(file.fileName);
  const given = module === undefined ? [] : await checker.getExportsOfModule(module);
  const all = await Promise.all(given.map(async (one): Promise<Given | null> => {
    const real = await behind(project, one);
    const declared = await (real.valueDeclaration ?? real.declarations[0])?.resolve(project);
    return (real.flags & SymbolFlags.Value) === 0 || declared === undefined ? null : { name: one.name, type: await checker.getTypeOfSymbol(real), declared };
  }));
  return all.filter((one) => one !== null);
}

/** What a node stands in, from the nearest out. */
export function over(node: Node): readonly Node[] {
  const all: Node[] = [];
  for (let up: Node | undefined = node.parent; up !== undefined; up = up.parent) all.push(up);
  return all;
}
/** The same as far as its statement, which is not among them. */
export function overInStatement(node: Node): readonly Node[] {
  const all = over(node);
  const end = all.findIndex(is.isStatement);
  return end === -1 ? all : all.slice(0, end);
}
/** The functions a node stands in, from the nearest out. */
export const functionsOver = (node: Node): readonly Node[] => over(node).filter(is.isFunctionLikeDeclaration);
/** Whether a node is a function that is written here, and not only told of. */
export const isFunction = (node: Node | undefined): node is Node & { readonly body: Node } => node !== undefined && is.isFunctionLikeDeclaration(node) && "body" in node && node.body !== undefined;

// ---- the names of the runtime

/** Whether a word or an expression stands for a value where it stands, and is not the name of a member, a key, a type or a thing declared here. */
export function isValue(node: Node): boolean {
  const up = node.parent;
  if (is.isShorthandPropertyAssignment(up) || is.isExportSpecifier(up)) return true;
  if (is.isTypeNode(up) || is.isQualifiedName(up)) return false;
  if (is.isBindingElement(up)) return up.initializer === node;
  return !("name" in up && up.name === node);
}
/** What a name stands for, where it stands. In `{ name }` it is the member's name too, and in `export { name }` the one it is given out by: the value is asked for. */
export const standsFor = async ({ checker }: Project, name: Node): Promise<Named | undefined> =>
  (is.isShorthandPropertyAssignment(name.parent) && name.parent.name === name ? checker.getShorthandAssignmentValueSymbol(name.parent)
    : is.isExportSpecifier(name.parent) ? checker.getExportSpecifierLocalTargetSymbol(name.parent) : checker.getSymbolAtLocation(name));
/** The names of a file that stand for a value the runtime gives: the language's own are among them. */
export async function runtimeNames(project: Project, source: Source): Promise<readonly Node[]> {
  const names = nodesOf(source).filter((node) => is.isIdentifier(node) && isValue(node));
  const symbols = await project.checker.getSymbolAtLocation(names);
  const given = await Promise.all(names.map(async (node, i) => {
    const symbol = is.isShorthandPropertyAssignment(node.parent) || is.isExportSpecifier(node.parent) ? await standsFor(project, node) : symbols[i];
    return textOf(source, node) === "globalThis" || isOfRuntime(symbol);
  }));
  return names.filter((_, i) => given[i] === true);
}

// ---- the members

/** A place that names a member of something: after a dot, in brackets, or in a pattern that takes it out, be it where a name is declared or where one is assigned. */
export interface Member {
  readonly node: Node;
  readonly name: string;
  /** The member itself, where the type of what it is a member of has one of that name. */
  readonly symbol: Named | undefined;
}
/** The word that names a member, or an expression worked out to one. */
export function memberNamed(node: Node): Node | undefined {
  if (is.isPropertyAccessExpression(node)) return node.name;
  if (is.isElementAccessExpression(node)) return node.argumentExpression;
  const key = is.isBindingElement(node) && is.isObjectBindingPattern(node.parent) && node.dotDotDotToken === undefined ? (node.propertyName ?? node.name)
    : (is.isPropertyAssignment(node) || is.isShorthandPropertyAssignment(node)) && isTarget(node.parent) ? node.name : undefined;
  return key !== undefined && is.isComputedPropertyName(key) ? key.expression : key;
}
/** Whether an object or a list that is written here is what something is assigned to, and so is taken apart and not made. */
export function isTarget(node: Node): boolean {
  const up = node.parent;
  if (is.isBinaryExpression(up)) return up.left === node && is.isAssignmentOperator(up.operatorToken.kind);
  if (is.isForOfStatement(up)) return up.initializer === node;
  if (is.isPropertyAssignment(up)) return up.initializer === node && isTarget(up.parent);
  return (is.isArrayLiteralExpression(up) || is.isSpreadElement(up)) && isTarget(up);
}
/** The type of what a member is taken from. */
async function takenApart(project: Project, node: Node): Promise<Type | undefined> {
  const { checker } = project;
  if (is.isPropertyAccessExpression(node) || is.isElementAccessExpression(node)) return checker.getTypeAtLocation(node.expression);
  if (is.isBindingElement(node)) return checker.getTypeAtLocation(node.parent);
  // The compiler answers for no pattern in the rest of a list: what is taken out there is known by its name alone.
  return is.isObjectLiteralExpression(node.parent) && !overInStatement(node).some(is.isSpreadElement) ? checker.getTypeOfAssignmentPattern(node.parent) : undefined;
}
/** Every member a file names, by whatever way. A name that is worked out counts by each word its type lets it be. */
export async function membersOf(project: Project, source: Source): Promise<readonly Member[]> {
  const { checker } = project;
  const all = nodesOf(source).flatMap((node) => {
    const by = memberNamed(node);
    return by === undefined ? [] : [{ node, by }];
  });
  const symbols = await checker.getSymbolAtLocation(all.map(({ by }) => by));
  return (await Promise.all(all.map(async ({ node, by }, i): Promise<readonly Member[]> => {
    const word = wordOf(by);
    const said = word === null ? [] : [word];
    const names = word !== null ? said : (await partsOf(await checker.getTypeAtLocation(by))).flatMap((one) => (one.isStringLiteralType() ? [one.value] : []));
    return Promise.all(names.map(async (name) => {
      const own = symbols[i];
      if (isOfRuntime(own)) return { node: by, name, symbol: own };
      const held = await Promise.all((await partsOf((await takenApart(project, node)) ?? (await checker.getTypeAtLocation(node)))).map((one) => checker.getPropertyOfType(one, name)));
      return { node: by, name, symbol: held.find((one) => one !== undefined) ?? own };
    }));
  }))).flat();
}

/** Where a file takes a value of one other file: by an import, by a name passed on, or as a member of a whole module, through any file between. */
export async function takenFrom(project: Project, source: Source, other: string): Promise<readonly Node[]> {
  // `{ a as b }` names one thing twice.
  const names = nodesOf(source).filter((node) => (is.isIdentifier(node) || is.isStringLiteral(node)) && (is.isImportClause(node.parent)
    || ((is.isImportSpecifier(node.parent) || is.isExportSpecifier(node.parent)) && (node.parent.propertyName ?? node.parent.name) === node)));
  const symbols = await project.checker.getSymbolAtLocation(names);
  const named = [...names.map((node, i) => ({ node, symbol: symbols[i] })), ...(await membersOf(project, source))];
  const taken = await Promise.all(named.map(async ({ symbol }) => {
    const real = symbol === undefined ? undefined : await behind(project, symbol);
    return real !== undefined && (real.flags & SymbolFlags.Value) !== 0 && real.declarations.some(({ path }) => path === other);
  }));
  return named.filter((_, i) => taken[i] === true).map(({ node }) => node);
}

/** A text that is written whole. */
export const isPlainText = (node: Node): node is Node & { readonly text: string } => is.isStringLiteral(node) || is.isNoSubstitutionTemplateLiteral(node);
/** The word a literal is, or a plain name where it is the name of a member or a key, and null for everything else. */
export const wordOf = (node: Node): string | null => (isPlainText(node) || (is.isIdentifier(node) && isKey(node)) ? node.text : null);
const isKey = (node: Node): boolean => {
  const up = node.parent;
  if (is.isBindingElement(up)) return (up.propertyName ?? up.name) === node;
  return (is.isPropertyAccessExpression(up) || is.isPropertyAssignment(up) || is.isShorthandPropertyAssignment(up)) && up.name === node;
};

/** The word a call calls its function by: its own name, or the one it has as a member. */
export function calledName(call: Node): string | null {
  if (!is.isCallExpression(call)) return null;
  const member = memberNamed(call.expression);
  return member !== undefined ? wordOf(member) : is.isIdentifier(call.expression) ? call.expression.text : null;
}

// ---- small questions more than one rule asks

/** Whether a file the compiler knows is the language's or a package's, which declares what the runtime gives. */
export const isRuntimes = (path: string): boolean => path.includes("/node_modules/");
/** Whether what a name stands for is the runtime's. */
export const isOfRuntime = (symbol: Named | undefined): boolean => symbol?.declarations.some(({ path }) => isRuntimes(path)) === true;
/** The members of an object that the program gave it. */
export const ownMembers = async (type: Type): Promise<readonly Named[]> => (await type.getProperties()).filter((one) => one.declarations.length > 0 && !isOfRuntime(one));
export const isList = async ({ checker }: Project, type: Type): Promise<boolean> => (await checker.isArrayType(type)) || checker.isTupleType(type);
export const isCalled = async (type: Type): Promise<boolean> => (await type.getCallSignatures()).length > 0;
/** Whether a statement only says that something is there, which the runtime or another file is to give. */
export const isAmbient = (node: Node): boolean => (is.isVariableStatement(node) || is.isFunctionDeclaration(node) || is.isClassDeclaration(node) || is.isModuleDeclaration(node))
  && [...(node.modifiers ?? [])].some((one) => one.kind === SyntaxKind.DeclareKeyword);
/** Whether a file stands at one of these places of the program: a folder, with the stroke behind it, or a file. */
export const standsIn = ({ path }: Pick<Source, "path">, places: readonly string[]): boolean => places.some((place) => path.startsWith(`${PROGRAM}${place}`));
/** The name by which the compiler knows a file of the tree, and a text that is none's where the tree has no such file. */
export const keyOf = ({ sources }: Tree, path: string): string => sources.find((one) => one.path === path)?.file.path ?? "";
/** The file of the program by the name the compiler knows it by. */
export const fileAt = ({ program }: Tree, key: string | undefined): Source | undefined => program.find(({ file }) => file.path === key);
/** The type a file gives out by a name, and null where it gives out none. */
export async function typeGiven({ checker }: Project, source: Source | undefined, name: string): Promise<Type | null> {
  const module = source === undefined ? undefined : await checker.getSymbolOfSourceFile(source.file.fileName);
  const symbol = module === undefined ? undefined : await checker.getMemberInModuleExports(module, name);
  return symbol === undefined ? null : checker.getDeclaredTypeOfSymbol(symbol);
}
/** What a map holds for a key, worked out where it holds nothing yet. */
export function getOr<K, V>(all: { get(key: K): V | undefined; set(key: K, value: V): unknown }, key: K, make: () => V): V {
  const found = all.get(key) ?? make();
  all.set(key, found);
  return found;
}
/** What is worked out when it is first asked for, and once. */
export function once<T>(work: () => Promise<T>): () => Promise<T> {
  let done: Promise<T> | null = null;
  return () => (done ??= work());
}
const EITHER = new Set([
  SyntaxKind.QuestionQuestionToken, SyntaxKind.BarBarToken, SyntaxKind.AmpersandAmpersandToken,
  SyntaxKind.QuestionQuestionEqualsToken, SyntaxKind.BarBarEqualsToken, SyntaxKind.AmpersandAmpersandEqualsToken,
]);
/** The expressions whose value is this one's own: behind brackets, in each branch of a choice, and what an assignment gives. Null where the expression is none that hands a value on. */
export function handedOn(node: Node): readonly Node[] | null {
  if (is.isParenthesizedExpression(node) || is.isNonNullExpression(node) || is.isAsExpression(node) || is.isSatisfiesExpression(node) || is.isTypeAssertion(node)) return [node.expression];
  if (is.isConditionalExpression(node)) return [node.whenTrue, node.whenFalse];
  if (!is.isBinaryExpression(node)) return null;
  const sign = node.operatorToken.kind;
  if (EITHER.has(sign)) return [node.left, node.right];
  return sign === SyntaxKind.CommaToken || sign === SyntaxKind.EqualsToken ? [node.right] : null;
}
