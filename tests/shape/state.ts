// What no part keeps from one call to the next: a module assigns to no name at its top once it has loaded, and no function writes into
// an object it was handed, which is how two functions would pass values behind their results. What a member is that changes an object,
// and what a name stands for, the compiler says; where the object came from is followed by flow.ts, through the functions that give it
// back too. Of the runtime's own objects, a module keeps at its top only those a member of which is known here to change them or not.
import { type Node, type PropertyDeclaration, SyntaxKind, type VariableDeclaration } from "typescript/ast";
import * as is from "typescript/ast/is";
import type { Type } from "typescript/async";
import { assignedBy, Flow, type From, isAccess, runtimesName, targets } from "./flow.ts";
import { functionsOver, holds, isCalled, isOfRuntime, isPlainText, type Member, memberNamed, membersOf, nodesOf, over, partsOf, reading, shown, type Source, type Tree, wordOf } from "./program.ts";

// ---- what changes an object

/** The members of the runtime's that change the object they belong to, each after the name of its type. */
const CHANGES = [
  /^\w*Array\.(?:copyWithin|fill|pop|push|reverse|set|setFrom\w+|shift|sort|splice|unshift)$/,
  /^(?:Weak)?Map\.(?:clear|delete|getOrInsert|getOrInsertComputed|set)$/,
  /^(?:Weak)?Set\.(?:add|clear|delete)$/,
  /^(?:Date|DataView)\.set\w+$/,
  /^\w*(?:Iterator|Generator)\w*\.(?:next|return|throw)$/,
  /^AbortController\.abort$/,
  /^Buffer\.(?:write|swap)\w*$/,
  /^(?:URLSearchParams|\w*Headers|FormData)\.(?:append|delete|set|sort)$/,
];
/** Those that change the first thing they are handed. */
const OF_ARGUMENT = /^(?:ObjectConstructor\.(?:assign|defineProperty|defineProperties|freeze|preventExtensions|seal|setPrototypeOf)|Reflect\.(?:defineProperty|deleteProperty|preventExtensions|set|setPrototypeOf)|Atomics\.(?!load$)\w+)$/;
/** The runtime's objects a module may keep at its top: a change of one is found, or there is nothing in it to change. */
const KEPT = /^(?:(?:Readonly)?(?:Array|Map|Set)|RegExp|TextDecoder|Promise)$/;

// ---- the writes

/** A call of a function by way of its own members: the function, what it is called on, and what it is handed, each so `deep` in what stands there. */
interface Lent {
  readonly called: Node;
  readonly on: Node | undefined;
  readonly handed: readonly { readonly node: Node; readonly deep: number }[];
}
function lentBy(call: Node): Lent | null {
  if (!is.isCallExpression(call) || !is.isPropertyAccessExpression(call.expression)) return null;
  const [on, ...rest] = call.arguments;
  const isInList = call.expression.name.text === "apply";
  return { called: call.expression.expression, on, handed: rest.flatMap((node) => (!isInList ? [{ node, deep: 0 }] : is.isArrayLiteralExpression(node) ? [...node.elements].map((one) => ({ node: one, deep: 0 })) : [{ node, deep: 1 }])) };
}

/** A name that is given another value, or an object that is changed, so `deep` in what stands there. */
type Write = { readonly node: Node } & ({ readonly name: Node } | Into);
interface Into {
  readonly into: Node;
  readonly deep?: number;
}

/** The object a member that changes something changes, where it is named: its own, the first argument, or what a borrowed one is called on. */
async function changedBy(tree: Tree, { node, symbol }: Member): Promise<Into | null> {
  const name = (await runtimesName(tree, symbol)) ?? "";
  const own = CHANGES.some((one) => one.test(name));
  const ofArgument = OF_ARGUMENT.test(name);
  const holder = node.parent;
  // Told that more is to come, a decoder keeps what it could not finish.
  if (name === "TextDecoder.decode" && isAccess(holder) && is.isCallExpression(holder.parent) && holder.parent.arguments.length > 1) return { into: holder.expression };
  if (!own && !ofArgument) return null;
  // What is taken out of an object by a pattern is followed to it by the name it is given there, as every name is.
  const taken = is.isComputedPropertyName(holder) ? holder.parent : holder;
  if (!isAccess(taken)) return { into: is.isBindingElement(taken) ? (taken.name ?? node) : (targets(taken)[0]?.target ?? node) };
  const call = holder.parent;
  const lent = lentBy(call.parent);
  if (!ofArgument) return { into: lent?.on ?? taken.expression };
  const first = lent?.handed[0];
  return first !== undefined ? { into: first.node, deep: first.deep } : { into: (is.isCallExpression(call) ? call.arguments[0] : undefined) ?? node };
}

