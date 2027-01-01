// What no part keeps from one call to the next: a module assigns to no name at its top once it has loaded, and no function writes into
// an object it was handed, which is how two functions would pass values behind their results. What a member is that changes an object,
// and what a name stands for, the compiler says. Where the object came from is followed through the names and the values of the one
// function; what another function gives back is taken for new, as its result is its own to answer for.
import { type Node, type PropertyAccessExpression, SyntaxKind, type VariableDeclaration } from "typescript/ast";
import * as is from "typescript/ast/is";
import { type Type, TypeFlags } from "typescript/async";
import { functionsOver, isRuntimes, nodesOf, partsOf, reading, shown, type Source, standsFor, type Tree } from "./program.ts";

// ---- what changes an object

/** The members of the runtime's that change the object they belong to, each after the name of its type. */
const CHANGES = [
  /^\w*Array\.(?:copyWithin|fill|pop|push|reverse|set|setFrom\w+|shift|sort|splice|unshift)$/,
  /^(?:Weak)?Map\.(?:clear|delete|getOrInsert|getOrInsertComputed|set)$/,
  /^(?:Weak)?Set\.(?:add|clear|delete)$/,
  /^(?:Date|DataView)\.set\w+$/,
  /^Buffer\.(?:write|swap)\w*$/,
  /^(?:URLSearchParams|Headers|FormData)\.(?:append|delete|set|sort)$/,
];
/** Those that change the first thing they are handed. */
const OF_ARGUMENT = /^(?:ObjectConstructor\.(?:assign|defineProperty|defineProperties|freeze|preventExtensions|seal|setPrototypeOf)|Reflect\.(?:defineProperty|deleteProperty|preventExtensions|set|setPrototypeOf)|Atomics\.(?!load$|isLockFree$)\w+)$/;

/** A member's name with its type's, for the runtime's own members. */
async function membersNames(tree: Tree, member: Node): Promise<readonly string[]> {
  const symbol = is.isBindingElement(member.parent) ? await memberTaken(tree, member.parent) : await tree.project.checker.getSymbolAtLocation(member);
  const declared = (symbol?.declarations ?? []).filter(({ path }) => isRuntimes(path));
  return Promise.all(declared.map(async (one) => {
    for (let up = (await one.resolve(tree.project))?.parent; up !== undefined; up = up.parent) {
      if (is.isInterfaceDeclaration(up) || is.isClassDeclaration(up) || is.isModuleDeclaration(up)) return `${up.name?.text ?? ""}.${symbol?.name ?? ""}`;
    }
    return "";
  }));
}
/** The member a part of a pattern takes out. */
async function memberTaken({ project: { checker } }: Tree, part: Node): Promise<Awaited<ReturnType<Type["getProperty"]>>> {
  if (!is.isBindingElement(part) || !is.isObjectBindingPattern(part.parent)) return undefined;
  const name = part.propertyName ?? part.name;
  return name !== undefined && (is.isIdentifier(name) || is.isStringLiteral(name)) ? (await checker.getTypeAtLocation(part.parent)).getProperty(name.text) : undefined;
}

// ---- the writes

/** A name that is given another value, or an object that is changed. */
type Write = { readonly node: Node } & ({ readonly name: Node } | { readonly into: Node });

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
const isAccess = (node: Node): node is Node & { readonly expression: Node } => is.isPropertyAccessExpression(node) || is.isElementAccessExpression(node);

/** What a node gives a new value by assigning, and the value where there is one. */
function assignedBy(node: Node): { readonly target: Node; readonly value?: Node; readonly isPart?: boolean } | null {
  if (is.isBinaryExpression(node) && is.isAssignmentOperator(node.operatorToken.kind)) return { target: node.left, value: node.right };
  if ((is.isPrefixUnaryExpression(node) || is.isPostfixUnaryExpression(node)) && (node.operator === SyntaxKind.PlusPlusToken || node.operator === SyntaxKind.MinusMinusToken)) return { target: node.operand };
  if (is.isDeleteExpression(node)) return { target: node.expression };
  if ((is.isForOfStatement(node) || is.isForInStatement(node)) && !is.isVariableDeclarationList(node.initializer)) return { target: node.initializer, ...(is.isForOfStatement(node) ? { value: node.expression, isPart: true } : {}) };
  return null;
}

