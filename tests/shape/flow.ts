// Where a value comes from: an expression is followed back through names, patterns, members, lists, copies, calls and what the called
// function gives back, to the places the value was made or handed in. A rule about values asks here, so that no second name, member
// or function between two places hides the one from the other. What cannot be followed is given as the name it goes by, never as new.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { type Symbol as Named, TypeFlags } from "typescript/async";
import { behind, functionsOver, getOr, handedOn, isCalled, isFunction, isOfRuntime, isRuntimes, memberNamed, nodesOf, once, partsOf, type Source, standsFor, type Tree, wordOf } from "./program.ts";

/** A place a value comes by. */
export interface From {
  readonly node: Node;
  /** How the place gives it: by a name that stands for it, or by making it. */
  readonly by: "name" | "made";
  /** Where the name is declared. The runtime's own are declared nowhere in the tree. */
  readonly declared?: Node;
}

const PLACES = new WeakMap<Node, From[]>();
/** One object for one place, so that a place met by a thousand ways stands once in what is found, and not a thousand times. */
function placed(node: Node, by: From["by"], declared?: Node): From {
  const all = getOr(PLACES, node, () => []);
  const known = all.find((one) => one.by === by && one.declared === declared);
  if (known !== undefined) return known;
  const made: From = { node, by, ...(declared === undefined ? {} : { declared }) };
  all.push(made);
  return made;
}

/** A value handed to a function, with what its own names were bound to and the way it was met on, for it is worked out where the call stands. `deep` says how far inside it the function's name for it looks. */
interface Handed {
  readonly node: Node;
  readonly bound: Bound;
  readonly met: Way;
  readonly deep: number;
}
/** What a name is given after it was declared. */
interface Later {
  readonly value: Node;
  readonly deep: number;
}
/** The values behind the parameters of the calls on the way here, and behind the `this` of each function called. */
type Bound = ReadonlyMap<Node, readonly Handed[]>;
const NONE: Bound = new Map();

/** Whether an expression may give the value that is asked for. */
type May = (node: Node) => Promise<boolean>;

/** The way one question goes: the places it stands within, and what has been answered on it already, for many ways lead to one place. */
class Way {
  private readonly on: ReadonlySet<Node>;
  private readonly asked: { readonly answers: Map<Bound, Map<Node, Map<number, readonly From[]>>>; readonly bounds: Map<Bound, Map<Node, Map<Node, Bound>>> };
  readonly may: May;
  constructor(may: May = () => Promise.resolve(true), on: ReadonlySet<Node> = new Set(), asked: Way["asked"] = { answers: new Map(), bounds: new Map() }) {
    this.may = may;
    this.on = on;
    this.asked = asked;
  }
  has(node: Node): boolean {
    return this.on.has(node);
  }
  within(node: Node): Way {
    return new Way(this.may, new Set([...this.on, node]), this.asked);
  }
  /** One answer for one place, asked so deep with the same names bound. */
  async once(node: Node, deep: number, bound: Bound, work: () => Promise<readonly From[]>): Promise<readonly From[]> {
    const byNode = getOr(this.asked.answers, bound, () => new Map<Node, Map<number, readonly From[]>>());
    const byDepth = getOr(byNode, node, () => new Map<number, readonly From[]>());
    const before = byDepth.get(deep);
    if (before !== undefined) return before;
    const found = [...new Set(await work())];
    byDepth.set(deep, found);
    return found;
  }
  /** What the names of a function are bound to by one call is the same however often the call is met. */
  bind(call: Node, called: Node, bound: Bound, work: () => Bound): Bound {
    return getOr(getOr(getOr(this.asked.bounds, bound, () => new Map<Node, Map<Node, Bound>>()), call, () => new Map<Node, Bound>()), called, work);
  }
}
/** What each of some places gives, one after the other, so that each finds what the ones before it were answered. */
async function gathered<T>(all: readonly T[], from: (one: T) => Promise<readonly From[]>): Promise<readonly From[]> {
  const found: From[] = [];
  for (const one of all) found.push(...(await from(one)));
  return found;
}

