// What no part keeps from one call to the next: a module assigns to no name at its top once it has loaded, and no function writes into
// an object it was handed, which is how two functions would pass values behind their results.
import { type Node, SyntaxKind, type VariableDeclaration } from "typescript/ast";
import * as is from "typescript/ast/is";
import { functionsOver, nodesOf, reading, shown, type Source, type Tree } from "./program.ts";

/** The methods that change what they are called on, by the kind of object. */
const CHANGES: Readonly<Record<string, readonly string[]>> = {
  Array: ["copyWithin", "fill", "pop", "push", "reverse", "shift", "sort", "splice", "unshift"],
  Map: ["clear", "delete", "getOrInsert", "getOrInsertComputed", "set"],
  Set: ["add", "clear", "delete"],
  WeakMap: ["delete", "getOrInsert", "getOrInsertComputed", "set"],
  WeakSet: ["add", "delete"],
};
const METHODS = new Set(Object.values(CHANGES).flat());
/** Those of the language that change their first argument. */
const OF_OBJECT = /^(?:Object\.(?:assign|defineProperty|defineProperties|setPrototypeOf)|Reflect\.(?:set|deleteProperty|defineProperty|setPrototypeOf))$/;
/** Those that hand out a part of an object, which is still the object's. */
const TAKES_OUT = /^(?:at|get|getOrInsert|getOrInsertComputed)$/;

interface Write {
  readonly node: Node;
  /** The name that is written to, or that what is written into begins with. */
  readonly name: Node;
  /** Whether it is the object behind the name that is changed, and not which value the name has. */
  readonly into: boolean;
  /** For a method: the object, whose kind says whether the method changes it. */
  readonly by?: { readonly object: Node; readonly method: string };
}

/** The name an expression begins with, and whether the expression is a part of it. What is made on the spot begins with none. */
function rootOf(node: Node): { readonly name: Node | null; readonly isPart: boolean } {
  if (is.isPropertyAccessExpression(node) || is.isElementAccessExpression(node)) return { ...rootOf(node.expression), isPart: true };
  if (is.isParenthesizedExpression(node) || is.isNonNullExpression(node) || is.isAsExpression(node)) return rootOf(node.expression);
  if (is.isCallExpression(node) && is.isPropertyAccessExpression(node.expression) && TAKES_OUT.test(node.expression.name.text)) return { ...rootOf(node.expression.expression), isPart: true };
  // A value with another for where there is none may be the first.
  if (is.isBinaryExpression(node) && (node.operatorToken.kind === SyntaxKind.QuestionQuestionToken || node.operatorToken.kind === SyntaxKind.BarBarToken)) return rootOf(node.left);
  return { name: is.isIdentifier(node) || node.kind === SyntaxKind.ThisKeyword ? node : null, isPart: false };
}

/** Each place the target of an assignment holds: itself, or every one of a pattern. */
function targets(node: Node): readonly Node[] {
  if (is.isParenthesizedExpression(node) || is.isSpreadElement(node) || is.isSpreadAssignment(node)) return targets(node.expression);
  if (is.isArrayLiteralExpression(node)) return [...node.elements].flatMap(targets);
  if (is.isObjectLiteralExpression(node)) return [...node.properties].flatMap(targets);
  if (is.isPropertyAssignment(node)) return targets(node.initializer);
  if (is.isShorthandPropertyAssignment(node)) return [node.name];
  // A pattern's part with a value for where there is none.
  return is.isBinaryExpression(node) ? targets(node.left) : [node];
}