/** The object a member that changes something changes, where it is named: its own, the first argument, or what a borrowed one is called on. */
async function changedBy(tree: Tree, member: Node): Promise<Node | null> {
  const names = await membersNames(tree, member);
  const [own, ofArgument] = [names.some((name) => CHANGES.some((one) => one.test(name))), names.some((name) => OF_ARGUMENT.test(name))];
  if (!own && !ofArgument) return null;
  const holder = member.parent;
  if (is.isBindingElement(holder)) {
    let up: Node = holder;
    while (!is.isVariableDeclaration(up) && !is.isParameterDeclaration(up)) up = up.parent;
    return own && is.isVariableDeclaration(up) ? (up.initializer ?? up.name) : member;
  }
  if (!isAccess(holder)) return null;
  const call = holder.parent;
  const isCalled = is.isCallExpression(call) && call.expression.pos === holder.pos;
  const borrowed = is.isPropertyAccessExpression(call) && /^(?:apply|bind|call)$/.test(call.name.text) && is.isCallExpression(call.parent) ? call.parent : null;
  if (ofArgument) return (isCalled ? call.arguments[0] : borrowed?.arguments[1]) ?? member;
  return (isPrototype(holder.expression) ? borrowed?.arguments[0] : holder.expression) ?? member;
}
const isPrototype = (node: Node): boolean => is.isPropertyAccessExpression(node) && node.name.text === "prototype";

/** The call a member is used by, where it is one: of itself, or of what lends it to another object. */
function callBy(holder: Node): Node {
  let at = holder;
  while (is.isPropertyAccessExpression(at.parent) && at.parent.expression === at) at = at.parent;
  return is.isCallExpression(at.parent) && at.parent.expression === at ? at.parent : holder;
}

/** A look with a pattern, which changes one that keeps the place it was at. */
const isLook = ({ name, expression }: PropertyAccessExpression): boolean => /^(?:exec|test)$/.test(name.text) && is.isIdentifier(expression);

async function writesOf(tree: Tree, source: Source): Promise<readonly Write[]> {
  const nodes = nodesOf(source);
  const assigned = nodes.flatMap((node) => targetsOf(node).map((one): Write => (isAccess(one) ? { node, into: one.expression } : { node, name: one })));
  const members = nodes.filter((node) => (is.isIdentifier(node) || is.isStringLiteral(node)) && (is.isBindingElement(node.parent) ? (node.parent.propertyName ?? node.parent.name) === node
    : is.isPropertyAccessExpression(node.parent) ? node.parent.name === node
    : is.isElementAccessExpression(node.parent) && node.parent.argumentExpression === node));
  const changed = await Promise.all(members.map(async (member): Promise<readonly Write[]> => {
    const into = await changedBy(tree, member);
    if (into !== null) return [{ node: callBy(member.parent), into }];
    const look = member.parent;
    return is.isPropertyAccessExpression(look) && isLook(look) && (await keepsItsPlace(tree, look)) ? [{ node: look.parent, into: look.expression }] : [];
  }));
  // A pattern's part with a value for where there is none is an assignment inside another: one write, met twice.
  const met = new Set<Node>();
  return [...assigned, ...changed.flat()].filter((one) => {
    const target = "name" in one ? one.name : one.into;
    return !met.has(target) && met.add(target).has(target);
  });
}
const targetsOf = (node: Node): readonly Node[] => {
  const by = assignedBy(node);
  // A pattern may leave a place out.
  return by === null ? [] : targets(by.target).filter((one) => !is.isOmittedExpression(one));
};
/** Whether the pattern a name stands for is made to go on from where it was. */
async function keepsItsPlace(tree: Tree, access: PropertyAccessExpression): Promise<boolean> {
  const declared = await (await standsFor(tree.project, access.expression))?.valueDeclaration?.resolve(tree.project);
  const made = declared !== undefined && is.isVariableDeclaration(declared) ? declared.initializer : undefined;
  if (made === undefined) return false;
  if (is.isRegularExpressionLiteral(made)) return /\/[a-z]*[gy][a-z]*$/.test(made.text);
  const flags = is.isNewExpression(made) || is.isCallExpression(made) ? made.arguments?.[1] : undefined;
  return flags !== undefined && is.isStringLiteral(flags) && /[gy]/.test(flags.text);
}

// ---- where an object came from

const WHY = {
  top: "a value kept at the module's top",
  elsewhere: "a write into another module's value",
  handed: "a write into an object that was handed over",
  runtime: "a write into an object of the runtime's",
} as const;
/** Null where it is the function's own, which is then the function that declared it. */
interface Origin {
  readonly why: keyof typeof WHY | null;
  readonly within?: Node;
}

/** Those that hand out a part of an object, which is still the object's. */
const TAKES_OUT = /^(?:at|find|findLast|get|getOrInsert|getOrInsertComputed|pop|shift)$/;
/** Those that hand back the object itself. */
const SAME = /^(?:add|copyWithin|fill|reverse|set|sort)$/;
/** Those that make another one with the same parts. */
const COPIES = /^(?:concat|entries|filter|flat|slice|splice|toReversed|toSorted|toSpliced|values|with)$/;
/** Those of the language that do either with what they are handed. */
const OF_HANDED = /^(?:Object\.(?:assign|freeze|seal)|Object\.(?:entries|values|fromEntries)|Array\.from)$/;