// ---- what the runtime's own functions give back

/** The types of the language that hold values of others: what such a member gives back may be what was put in. */
const HOLDS = /^(?:\w*Array|\w*Map|\w*Set|\w*Iterator\w*|\w*Generator|Promise\w*|Object|WeakRef|\w*Function)(?:Constructor)?\./;
/** Of these, the ones that make a new object each time with the same values in it, or a text of them. */
const NEW = /^(?:\w*Array\.(?:concat|entries|filter|flat|flatMap|join|keys|map|slice|toReversed|toSorted|toSpliced|values|with)|\w*ArrayConstructor\.\w+|ObjectConstructor\.(?:create|entries|fromEntries|getOwnProperty\w+|groupBy|keys|values)|\w*Map\.(?:entries|keys|values)|MapConstructor\.\w+|\w*Set\.(?:difference|entries|intersection|keys|symmetricDifference|union|values)|(?:\w*Iterator\w*|\w*Generator)\.(?!find$|reduce$)\w+|PromiseConstructor\.(?:all|allSettled))$/;
/** Of these, the ones that hand back a value from inside the object. */
const TAKES_OUT = /^(?:\w*Array\.(?:at|find|findLast|pop|shift)|\w*Map\.(?:get|getOrInsert|getOrInsertComputed)|\w*Iterator\w*\.find|WeakRef\.deref)$/;
/** Of these, the one that is handed where to look, and no value that is put in. */
const KEYED = /^\w*Map\.get$/;
/** Of these, the ones that give back only what the function they are handed gives. */
const MAPS = /\.(?:map|flatMap|from|fromAsync|then|reduce|reduceRight)$/;
/** Of these, the ones that go on from a value they are handed. */
const GATHERS = /\.reduce(?:Right)?$/;
/** Of these, the ones whose function gives a list of what is put into the new one. */
const FLATTENS = /\.flatMap$/;
/** The members that put a value into the object they belong to. */
const PUTS_IN = /^(?:add|fill|push|set|splice|unshift)$/;

/** A member's name after the name of its type, for the runtime's own members: `Array.push`. */
export async function runtimesName(tree: Tree, symbol: Named | undefined): Promise<string | null> {
  for (const one of (symbol?.declarations ?? []).filter(({ path }) => isRuntimes(path))) {
    for (let up = (await one.resolve(tree.project))?.parent; up !== undefined; up = up.parent) {
      if (is.isInterfaceDeclaration(up) || is.isModuleDeclaration(up)) return `${up.name?.text ?? ""}.${symbol?.name ?? ""}`;
    }
  }
  return null;
}

/** The runtime's function a call calls, by the same name. */
export async function runtimesCalled(tree: Tree, call: Node): Promise<string | null> {
  return is.isCallExpression(call) ? runtimesName(tree, await tree.project.checker.getSymbolAtLocation(memberNamed(call.expression) ?? call.expression)) : null;
}

export const isAccess = (node: Node): node is Node & { readonly expression: Node } => is.isPropertyAccessExpression(node) || is.isElementAccessExpression(node);

/** What a function gives back, by each way out of it: a generator gives a list of what it yields. */
function givenBack(called: Node): readonly Later[] {
  if (is.isArrowFunction(called) && !is.isBlock(called.body)) return [{ value: called.body, deep: 0 }];
  const found: Later[] = [];
  const visit = (node: Node): void => {
    if (is.isFunctionLikeDeclaration(node)) return;
    if (is.isReturnStatement(node) && node.expression !== undefined) found.push({ value: node.expression, deep: 0 });
    if (is.isYieldExpression(node) && node.expression !== undefined) found.push({ value: node.expression, deep: node.asteriskToken === undefined ? -1 : 0 });
    node.forEachChild(visit);
  };
  called.forEachChild(visit);
  return found;
}

