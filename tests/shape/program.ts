// The one reading of a tree through the compiler, for the tests of the source: the tree of this repository or a planted one. What
// more than one of them asks of it, its imports before all, is answered here. What a name stands for, where an import leads and what a
// file gives out is the compiler's to say: each can be written in more forms than a reader of the text would think of.
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { type Node, type SourceFile, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { API, type Project, type Symbol as Named, SymbolFlags, type Type, TypeFlags } from "typescript/async";
import { ROOT } from "../../tools/ts/sandbox.ts";

/** The folder of the program in the repository. */
export const PROGRAM = "payload/ts/";

/** A folder with the shape of this repository, holding only the files given, under the settings of the real one. */
export function plant(files: Readonly<Record<string, string>>): string {
  const root = realpathSync(mkdtempSync(join(tmpdir(), "tree-")));
  const config = {
    extends: join(ROOT, PROGRAM, "tsconfig.json"),
    compilerOptions: { typeRoots: [join(ROOT, "node_modules/@types")] },
    include: ["**/*.ts", "../../tests/**/*.ts"],
  };
  for (const [path, text] of Object.entries({ ...files, "package.json": "{ \"type\": \"module\" }", [`${PROGRAM}tsconfig.json`]: JSON.stringify(config) })) {
    mkdirSync(dirname(join(root, path)), { recursive: true });
    writeFileSync(join(root, path), text);
  }
  return root;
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

/** Opens a tree, hands it over and closes it. A tree with no program in it is none a rule can be held to, so it throws. */
export async function reading<T>(root: string, use: (tree: Tree) => Promise<T> | T): Promise<T> {
  const api = new API({ cwd: root });
  try {
    const config = join(root, PROGRAM, "tsconfig.json");
    const project = (await api.createSnapshot({ openProjects: [config] })).getConfiguredProject(config);
    if (project === undefined) throw new Error(`${config}: no project`);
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
    return await use({ root, project, sources, program });
  } finally {
    await api.close();
  }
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
  const { expression: called } = node;
  const loads = called.kind === SyntaxKind.ImportKeyword || (is.isIdentifier(called) && called.text === "require") || (is.isPropertyAccessExpression(called) && called.name.text === "require");
  return loads ? node.arguments[0] : undefined;
}
/** The files with their imports. Where one leads the compiler says, as it knows a file by more than one spelling; a file it has not stands where the words say. */
async function withImports(project: Project, files: readonly Pick<Source, "path" | "file">[]): Promise<readonly Source[]> {
  const named = files.map((one) => nodesOf(one).flatMap((node) => {
    const by = specifierOf(node);
    return by === undefined ? [] : [{ node, by }];
  }));
  const all = named.flat().map(({ by }) => by);
  const leadsTo = all.length === 0 ? [] : await project.checker.getSymbolAtLocation(all);
  const pathOf = new Map(files.map(({ path, file }) => [file.path, path]));
  const symbols = new Map(all.map((by, i) => [by, leadsTo[i]]));
  return files.map((one, i) => ({
    ...one,
    imports: (named[i] ?? []).map(({ node, by }) => {
      const from = is.isStringLiteral(by) || is.isNoSubstitutionTemplateLiteral(by) ? by.text : null;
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

/** The functions a node stands in, from the nearest out. */
export function functionsOver(node: Node): readonly Node[] {
  const over: Node[] = [];
  for (let up: Node | undefined = node.parent; up !== undefined; up = up.parent) if (is.isFunctionLikeDeclaration(up)) over.push(up);
  return over;
}

// ---- the names of the runtime

/** A name that stands for a value, and is not the name of a member, a key or a thing declared here. */
function isValue(node: Node): boolean {
  const up = node.parent;
  if (is.isTypeNode(up) || is.isExpressionWithTypeArguments(up)) return false;
  if (is.isPropertyAccessExpression(up)) return up.expression === node;
  if (is.isPropertyAssignment(up)) return up.initializer === node;
  return !(is.isImportSpecifier(up) || is.isPropertySignatureDeclaration(up) || is.isPropertyDeclaration(up) || is.isMethodDeclaration(up));
}
/** What a name stands for. In `{ name }` it is the member's name too, and the value is asked for. */
export const standsFor = async ({ checker }: Project, name: Node): Promise<Named | undefined> =>
  (is.isShorthandPropertyAssignment(name.parent) ? checker.getShorthandAssignmentValueSymbol(name.parent) : checker.getSymbolAtLocation(name));
/** The names of a file that stand for a value the runtime gives: the language's own are among them. */
export async function runtimeNames(project: Project, source: Source): Promise<readonly Node[]> {
  const names = nodesOf(source).filter((node) => is.isIdentifier(node) && isValue(node));
  const symbols = names.length === 0 ? [] : await project.checker.getSymbolAtLocation(names);
  const given = await Promise.all(names.map(async (node, i) => {
    const symbol = is.isShorthandPropertyAssignment(node.parent) ? await standsFor(project, node) : symbols[i];
    return textOf(source, node) === "globalThis" || symbol?.declarations.some((one) => isRuntimes(one.path)) === true;
  }));
  return names.filter((_, i) => given[i] === true);
}
/** Whether a word stands where a member of something is named: after a dot, in brackets, or in a pattern that takes it out. */
export function isMember(node: Node): boolean {
  const up = node.parent;
  if (is.isPropertyAccessExpression(up)) return up.name === node;
  if (is.isElementAccessExpression(up)) return up.argumentExpression === node;
  return is.isBindingElement(up) && (up.propertyName ?? up.name) === node;
}
/** Where a file takes a value of one other file: by an import, by a name passed on, or as a member of a whole module, through any file between. */
export async function takenFrom(project: Project, source: Source, other: string): Promise<readonly Node[]> {
  const names = nodesOf(source).filter((node) => (is.isIdentifier(node) || is.isStringLiteral(node))
    && (isMember(node) || is.isImportSpecifier(node.parent) || is.isExportSpecifier(node.parent) || is.isImportClause(node.parent)));
  const symbols = names.length === 0 ? [] : await project.checker.getSymbolAtLocation(names);
  const taken = await Promise.all(symbols.map(async (one) => {
    const real = one === undefined ? undefined : await behind(project, one);
    return real !== undefined && (real.flags & SymbolFlags.Value) !== 0 && real.declarations.some(({ path }) => path === other);
  }));
  // `{ a as b }` names one thing twice.
  return names.filter((node, i) => taken[i] === true && !((is.isImportSpecifier(node.parent) || is.isExportSpecifier(node.parent)) && node.parent.propertyName !== undefined && node.parent.name === node));
}
/** Whether a file the compiler knows is the language's or a package's, which declares what the runtime gives. */
export const isRuntimes = (path: string): boolean => path.includes("/node_modules/") || path.includes("bundled:");