const PRIMITIVE = TypeFlags.StringLike | TypeFlags.NumberLike | TypeFlags.BooleanLike | TypeFlags.BigIntLike | TypeFlags.ESSymbolLike | TypeFlags.Void;

class Origins {
  private readonly tree: Tree;
  private readonly source: Source;
  /** The values each name is given after it was declared, by what it stands for. */
  private later: ReadonlyMap<number, readonly (readonly [value: Node, deep: number])[]> | null = null;
  constructor(tree: Tree, source: Source) {
    this.tree = tree;
    this.source = source;
  }

  /** Where the objects behind an expression come from. `deep` says how far inside what stands here the object is. */
  async of(node: Node, deep = 0, met: ReadonlySet<Node> = new Set()): Promise<readonly Origin[]> {
    const inside = (one: Node, more = 0): Promise<readonly Origin[]> => this.of(one, Math.max(deep + more, 0), met);
    const each = async (all: readonly Node[], more = 0): Promise<readonly Origin[]> => (await Promise.all(all.map((one) => inside(one, more)))).flat();
    if (isAccess(node)) return inside(node.expression, 1);
    if (is.isParenthesizedExpression(node) || is.isNonNullExpression(node) || is.isAsExpression(node) || is.isSatisfiesExpression(node) || is.isTypeAssertion(node) || is.isAwaitExpression(node)) return inside(node.expression);
    if (is.isConditionalExpression(node)) return each([node.whenTrue, node.whenFalse]);
    if (is.isBinaryExpression(node)) {
      const sign = node.operatorToken.kind;
      if (sign === SyntaxKind.QuestionQuestionToken || sign === SyntaxKind.BarBarToken || sign === SyntaxKind.AmpersandAmpersandToken) return each([node.left, node.right]);
      return sign === SyntaxKind.CommaToken || is.isAssignmentOperator(sign) ? inside(node.right) : [];
    }
    if (is.isIdentifier(node) || node.kind === SyntaxKind.ThisKeyword) return this.ofName(node, deep, met);
    // What is made here is new, and what it is made of is not.
    if (deep === 0) return is.isCallExpression(node) ? this.ofCall(node, deep, inside) : [];
    if (is.isArrayLiteralExpression(node)) return (await Promise.all([...node.elements].map((one) => (is.isSpreadElement(one) ? inside(one.expression) : inside(one, -1))))).flat();
    if (is.isObjectLiteralExpression(node)) {
      return (await Promise.all([...node.properties].map((one) => (is.isSpreadAssignment(one) ? inside(one.expression) : is.isPropertyAssignment(one) ? inside(one.initializer, -1) : is.isShorthandPropertyAssignment(one) ? inside(one.name, -1) : [])))).flat();
    }
    if (is.isNewExpression(node)) return each([...(node.arguments ?? [])].slice(0, 1), 1);
    return is.isCallExpression(node) ? this.ofCall(node, deep, inside) : [];
  }