/** What an assignment gives to its target, and how deep inside the value that is. */
export function assignedBy(node: Node): { readonly target: Node; readonly value?: Node; readonly deep: number } | null {
  // What is added to a text is a part of it from there on.
  if (is.isBinaryExpression(node) && is.isAssignmentOperator(node.operatorToken.kind)) return { target: node.left, value: node.right, deep: node.operatorToken.kind === SyntaxKind.PlusEqualsToken ? -1 : 0 };
  if ((is.isPrefixUnaryExpression(node) || is.isPostfixUnaryExpression(node)) && (node.operator === SyntaxKind.PlusPlusToken || node.operator === SyntaxKind.MinusMinusToken)) return { target: node.operand, deep: 0 };
  if (is.isDeleteExpression(node)) return { target: node.expression, deep: 0 };
  if (is.isForOfStatement(node) && !is.isVariableDeclarationList(node.initializer)) return { target: node.initializer, value: node.expression, deep: 1 };
  if (is.isForInStatement(node) && !is.isVariableDeclarationList(node.initializer)) return { target: node.initializer, deep: 0 };
  return null;
}
/** Each place the target of an assignment holds, itself or every one of a pattern, and how deep in the pattern it stands. */
export function targets(node: Node, deep = 0): readonly { readonly target: Node; readonly deep: number; readonly otherwise?: Node }[] {
  if (is.isParenthesizedExpression(node) || is.isSpreadElement(node) || is.isSpreadAssignment(node)) return targets(node.expression, deep);
  if (is.isArrayLiteralExpression(node)) return [...node.elements].flatMap((one) => targets(one, deep + 1));
  if (is.isObjectLiteralExpression(node)) return [...node.properties].flatMap((one) => targets(one, deep + 1));
  if (is.isPropertyAssignment(node)) return targets(node.initializer, deep);
  if (is.isShorthandPropertyAssignment(node)) return [{ target: node.name, deep, ...(node.objectAssignmentInitializer === undefined ? {} : { otherwise: node.objectAssignmentInitializer }) }];
  // A pattern's part with a value for where there is none is an assignment itself, and is met as one.
  return is.isBinaryExpression(node) ? targets(node.left, deep) : [{ target: node, deep }];
}

/** What the files give the members of their objects, by the member's name, and under null where that is worked out. */
function membersGiven(sources: readonly Source[]): ReadonlyMap<string | null, readonly Node[]> {
  const all = new Map<string | null, Node[]>();
  const give = (name: string | null, value: Node): void => void getOr(all, name, () => []).push(value);
  for (const node of sources.flatMap(nodesOf)) {
    if (is.isPropertyAssignment(node) || is.isShorthandPropertyAssignment(node) || is.isMethodDeclaration(node)) {
      give(is.isIdentifier(node.name) ? node.name.text : wordOf(node.name), is.isPropertyAssignment(node) ? node.initializer : node.name);
    }
    const by = assignedBy(node);
    for (const { target } of by === null ? [] : targets(by.target)) if (isAccess(target)) give(wordOf(memberNamed(target) ?? target), target);
  }
  return all;
}

const FLOWS = new WeakMap<Tree, Flow>();

export class Flow {
  readonly tree: Tree;
  private readonly sources: readonly Source[];
  private readonly later = once(() => this.givenLater());
  /** What each function that stands inside another is called with, by its parameters. */
  private readonly inner = new Map<Node, () => Promise<ReadonlyMap<Node, readonly Later[]> | null>>();
  private readonly callable = new Map<Node, Promise<boolean>>();
  /** Whether the tree gives some object a function under a name. */
  private readonly ours = new Map<string, Promise<boolean>>();
  private members: ReadonlyMap<string | null, readonly Node[]> | undefined;
  /** The files are those whose values are followed: what another puts into a value of theirs is not seen. */
  constructor(tree: Tree, sources = tree.program) {
    this.tree = tree;
    this.sources = sources;
  }

  /** The values of a tree's program, which every rule that follows them follows in one. */
  static over(tree: Tree): Flow {
    return getOr(FLOWS, tree, () => new Flow(tree));
  }