function writesOf(source: Source): readonly Write[] {
  const assigned = (node: Node, target: Node): readonly Write[] => targets(target).flatMap((one) => {
    const { name, isPart } = rootOf(one);
    return name === null ? [] : [{ node, name, into: isPart }];
  });
  const changed = (node: Node, object: Node, by?: NonNullable<Write["by"]>): readonly Write[] => {
    const { name } = rootOf(object);
    return name === null ? [] : [{ node, name, into: true, ...(by === undefined ? {} : { by }) }];
  };
  const all = nodesOf(source).flatMap((node): readonly Write[] => {
    if (is.isBinaryExpression(node) && is.isAssignmentOperator(node.operatorToken.kind)) return assigned(node, node.left);
    if ((is.isPrefixUnaryExpression(node) || is.isPostfixUnaryExpression(node)) && (node.operator === SyntaxKind.PlusPlusToken || node.operator === SyntaxKind.MinusMinusToken)) return assigned(node, node.operand);
    if (is.isDeleteExpression(node)) return assigned(node, node.expression);
    if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression)) return [];
    const { expression: object, name } = node.expression;
    const first = node.arguments[0];
    if (first !== undefined && is.isIdentifier(object) && OF_OBJECT.test(`${object.text}.${name.text}`)) return changed(node, first);
    return METHODS.has(name.text) ? changed(node, object, { object, method: name.text }) : [];
  });
  // A pattern's part with a value for where there is none is an assignment inside another: one write, met twice.
  const met = new Set<Node>();
  return all.filter(({ name }) => !met.has(name) && met.add(name));
}

/** Where what a function writes to comes from. */
type Origin = "its own" | "the module's top" | "another module" | "handed to it" | "the runtime's";

/** What a variable of a function got its value from: what it is declared with, or what the loop that declares it goes through. */
function givenBy(variable: VariableDeclaration): Node | null {
  const loop = variable.parent?.parent;
  return variable.initializer ?? (loop !== undefined && is.isForOfStatement(loop) ? loop.expression : null);
}

/** Where a name comes from. With the object behind it in question, a second name for an object comes from where the first does. */
async function originOf(tree: Tree, name: Node, into: boolean): Promise<Origin> {
  if (name.kind === SyntaxKind.ThisKeyword) return functionsOver(name).some(is.isConstructorDeclaration) ? "its own" : "handed to it";
  const handle = (await tree.project.checker.getSymbolAtLocation(name))?.declarations[0];
  if (handle === undefined || !tree.sources.some(({ file }) => file.path === handle.path)) return "the runtime's";
  const declared = await handle.resolve(tree.project);
  for (let up: Node | undefined = declared; up !== undefined; up = up.parent) {
    if (is.isImportDeclaration(up)) return "another module";
    if (is.isParameterDeclaration(up)) return "handed to it";
    if (is.isVariableDeclaration(up)) {
      if (functionsOver(up).length === 0) return "the module's top";
      const from = givenBy(up);
      const first = from === null ? null : rootOf(from).name;
      return into && first !== null ? originOf(tree, first, into) : "its own";
    }
  }
  return "the module's top";
}

const WHY: Readonly<Record<Exclude<Origin, "its own">, string>> = {
  "the module's top": "a value kept at the module's top",
  "another module": "a write into another module's value",
  "handed to it": "a write into an object that was handed over",
  "the runtime's": "a write into an object of the runtime's",
};

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { checker } = tree.project;
  /** Whether a method changes the object it is called on, whatever else the object could be. */
  const changes = async ({ object, method }: NonNullable<Write["by"]>): Promise<boolean> => {
    const type = await checker.getTypeAtLocation(object);
    const kinds = await Promise.all((type.isUnionType() ? await type.getTypes() : [type]).map((one) => one.getSymbol()));
    return kinds.some((kind) => CHANGES[kind?.name ?? ""]?.includes(method) === true);
  };
  const found: string[] = [];
  for (const source of tree.program) {
    for (const { node, name, into, by } of writesOf(source)) {
      // While the module loads nobody has read its values yet.
      if (functionsOver(node).length === 0) continue;
      if (by !== undefined && !(await changes(by))) continue;
      const origin = await originOf(tree, name, into);
      // A parameter is a name of the function's own; only what stands behind it is not.
      if (origin === "its own" || (origin === "handed to it" && !into)) continue;
      found.push(shown(source, node, WHY[origin]));
    }
  }
  return found;
});