  private ofCall(node: Node, deep: number, inside: (one: Node, more?: number) => Promise<readonly Origin[]>): Promise<readonly Origin[]> | readonly Origin[] {
    if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression)) return [];
    const { expression: object, name } = node.expression;
    const first = node.arguments[0];
    if (first !== undefined && is.isIdentifier(object) && OF_HANDED.test(`${object.text}.${name.text}`)) return deep > 0 || /^(?:assign|freeze|seal)$/.test(name.text) ? inside(first) : [];
    if (TAKES_OUT.test(name.text)) return inside(object, 1);
    if (SAME.test(name.text)) return inside(object);
    return deep > 0 && COPIES.test(name.text) ? inside(object) : [];
  }

  /** A second name for an object comes from where the first does. A text or a number behind a name is no object to write into. */
  private async ofName(name: Node, deep: number, met: ReadonlySet<Node>): Promise<readonly Origin[]> {
    const { checker } = this.tree.project;
    const parts = await partsOf(await checker.getTypeAtLocation(name));
    if (parts.length > 0 && parts.every(({ flags }) => (flags & PRIMITIVE) !== 0)) return [];
    const declared = await this.declared(name);
    if (declared.variable === undefined || met.has(declared.variable)) return [declared];
    const { variable } = declared;
    const isPattern = is.isIdentifier(variable.name) ? 0 : 1;
    const loop = variable.parent?.parent;
    const given: (readonly [Node, number])[] = variable.initializer !== undefined ? [[variable.initializer, isPattern]] : loop !== undefined && is.isForOfStatement(loop) ? [[loop.expression, isPattern + 1]] : [];
    const symbol = await standsFor(this.tree.project, name);
    const later = symbol === undefined ? [] : ((await this.givenLater()).get(symbol.id) ?? []);
    const from = await Promise.all([...given, ...later].map(([value, more]) => this.of(value, deep + more, new Set([...met, variable]))));
    return [declared, ...from.flat()];
  }

  /** Where a name is declared. */
  async declared(name: Node): Promise<Origin & { readonly variable?: VariableDeclaration }> {
    if (name.kind === SyntaxKind.ThisKeyword) {
      const over = functionsOver(name)[0];
      return over !== undefined && is.isConstructorDeclaration(over) ? { why: null } : { why: "handed" };
    }
    const handle = (await standsFor(this.tree.project, name))?.declarations[0];
    if (handle === undefined || !this.tree.sources.some(({ file }) => file.path === handle.path)) return { why: "runtime" };
    const declared = await handle.resolve(this.tree.project);
    for (let up: Node | undefined = declared; up !== undefined; up = up.parent) {
      if (is.isImportDeclaration(up) || is.isImportEqualsDeclaration(up)) return { why: "elsewhere" };
      if (is.isParameterDeclaration(up)) return { why: "handed" };
      const over = functionsOver(up)[0];
      if (is.isVariableDeclaration(up)) return over === undefined ? { why: "top" } : { why: null, within: over, variable: up };
      if (is.isFunctionDeclaration(up) || is.isClassDeclaration(up)) return over === undefined ? { why: "top" } : { why: null, within: over };
    }
    return { why: "top" };
  }

  private async givenLater(): Promise<ReadonlyMap<number, readonly (readonly [Node, number])[]>> {
    if (this.later !== null) return this.later;
    const all = new Map<number, (readonly [Node, number])[]>();
    for (const node of nodesOf(this.source)) {
      const by = assignedBy(node);
      if (by?.value === undefined) continue;
      for (const target of targets(by.target)) {
        const symbol = is.isIdentifier(target) ? await standsFor(this.tree.project, target) : undefined;
        if (symbol !== undefined) all.set(symbol.id, [...(all.get(symbol.id) ?? []), [by.value, (by.isPart === true ? 1 : 0) + (target === by.target ? 0 : 1)]]);
      }
    }
    this.later = all;
    return all;
  }
}

// ---- the rule

/** Whether a place runs once the module has loaded: in a function, or in what a class does for each object it makes. */
function runsLater(node: Node): boolean {
  if (functionsOver(node).length > 0) return true;
  for (let up: Node | undefined = node; up !== undefined; up = up.parent) {
    if (is.isPropertyDeclaration(up)) return ![...(up.modifiers ?? [])].some((one) => one.kind === SyntaxKind.StaticKeyword);
  }
  return false;
}
/** Whether a value is a function, or an object or a list with one in it. */
async function holdsFunction({ project: { checker } }: Tree, type: Type): Promise<boolean> {
  for (const one of await partsOf(type)) {
    if ((await one.getCallSignatures()).length > 0) return true;
    const held = one.isTypeReference() ? await checker.getTypeArguments(one) : [];
    const members = one.isObjectType() ? (await one.getProperties()).filter(({ declarations }) => declarations.length > 0 && !declarations.some(({ path }) => isRuntimes(path))) : [];
    for (const inner of [...held, ...(await Promise.all(members.map((member) => checker.getTypeOfSymbol(member))))]) if ((await inner.getCallSignatures()).length > 0) return true;
  }
  return false;
}
/** A function by the place it is declared at. */
const placeOf = (node: Node): string => `${node.getSourceFile().path}:${node.pos}`;

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const found: string[] = [];
  /** The functions whose own values a function inside them changes: what such a one gives out has a memory. */
  const remembers = new Set<string>();
  for (const source of tree.program) {
    const origins = new Origins(tree, source);
    for (const write of await writesOf(tree, source)) {
      // While the module loads nobody has read its values yet.
      if (!runsLater(write.node)) continue;
      const from = "name" in write ? [await origins.declared(write.name)] : await origins.of(write.into);
      // A parameter is a name of the function's own; only what stands behind it is not.
      const why = from.map((one) => one.why).find((one) => one !== null && !("name" in write && one === "handed"));
      if (why !== undefined && why !== null) found.push(shown(source, write.node, WHY[why]));
      for (const { within } of from) if (within !== undefined && functionsOver(write.node)[0] !== within) for (const one of [within, ...functionsOver(within)]) remembers.add(placeOf(one));
    }
  }
  for (const source of tree.program) {
    for (const node of nodesOf(source)) {
      if (!is.isCallExpression(node) || runsLater(node)) continue;
      const called = await (await tree.project.checker.getResolvedSignature(node)).declaration?.resolve(tree.project);
      if (called !== undefined && remembers.has(placeOf(called)) && (await holdsFunction(tree, await tree.project.checker.getTypeAtLocation(node)))) found.push(shown(source, node, WHY.top));
    }
  }
  return found;
});