  /** The places an expression's value comes by. `deep` says how far inside what stands here the value is: a member of it is one deep. */
  of(node: Node, deep = 0, bound: Bound = NONE, met = new Way()): Promise<readonly From[]> {
    return met.once(node, deep, bound, () => this.worked(node, deep, bound, met));
  }
  /** The same for a value only some expressions may give: of an object that is written here, the other members are not followed. */
  ofOne(node: Node, deep: number, may: May): Promise<readonly From[]> {
    return this.of(node, deep, NONE, new Way(may));
  }
  private async worked(node: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    const inside = (one: Node, more = 0): Promise<readonly From[]> => this.of(one, Math.max(deep + more, 0), bound, met);
    const each = (all: readonly Node[], more = 0): Promise<readonly From[]> => gathered(all, (one) => inside(one, more));
    const made: readonly From[] = [placed(node, "made")];
    const handsOn = handedOn(node);
    if (handsOn !== null) return each(handsOn);
    if (is.isAwaitExpression(node)) return inside(node.expression);
    if (is.isSpreadElement(node)) return inside(node.expression, 1);
    if (isAccess(node)) return [...(await this.ofMember(node, deep, bound, met)), ...(await inside(node.expression, 1))];
    if (is.isIdentifier(node)) return this.ofName(node, deep, bound, met);
    if (is.isMetaProperty(node)) return [placed(node, "name")];
    if (node.kind === SyntaxKind.ThisKeyword || node.kind === SyntaxKind.SuperKeyword) return this.ofThis(node, deep, bound, met);
    // What a generator is given back is whatever its caller hands to it.
    if (is.isYieldExpression(node)) return functionsOver(node).slice(0, 1).map((declared) => placed(node, "name", declared));
    if (is.isCallExpression(node) || is.isTaggedTemplateExpression(node)) return this.ofCall(node, deep, bound, met);
    // What is made here is new, and what it is made of is not.
    if (deep === 0) return is.isNewExpression(node) ? [...made, ...(await this.ofPromise(node, bound, met))] : made;
    if (is.isArrayLiteralExpression(node)) return each([...node.elements], -1);
    if (is.isObjectLiteralExpression(node)) {
      return gathered([...node.properties], async (one) => {
        if (is.isSpreadAssignment(one)) return inside(one.expression);
        const value = is.isPropertyAssignment(one) ? one.initializer : is.isShorthandPropertyAssignment(one) ? one.name : undefined;
        if (value === undefined) return [placed(one, "made")];
        return deep > 1 || (await met.may(value)) ? inside(value, -1) : [];
      });
    }
    if (is.isNewExpression(node)) {
      const type = await (await this.tree.project.checker.getTypeAtLocation(node)).getSymbol();
      const isOwn = type !== undefined && !isOfRuntime(type);
      return isOwn ? each([...(node.arguments ?? [])], -1) : [...(await each([...(node.arguments ?? [])], 1)), ...(await this.ofPromise(node, bound, met))];
    }
    return made;
  }

  /** What a promise that is made here is settled with: what its function hands to either of the two it is given. */
  private async ofPromise(node: Node, bound: Bound, met: Way): Promise<readonly From[]> {
    const handed = is.isNewExpression(node) ? node.arguments?.[0] : undefined;
    if (handed === undefined) return [];
    const found: Node[] = [];
    for (const settles of await this.functionsBehind(handed, bound, met)) {
      const names = parametersOf(settles).flatMap((one) => (is.isParameterDeclaration(one) && is.isIdentifier(one.name) ? [one.name.text] : []));
      const visit = (one: Node): void => {
        if (is.isCallExpression(one) && is.isIdentifier(one.expression) && names.includes(one.expression.text)) found.push(...one.arguments);
        one.forEachChild(visit);
      };
      visit(settles);
    }
    return gathered(found, (one) => this.of(one, 0, bound, met));
  }

