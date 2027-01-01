// The one reading of a tree through the compiler, for the tests of the source: the tree of this repository or a planted one. What
// more than one of them asks of it, its imports before all, is answered here.
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative } from "node:path";
import { type ArrowFunction, type FunctionDeclaration, type FunctionExpression, type Node, type SourceFile, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { API, type Project } from "typescript/async";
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
    const sources: Source[] = [];
    for (const name of [...(await project.program.getSourceFileNames())].sort()) {
      const path = relative(root, name);
      if (path.startsWith("..") || path.includes("node_modules/") || path.endsWith(".d.ts")) continue;
      const file = await project.program.getSourceFile(name);
      if (file !== undefined) sources.push({ path, file });
    }
    const program = sources.filter(({ path }) => path.startsWith(PROGRAM));
    if (program.length === 0) throw new Error(`${root}: holds no program`);
    return await use({ root, project, sources, program });
  } finally {
    await api.close();
  }
}

/** Every node of a file, each before what stands in it. */
export function nodesOf({ file }: Source): readonly Node[] {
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
  return { names: ["*"], typesOnly: is.isImportTypeNode(node) || (is.isExportDeclaration(node) && node.isTypeOnly) };
}

/** Each import of a file: one at its top, one passed on, one in a type and one made while running. */
export function importsOf(source: Source): readonly Import[] {
  return nodesOf(source).flatMap((node): readonly Import[] => {
    const named = (is.isImportDeclaration(node) || is.isExportDeclaration(node)) ? node.moduleSpecifier
      : is.isImportTypeNode(node) ? (is.isLiteralTypeNode(node.argument) ? node.argument.literal : node.argument)
      : is.isCallExpression(node) && node.expression.kind === SyntaxKind.ImportKeyword ? node.arguments[0]
      : undefined;
    if (named === undefined) return [];
    const from = is.isStringLiteral(named) ? named.text : null;
    return [{ node, from, file: from?.startsWith(".") === true ? join(dirname(source.path), from) : null, ...bindings(node) }];
  });
}

// ---- what a file gives out

export interface Given {
  readonly name: string;
  readonly node: Node;
  /** The function it is, and null for any other value. */
  readonly does: FunctionDeclaration | ArrowFunction | FunctionExpression | null;
}

const isGiven = (node: { readonly modifiers?: Iterable<Node> }): boolean => [...(node.modifiers ?? [])].some((one) => one.kind === SyntaxKind.ExportKeyword);

/** The values a file gives out by name. A type is none. */
export function valuesOf({ file }: Source): readonly Given[] {
  return [...file.statements].flatMap((one): readonly Given[] => {
    if (is.isFunctionDeclaration(one) && isGiven(one) && one.name !== undefined) return [{ name: one.name.text, node: one, does: one }];
    if (is.isClassDeclaration(one) && isGiven(one) && one.name !== undefined) return [{ name: one.name.text, node: one, does: null }];
    if (is.isVariableStatement(one) && isGiven(one)) {
      return [...one.declarationList.declarations].flatMap((each) => (is.isIdentifier(each.name) ? [{ name: each.name.text, node: each, does: functionIn(each.initializer) }] : []));
    }
    if (is.isExportDeclaration(one) && !one.isTypeOnly && one.exportClause !== undefined && is.isNamedExports(one.exportClause)) {
      return [...one.exportClause.elements].filter((each) => !each.isTypeOnly).map((each) => ({ name: each.name.text, node: each, does: null }));
    }
    return [];
  });
}
const functionIn = (node: Node | undefined): Given["does"] => (node !== undefined && (is.isArrowFunction(node) || is.isFunctionExpression(node)) ? node : null);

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
/** The names of a file that stand for a value the runtime gives: the language's own are among them. */
export async function runtimeNames(project: Project, source: Source): Promise<readonly Node[]> {
  const names = nodesOf(source).filter((node) => is.isIdentifier(node) && isValue(node));
  const symbols = names.length === 0 ? [] : await project.checker.getSymbolAtLocation(names);
  return names.filter((node, i) => textOf(source, node) === "globalThis" || symbols[i]?.declarations.some((one) => one.path.includes("/node_modules/") || one.path.includes("bundled:")) === true);
}