const placeOf = (one: Write): Node => ("name" in one ? one.name : one.into);

async function writesOf(tree: Tree, flow: Flow, source: Source): Promise<readonly Write[]> {
  const assigned = nodesOf(source).flatMap((node) => {
    const by = assignedBy(node);
    return by === null ? [] : targets(by.target).filter(({ target }) => !isPlaceOfAPattern(target)).map(({ target }): Write => (isAccess(target) ? { node, into: target.expression } : { node, name: target }));
  });
  const changed = await Promise.all((await membersOf(tree.project, source)).map(async (member): Promise<readonly Write[]> => {
    const into = await changedBy(tree, member);
    if (into !== null) return [{ node: member.node.parent, ...into }];
    const look = member.node.parent;
    return isAccess(look) && /^RegExp\.(?:exec|test)$/.test((await runtimesName(tree, member.symbol)) ?? "") && !isSetBefore(look) && (await keepsItsPlace(flow, look.expression)) ? [{ node: look.parent, into: look.expression }] : [];
  }));
  // A pattern's part with a value for where there is none is an assignment inside another: one write, met twice.
  return [...assigned.filter((one, i) => assigned.findIndex((other) => placeOf(other) === placeOf(one)) === i), ...changed.flat()];
}
/** Where a pattern goes on is no value that is kept for anyone: only a look with it reads it, and one that does not say first where it starts is found as that look. */
function isPlaceOfAPattern(target: Node): boolean {
  const member = memberNamed(target);
  return member !== undefined && wordOf(member) === "lastIndex";
}
/** Whether the function has said where the pattern starts before it looks with it, by a statement that is always met on the way. */
function isSetBefore(look: Node & { readonly expression: Node }): boolean {
  const word = look.expression.getText();
  const inside = over(look);
  return inside.slice(0, inside.indexOf(functionsOver(look)[0] ?? look) + 1).some((block) => is.isBlock(block) && block.statements.some((one) => one.end <= look.pos && is.isExpressionStatement(one)
    && targets(assignedBy(one.expression)?.target ?? one).some(({ target }) => isPlaceOfAPattern(target) && isAccess(target) && target.expression.getText() === word)));
}
/** Whether a pattern is made to go on from where it was, so that each look with it changes it. */
async function keepsItsPlace(flow: Flow, pattern: Node): Promise<boolean> {
  return (await flow.of(pattern)).some(({ node }) => {
    if (is.isRegularExpressionLiteral(node)) return /\/[a-z]*[gy][a-z]*$/.test(node.text);
    const flags = is.isNewExpression(node) || is.isCallExpression(node) ? node.arguments?.[1] : undefined;
    return flags !== undefined && !(isPlainText(flags) && !/[gy]/.test(flags.text));
  });
}

// ---- where an object came from

/** The one that says the most stands first. */
const WHY = {
  top: "a value kept at the module's top",
  elsewhere: "a write into another module's value",
  handed: "a write into an object that was handed over",
  runtime: "a write into an object of the runtime's",
} as const;
const ORDER = ["top", "elsewhere", "handed", "runtime"] as const satisfies readonly (keyof typeof WHY)[];

/**
 * The places an object may have come by: a place whose type neither is the object's nor holds one of it is none, be it the number it is
 * found by in a list or a table of words beside it. An object of the runtime's may hold anything. So may what gave out a function: that says
 * nothing of the object it changes.
 */
async function originsOf(tree: Tree, flow: Flow, { into, deep }: Into): Promise<readonly From[]> {
  const { checker } = tree.project;
  const written = await checker.getTypeAtLocation(into);
  const isAny = await isCalled(written);
  const isLike = async (one: Type): Promise<boolean> => isAny || one.isTypeParameter() || (await isCalled(one)) || (await checker.isTypeAssignableTo(one, written)) || checker.isTypeAssignableTo(written, one);
  const isOne = async (node: Node): Promise<boolean> => (await Promise.all((await partsOf(await checker.getTypeAtLocation(node))).map(isLike))).includes(true);
  const from = (await (deep === undefined || deep === 0 ? flow.ofOne(into, 0, isOne) : flow.of(into, deep))).filter(({ by }) => by === "name");
  const types = await checker.getTypeAtLocation(from.map(({ node }) => node));
  const may = await Promise.all(from.map(async ({ declared }, i) => {
    const type = types[i];
    return type === undefined || holds(tree.project, type, (one) => declared === undefined || isLike(one));
  }));
  return from.filter((_, i) => may[i]);
}