  /** What stands behind a member of an object of the program's own: what it is declared with, what it is given later, and what a getter gives back. */
  private async ofMember(node: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    if (met.has(node)) return [];
    const symbol = await this.tree.project.checker.getSymbolAtLocation(memberNamed(node) ?? node);
    const real = symbol === undefined ? undefined : await behind(this.tree.project, symbol);
    if (real === undefined || real.declarations.every(({ path }) => isRuntimes(path))) return [];
    const beyond = met.within(node);
    const found: From[] = [];
    for (const handle of real.declarations) {
      const one = await handle.resolve(this.tree.project);
      if (one === undefined) continue;
      if (is.isGetAccessorDeclaration(one) && isFunction(one)) found.push(...(await this.ofBody(one, deep, bound, beyond)));
      else if ((is.isPropertyDeclaration(one) || is.isVariableDeclaration(one)) && one.initializer !== undefined) found.push(...(await this.of(one.initializer, deep, bound, beyond)));
      else if (is.isShorthandPropertyAssignment(one)) found.push(...(await this.of(one.name, deep, bound, beyond)));
      else if (isFunction(one)) found.push(placed(one, "made"));
    }
    // What an object was made with is told by where it was made, and not by the name its maker had for it.
    const isMakers = ({ declared }: From): boolean => declared !== undefined && is.isConstructorDeclaration(declared.parent) && !functionsOver(node).includes(declared.parent);
    return [...found, ...(await this.ofLater(real, deep, bound, beyond))].filter((one) => !isMakers(one));
  }

  /** What is put into a list, or added to a text, after it was made, by any name it goes by. */
  async addedTo(from: readonly From[]): Promise<readonly Node[]> {
    const later = await this.later();
    const symbols = await Promise.all(from.filter(({ by }) => by === "name").map(({ node }) => standsFor(this.tree.project, node)));
    const real = await Promise.all(symbols.flatMap((one) => (one === undefined ? [] : [behind(this.tree.project, one)])));
    return [...new Set(real.flatMap(({ id }) => later.get(id) ?? []).filter(({ deep }) => deep < 0).map(({ value }) => value))];
  }

  private async ofLater(symbol: Named, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    return gathered(((await this.later()).get(symbol.id) ?? []).filter((one) => deep + one.deep >= 0), (one) => this.of(one.value, deep + one.deep, bound, met));
  }

  /** A name stands for what it was given, where it is declared and later, and it is a place by itself: whoever declared it may hold the value too. */
  private async ofName(name: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    const symbol = await standsFor(this.tree.project, name);
    const real = symbol === undefined ? undefined : await behind(this.tree.project, symbol);
    const handle = real?.valueDeclaration ?? real?.declarations[0];
    const declared = handle === undefined || isRuntimes(handle.path) ? undefined : await handle.resolve(this.tree.project);
    if (real === undefined || declared === undefined) return [placed(name, "name")];
    // Whoever asks is on the way from this name, and has it already.
    if (met.has(declared)) return [];
    const beyond = met.within(declared);
    // Of more forms of one function, one has the body.
    const bodies = await Promise.all(real.declarations.map((one) => one.resolve(this.tree.project)));
    const body = bodies.find(isFunction);
    if (body !== undefined) return [placed(name, "name", body)];
    // How deep in the patterns the name stands, and what each of them gives where there is nothing.
    let up: Node = declared;
    let depth = deep;
    const found: From[] = [];
    while (is.isBindingElement(up)) {
      if (up.initializer !== undefined) found.push(...(await this.of(up.initializer, depth, bound, beyond)));
      // What is left over of a list or an object stands in a new one.
      if (up.dotDotDotToken !== undefined && depth === 0) return [placed(name, "name", declared), ...found, placed(up, "made"), ...(await this.ofLater(real, deep, bound, beyond))];
      depth += up.dotDotDotToken === undefined ? 1 : 0;
      up = up.parent.parent;
    }
    const given = bound.get(up) ?? (await this.calledWith(up.parent))?.get(up)?.map((one): Handed => ({ node: one.value, bound, met: beyond, deep: one.deep }));
    if (is.isParameterDeclaration(up) && given !== undefined) {
      if (given.length === 0 && up.initializer !== undefined) found.push(...(await this.of(up.initializer, depth, bound, beyond)));
      for (const one of given) found.push(...(await this.of(one.node, Math.max(depth + one.deep, 0), one.bound, one.met)));
      return [...found, ...(await this.ofLater(real, deep, bound, beyond))];
    }
    if (is.isVariableDeclaration(up)) {
      const loop = up.parent.parent;
      if (up.initializer !== undefined) found.push(...(await this.of(up.initializer, depth, bound, beyond)));
      else if (is.isForOfStatement(loop)) found.push(...(await this.of(loop.expression, depth + 1, bound, beyond)));
    }
    return [placed(name, "name", up), ...found, ...(await this.ofLater(real, deep, bound, beyond))];
  }

  /** What the calls of a function hand to its parameters, where every one of them is known: it stands inside another function, and is called there and handed to nobody else. */
  private calledWith(called: Node): Promise<ReadonlyMap<Node, readonly Later[]> | null> {
    return !isFunction(called) || functionsOver(called).length === 0 ? Promise.resolve(null) : getOr(this.inner, called, () => once(() => this.callsOf(called)))();
  }
  private async callsOf(called: Node): Promise<ReadonlyMap<Node, readonly Later[]> | null> {
    const { parent } = called;
    if (is.isCallExpression(parent)) {
      const name = await runtimesCalled(this.tree, parent);
      if (name === null || !isAccess(parent.expression)) return null;
      const all = [{ value: parent.expression.expression, deep: name.startsWith("Promise") ? 0 : 1 }, ...parent.arguments.map((value) => ({ value, deep: 0 }))];
      return new Map(parametersOf(called).map((one) => [one, all]));
    }
    const name = is.isFunctionDeclaration(called) ? called.name : is.isVariableDeclaration(parent) && is.isIdentifier(parent.name) ? parent.name : undefined;
    const symbol = name === undefined ? undefined : await standsFor(this.tree.project, name);
    const source = this.sources.find(({ file }) => file === called.getSourceFile());
    if (name === undefined || symbol === undefined || source === undefined) return null;
    const found = new Map<Node, readonly Later[]>(parametersOf(called).map((one) => [one, []]));
    for (const use of nodesOf(source).filter((one) => is.isIdentifier(one) && one.text === name.text && one !== name)) {
      if ((await standsFor(this.tree.project, use))?.id !== symbol.id) continue;
      if (!is.isCallExpression(use.parent) || use.parent.expression !== use) return null;
      for (const [one, given] of handedTo(called, use.parent.arguments.map((value) => ({ value, deep: 0 })))) found.set(one, [...(found.get(one) ?? []), ...given]);
    }
    return found;
  }

  private async ofThis(node: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    // An arrow has no `this` of its own.
    const over = functionsOver(node).find((one) => !is.isArrowFunction(one));
    const given = over === undefined ? undefined : bound.get(over);
    if (given === undefined) return [placed(node, "name", over)];
    return gathered(given, (one) => this.of(one.node, deep + one.deep, one.bound, one.met));
  }

  /** The functions of the tree an expression may stand for. By its type most are none, and following those is most of the work there would be. */
  async functionsBehind(node: Node, bound: Bound = NONE, met = new Way()): Promise<readonly Node[]> {
    if (!(await this.isCallable(node)) || (await this.isRuntimesOwn(node))) return [];
    return [...new Set((await this.of(node, 0, bound, met)).flatMap((one) => [one.node, one.declared]).filter(isFunction))];
  }

  /** Whether an expression names a member of the runtime's that no function of the tree was ever given as: `all.values`. A function's own member, as `call`, stands for that function. */
  private async isRuntimesOwn(node: Node): Promise<boolean> {
    if (!is.isPropertyAccessExpression(node) || (await this.isCallable(node.expression))) return false;
    const symbol = await this.tree.project.checker.getSymbolAtLocation(node.name);
    if (symbol === undefined || symbol.declarations.length === 0 || !symbol.declarations.every(({ path }) => isRuntimes(path))) return false;
    return !(await getOr(this.ours, node.name.text, () => this.isGivenOne(node.name.text)));
  }