/** Why a function may not write into what came by a place, and null where the value is its own. What was made on the way is asked of nobody. */
function why(source: Source, { node, declared }: From): keyof typeof WHY | null {
  if (declared === undefined) return is.isMetaProperty(node) || is.isIdentifier(node) ? "runtime" : "handed";
  // In its constructor an object is not made yet, and belongs to whoever makes it.
  if (node.kind === SyntaxKind.ThisKeyword || node.kind === SyntaxKind.SuperKeyword || is.isYieldExpression(node)) return is.isConstructorDeclaration(declared) && functionsOver(node)[0] === declared ? null : "handed";
  if (is.isParameterDeclaration(declared) || is.isCatchClause(declared.parent)) return "handed";
  if (functionsOver(declared).length > 0) return null;
  return declared.getSourceFile() === source.file ? "top" : "elsewhere";
}

// ---- what is kept at the top

/** Whether a place runs once the module has loaded: in a function, or in what a class does for each object it makes. */
function runsLater(node: Node): boolean {
  if (functionsOver(node).length > 0) return true;
  const member = [node, ...over(node)].find(is.isPropertyDeclaration);
  return member !== undefined && ![...(member.modifiers ?? [])].some((one) => one.kind === SyntaxKind.StaticKeyword);
}
/** Whether an object is the runtime's and none a module may keep. A function is none by itself. */
const isHandle = ({ checker }: Tree["project"]) => async (type: Type): Promise<boolean> => {
  if (await isCalled(type)) return false;
  const symbol = await type.getSymbol();
  if (symbol === undefined || !isOfRuntime(symbol)) return false;
  if (!symbol.name.startsWith("__")) return !KEPT.test(symbol.name);
  // One without a name for its kind is a handle where the runtime gives it functions.
  const members = await Promise.all((await type.getProperties()).filter(isOfRuntime).map((one) => checker.getTypeOfSymbol(one)));
  return (await Promise.all(members.map(isCalled))).includes(true);
};
/** The values a module keeps once it has loaded: what its names stand for, and what its classes hold for all their objects. */
const keptBy = (source: Source): readonly (VariableDeclaration | PropertyDeclaration)[] => nodesOf(source).filter((node) => is.isVariableDeclaration(node) || is.isPropertyDeclaration(node)).filter((node) => !runsLater(node));

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { checker } = tree.project;
  const flow = Flow.over(tree);
  const found: string[] = [];
  /** The functions whose own values a function inside them changes: what such a one gives out has a memory. */
  const remembers = new Set<Node>();
  for (const source of tree.program) {
    for (const write of await writesOf(tree, flow, source)) {
      // While the module loads nobody has read its values yet.
      if (!runsLater(write.node)) continue;
      const from = "name" in write ? (await flow.of(write.name)).slice(0, 1) : await originsOf(tree, flow, write);
      // A parameter is a name of the function's own; only what stands behind it is not.
      const all = from.map((one) => why(source, one));
      const said = ORDER.find((one) => all.includes(one) && !("name" in write && one === "handed"));
      if (said !== undefined) found.push(shown(source, write.node, WHY[said]));
      const over = functionsOver(write.node);
      for (const { declared } of from) {
        const within = declared === undefined ? [] : functionsOver(declared);
        // Its own function changes it while it runs, and an inner one once more each time it is called.
        if (within[0] !== undefined && over[0] !== within[0] && over.includes(within[0])) for (const one of within) remembers.add(one);
      }
    }
    for (const kept of keptBy(source)) if (await holds(tree.project, await checker.getTypeAtLocation(kept.initializer ?? kept), isHandle(tree.project))) found.push(shown(source, kept, WHY.top));
  }

  // A call that gives out a function whose maker, or whoever that one calls for it, keeps its own values for it.
  const calls = (await Promise.all(tree.program.map(async (source) => {
    const all = nodesOf(source).filter((node) => is.isCallExpression(node) || is.isTaggedTemplateExpression(node));
    return Promise.all(all.map(async (node) => {
      const asked = is.isCallExpression(node) ? [node.expression, ...node.arguments] : [node.tag];
      return { source, node, by: (await Promise.all(asked.map((one) => flow.functionsBehind(one)))).flat() };
    }));
  }))).flat().filter(({ by }) => by.length > 0);
  for (let before = -1; before !== remembers.size; ) {
    before = remembers.size;
    for (const { node, by } of calls) if (by.some((one) => remembers.has(one))) for (const one of functionsOver(node)) remembers.add(one);
  }
  for (const { source, node, by } of calls) {
    if (!runsLater(node) && by.some((one) => remembers.has(one)) && (await holds(tree.project, await checker.getTypeAtLocation(node), isCalled))) found.push(shown(source, node, WHY.top));
  }
  return found;
});