  /** Whether the tree gives some object a function under this name, or under one that is worked out. Nothing but a function, or what has no type, may stand for a function of the runtime's. */
  private async isGivenOne(name: string): Promise<boolean> {
    this.members ??= membersGiven(this.sources);
    const given = [...(this.members.get(name) ?? []), ...(this.members.get(null) ?? [])];
    const types = await Promise.all(given.map(async (one) => partsOf(await this.tree.project.checker.getTypeAtLocation(one))));
    return (await Promise.all(types.flat().map(async (one) => (one.flags & TypeFlags.Any) !== 0 || one.isTypeParameter() || (await isCalled(one))))).includes(true);
  }

  private isCallable(node: Node): Promise<boolean> {
    return getOr(this.callable, node, () => this.mayBeCalled(node));
  }

  private async mayBeCalled(node: Node): Promise<boolean> {
    const parts = await partsOf(await this.tree.project.checker.getTypeAtLocation(node));
    return (await Promise.all(parts.map(async (one) => (one.flags & (TypeFlags.Any | TypeFlags.Unknown | TypeFlags.NonPrimitive)) !== 0 || one.isTypeParameter() || (await isCalled(one)) || ((await one.getProperties()).length === 0 && one.isObjectType()) || (await one.getSymbol())?.name === "Function"))).includes(true);
  }

  /** What a called function of the tree gives back. */
  private async ofBody(called: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    return gathered(givenBack(called), (one) => this.of(one.value, Math.max(deep + one.deep, 0), bound, met));
  }

  private async ofCall(node: Node, deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    if (!is.isCallExpression(node) && !is.isTaggedTemplateExpression(node)) return [];
    if (met.has(node)) return [];
    const beyond = met.within(node);
    const callee = is.isCallExpression(node) ? node.expression : node.tag;
    const args = is.isCallExpression(node) ? [...node.arguments] : [];
    const signature = await this.tree.project.checker.getResolvedSignature(node);
    const handle = signature.declaration;
    const isRuntimesOwn = handle !== undefined && isRuntimes(handle.path);
    const hand = (one: Node, more = 0): Handed => ({ node: one, bound, met: beyond, deep: more });
    const self = isAccess(callee) ? [hand(callee.expression)] : [];
    if (!isRuntimesOwn) return this.ofOwn(node, callee, args.map((value) => ({ value, deep: 0 })), self, deep, bound, beyond);

    const name = (await runtimesCalled(this.tree, node)) ?? "";
    if (!HOLDS.test(name) || (deep === 0 && NEW.test(name))) return [placed(node, "made")];
    const more = deep + (TAKES_OUT.test(name) ? 1 : 0);
    const handed: { readonly one: Node; readonly functions: readonly Node[] }[] = [];
    for (const one of args) handed.push({ one, functions: await this.functionsBehind(one, bound, beyond) });
    const values = handed.filter(({ functions }) => functions.length === 0).map(({ one }) => one);
    // A function of the language that stands beside what it works on, as `Object.values` does, holds nothing itself.
    const object = isAccess(callee) && !/Constructor\./.test(name) ? [callee.expression] : [];
    const held = [...object, ...(KEYED.test(name) ? [] : values)];
    const functions = handed.flatMap((one) => one.functions);
    // What such a function is called with is out of the object, or is what was given to begin with.
    const isWaiting = name.startsWith("Promise");
    const given = [...object, ...values].map((one) => hand(one, isWaiting ? 0 : 1));
    return [
      ...(functions.length === 0 || !MAPS.test(name) ? await gathered(held, (one) => this.of(one, more, bound, beyond)) : GATHERS.test(name) ? await gathered(values, (one) => this.of(one, deep, bound, beyond)) : []),
      ...(await gathered(functions, (one) => {
        const within = beyond.bind(node, one, bound, () => new Map([...bound, ...parametersOf(one).map((each): [Node, readonly Handed[]] => [each, given])]));
        return this.ofBody(one, isWaiting || GATHERS.test(name) || FLATTENS.test(name) ? deep : Math.max(deep - 1, 0), within, beyond);
      })),
    ];
  }

  /** What a call of one of the tree's own functions gives back. Where the function cannot be found, its result is part of what it is known by. */
  private async ofOwn(node: Node, callee: Node, args: readonly Later[], self: readonly Handed[], deep: number, bound: Bound, met: Way): Promise<readonly From[]> {
    const functions = await this.functionsBehind(callee, bound, met);
    if (functions.length === 0) return this.of(callee, deep, bound, met);
    // What is handed to a function inside another is told by all its calls together, or each way through them would be one to follow.
    return gathered(functions, async (called) => this.ofBody(called, deep, (await this.calledWith(called)) !== null ? bound : met.bind(node, called, bound, () => {
      const given = new Map(bound);
      given.set(called, self);
      for (const [one, all] of handedTo(called, args)) given.set(one, all.map(({ value, deep: more }) => ({ node: value, bound, met, deep: more })));
      return given;
    }), met));
  }

  /** What every name and every member of the program is given after it was declared, and what is put into it. */
  private async givenLater(): Promise<ReadonlyMap<number, readonly Later[]>> {
    const puts: { readonly to: Node; readonly value: Node; readonly deep: number }[] = [];
    for (const source of this.sources) {
      for (const node of nodesOf(source)) {
        const by = assignedBy(node);
        const value = by?.value;
        if (by !== null && value !== undefined) {
          for (const { target, deep, otherwise } of targets(by.target)) {
            puts.push({ to: target, value, deep: by.deep + deep });
            if (otherwise !== undefined) puts.push({ to: target, value: otherwise, deep: 0 });
            if (isAccess(target)) puts.push({ to: target.expression, value, deep: by.deep + deep - 1 });
          }
        }
        if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression)) continue;
        const { expression: object, name } = node.expression;
        // The key of a map is met where the map is gone through, one deeper than a value that is looked up.
        const keys = name.text === "set" ? 1 : 0;
        if (PUTS_IN.test(name.text)) node.arguments.forEach((one, at) => puts.push({ to: object, value: one, deep: at < keys ? -2 : -1 }));
        const [first, ...rest] = node.arguments;
        if (name.text === "assign" && first !== undefined) for (const one of rest) puts.push({ to: first, value: one, deep: 0 });
      }
    }
    const named = puts.flatMap((one) => (is.isIdentifier(one.to) ? [{ ...one, word: one.to }] : is.isPropertyAccessExpression(one.to) ? [{ ...one, word: one.to.name }] : []));
    const symbols = await Promise.all(named.map(async ({ word }) => {
      const symbol = await standsFor(this.tree.project, word);
      return symbol === undefined ? undefined : behind(this.tree.project, symbol);
    }));
    const all = new Map<number, Later[]>();
    named.forEach(({ value, deep }, i) => {
      const symbol = symbols[i];
      if (symbol !== undefined && !symbol.declarations.every(({ path }) => isRuntimes(path))) all.set(symbol.id, [...(all.get(symbol.id) ?? []), { value, deep }]);
    });
    return all;
  }
}

/** What a call hands to each parameter of the function it calls. */
export function handedTo(called: Node, args: readonly Later[]): ReadonlyMap<Node, readonly Later[]> {
  return new Map(parametersOf(called).map((one, i) => {
    const spread = args.slice(0, i + 1).find(({ value }) => is.isSpreadElement(value));
    if (is.isParameterDeclaration(one) && one.dotDotDotToken !== undefined) return [one, args.slice(i).map((each) => ({ ...each, deep: each.deep - 1 }))];
    return [one, spread === undefined ? args.slice(i, i + 1) : [spread]];
  }));
}
const parametersOf = (called: Node): readonly Node[] => (is.isFunctionLikeDeclaration(called) ? [...called.parameters] : []);

