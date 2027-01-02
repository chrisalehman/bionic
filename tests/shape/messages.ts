// Words are made in one place, as an answer leaves the program. What a rule says is its name and its facts; no part that decides puts
// a sentence together; only the messages folder makes a wording; and nothing learns what happened from a wording's words. What a tool
// gives a program to read is no wording but a value of a format, which nothing but the formats can write: formats.ts holds that.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { type Signature, SymbolFlags, type Type, TypeFlags } from "typescript/async";
import { Flow, type From, handedTo, runtimesCalled } from "./flow.ts";
import { fileAt, getOr, handedOn, holds, isAmbient, isCalled, isFunction, isList, isPlainText, isValue, keyOf, memberNamed, nodesOf, once, overInStatement, ownMembers, partsOf, PROGRAM, reading, RULES, shown, type Source, standsIn, takenFrom, type Tree, typeGiven, wordOf } from "./program.ts";
import { isPlus, JOINS, textsOf } from "./texts.ts";

const MESSAGES = ["messages/"];
const WORDING = `${PROGRAM}messages/wording.ts`;
const DECIDES = ["core/", "formats/", "domain/", "operations/"];

/** What writes an answer in the harness's own fields, so it may take a wording for the text it is. */
const ADAPTER = ["claude-code/"];
/** What carries a text out of the program or into a file, and knows no message: it may be handed a wording as text. */
const CARRIES = ["formats/", "system/"];

const MADE = "a wording is made outside the messages folder";
const READ = "a wording's words are read";

/** What a rule says and what a message is, whole: a member more could hold words. */
const SAID: Readonly<Record<string, readonly string[]>> = { Said: ["rule", "says", "facts"], Message: ["message", "facts"] };

// ---- a sentence, which is a sentence by its words alone: no type tells it from another text, so the words are what is read

/**
 * Four words in a row are a sentence or a good part of one. A name, a command and a mark of a document are shorter, and words with a comma after each are a list.
 * texts.ts writes `value` for a value it finds no words of, so four of those in a row say nothing: one word of the file's own among the four has to stand there.
 */
const SENTENCE = /(?!\w*(?<=\bvalue)(?:,? value){3}\b)(?![A-Za-z][a-z'’]*(?:, [A-Za-z][a-z'’]*){3})[A-Za-z][a-z'’]*(?:,? [A-Za-z][a-z'’]*){3}/;
const IS_THE_SAME = new Set([SyntaxKind.EqualsEqualsEqualsToken, SyntaxKind.ExclamationEqualsEqualsToken]);
/**
 * A sentence that is no wording: what a rule decides, be the rule made here or by a function that makes it of this, which the printed
 * list of rules shows; the words of a fault of the program, which is thrown; and a line with values in it that is only held beside what
 * a document says. One with no value in it, held beside a text, is a sentence another part has said, and nothing may learn from that.
 */
async function isSaidToNobody(tree: Tree, node: Node): Promise<boolean> {
  const { checker } = tree.project;
  let at = node;
  while (is.isParenthesizedExpression(at.parent)) at = at.parent;
  if (!isPlainText(node) && is.isBinaryExpression(at.parent) && IS_THE_SAME.has(at.parent.operatorToken.kind)) return true;
  for (const up of overInStatement(node)) {
    if (is.isThrowStatement(up.parent)) {
      const error = await checker.resolveName("Error", SymbolFlags.Type);
      return error !== undefined && checker.isTypeAssignableTo(await checker.getTypeAtLocation(up), await checker.getDeclaredTypeOfSymbol(error));
    }
    if (is.isPropertyAssignment(up) && wordOf(up.name) === "decides" && is.isCallExpression(up.parent.parent)) {
      const made = await (await checker.getResolvedSignature(up.parent.parent)).getReturnType();
      return (await made.getProperty("decides"))?.declarations.some(({ path }) => path === keyOf(tree, RULES)) === true;
    }
  }
  return false;
}

// ---- a wording

const COMPARES = new Set([
  SyntaxKind.EqualsEqualsEqualsToken, SyntaxKind.ExclamationEqualsEqualsToken, SyntaxKind.EqualsEqualsToken, SyntaxKind.ExclamationEqualsToken,
  SyntaxKind.LessThanToken, SyntaxKind.LessThanEqualsToken, SyntaxKind.GreaterThanToken, SyntaxKind.GreaterThanEqualsToken, SyntaxKind.PlusToken, SyntaxKind.PlusEqualsToken, SyntaxKind.InKeyword,
]);
/** The members of a list that look at the words of what it holds, to make one text of them or to put them in an order. Those that look for one of them are handed it. */
const OF_A_LIST = /^(?:join|sort|toLocaleString|toSorted|toString)$/;
/** What the runtime is handed a value for to keep it, and not to look at it. */
const KEEPS = /^(?:\w*Array\.(?:concat|fill|push|splice|unshift|with)|String\.concat|ArrayConstructor\.\w+|PromiseConstructor\.\w+)$/;

/** A type a text may have that is put together: one that is a word and no other is not. */
const ANY_TEXT = TypeFlags.String | TypeFlags.TemplateLiteral;

/** A type that is given, and the one that is asked for where it is given. */
type Pair = readonly [given: Type, asked: Type];

/** What the messages are to the rule: what a wording is, and where each value in the program comes from. */
class Wordings {
  private readonly tree: Tree;
  private readonly wording: Type;
  private readonly flow: Flow;
  /** The types that are a wording: its own, and the name of any type by which a function that is handed one knows it. */
  private readonly forms: Set<number>;
  /** Which types hold a wording. The same few stand at most places, and an answer holds for as long as no form is added. */
  private held: { readonly at: number; readonly answers: Map<number, Promise<boolean>> } = { at: 0, answers: new Map() };
  /** The pairs of types of which the second asks for no text where the first gives a wording, as they are found once every form is known. */
  private readonly strict = new Set<string>();
  /** The last question of two types that was asked. */
  private asked: Promise<boolean> = Promise.resolve(false);
  /** What each parameter of the adapter's functions is called with. */
  private readonly givenTo = once(() => this.calledWith());
  constructor(flow: Flow, wording: Type) {
    this.tree = flow.tree;
    this.wording = wording;
    this.flow = flow;
    this.forms = new Set([wording.id]);
  }

  private get checker(): Tree["project"]["checker"] {
    return this.tree.project.checker;
  }
  /** Whether a type is a wording, or holds one. */
  private has(type: Type): Promise<boolean> {
    if (this.held.at !== this.forms.size) this.held = { at: this.forms.size, answers: new Map() };
    return getOr(this.held.answers, type.id, () => holds(this.tree.project, type, (one) => this.forms.has(one.id)));
  }
  /** The same of the wording's own type alone, which is what something has to name to say that it gives one. */
  private names(type: Type | undefined): Promise<boolean> {
    return type === undefined ? Promise.resolve(false) : holds(this.tree.project, type, (one) => one.id === this.wording.id);
  }
  /** What a type is of wordings: one, or none, or a list of them. */
  private async kindOf(type: Type): Promise<"one" | "list" | null> {
    const parts = await partsOf(type);
    if (parts.some((one) => this.forms.has(one.id))) return "one";
    for (const one of parts) if ((await this.has(one)) && (await isList(this.tree.project, one))) return "list";
    return null;
  }

  /** Where a function of the program that is called is declared, with its types as they are written there. Null where it is none of the program's. */
  private async writtenAs({ declaration }: Signature): Promise<{ readonly declared: Node; readonly own: Signature } | null> {
    const declared = fileAt(this.tree, declaration?.path) === undefined ? undefined : await declaration?.resolve(this.tree.project);
    return declared === undefined ? null : { declared, own: await this.checker.getSignatureFromDeclaration(declared) };
  }

  // ---- who makes one

  /** Where a file outside the folder makes a wording: with what makes one, or by vouching that a text is one. */
  async madeBy(source: Source): Promise<readonly Node[]> {
    const vouched = await Promise.all(nodesOf(source).map(async (node) => ((await this.isVouched(node)) ? [node] : [])));
    return [...(await takenFrom(this.tree.project, source, keyOf(this.tree, WORDING))).map((node) => node.parent), ...vouched.flat()];
  }
  private async isVouched(node: Node): Promise<boolean> {
    if (is.isTypePredicateNode(node)) return node.type !== undefined && this.names(await this.checker.getTypeFromTypeNode(node.type));
    // What only says what it gives: the compiler lets its one body give any text, and asks for no body where there is none.
    if ((is.isFunctionDeclaration(node) || is.isMethodDeclaration(node)) && node.body === undefined) return node.type !== undefined && this.names(await this.checker.getTypeFromTypeNode(node.type));
    if (is.isVariableStatement(node)) return isAmbient(node) && this.names(await this.checker.getTypeAtLocation(node.declarationList.declarations[0] ?? node));
    // A function of every type is told here that its type is a wording.
    if (is.isExpressionWithTypeArguments(node)) return !is.isHeritageClause(node.parent) && (await Promise.all([...(node.typeArguments ?? [])].map(async (one) => this.names(await this.checker.getTypeFromTypeNode(one))))).includes(true);
    return is.isCallExpression(node) && this.isToldToGiveOne(node);
  }
  /** Whether a function that gives any type it is asked for is asked for a wording that nobody handed it. */
  private async isToldToGiveOne(node: Node): Promise<boolean> {
    if (!is.isCallExpression(node)) return false;
    const asked = await this.checker.getResolvedSignature(node);
    const called = await this.writtenAs(asked);
    if (called === null) return false;
    const { declared, own } = called;
    const given = async (one: Signature): Promise<readonly [vouched: boolean, returned: boolean]> => [await this.names((await this.checker.getTypePredicateOfSignature(one))?.type), await this.names(await one.getReturnType())];
    const [[vouches, gives], [ownVouches, ownGives]] = await Promise.all([given(asked), given(own)]);
    if (vouches && !ownVouches) return true;
    if (!gives || ownGives) return false;
    // Of a function that is written with its body, the compiler sees to it that what it gives was handed to it.
    if (isFunction(declared)) return false;
    const isBare = is.isFunctionDeclaration(declared) || is.isMethodDeclaration(declared);
    const types = await Promise.all([...node.arguments].map((one) => this.checker.getTypeAtLocation(one)));
    return isBare || !(await Promise.all(types.map((one) => this.has(one)))).includes(true);
  }

  // ---- who reads one

  /** Where a file reads the words of one, or hands it on as any text. */
  async readBy(source: Source): Promise<readonly Node[]> {
    const writes = standsIn(source, ADAPTER);
    const all = nodesOf(source).filter((node) => (is.isExpression(node) && isValue(node)) || is.isObjectBindingPattern(node) || is.isArrayBindingPattern(node));
    const types = await this.checker.getTypeAtLocation(all);
    const found = await Promise.all(all.map(async (node, i): Promise<readonly Node[]> => {
      const type = types[i];
      if (type === undefined) return [];
      if (is.isObjectBindingPattern(node) || is.isArrayBindingPattern(node)) return (await this.kindOf(type)) === "one" ? [node] : [];
      let at = node;
      while (handedOn(at.parent)?.includes(at) === true && !isALook(at, "one")) at = at.parent;
      const kind = (await this.kindOf(type)) ?? (writes && (await partsOf(type)).some(({ flags }) => (flags & ANY_TEXT) !== 0) && (await this.isWorded(node)) ? "one" : null);
      if (kind !== null && (await this.isLookedInto(at, kind, writes))) return [at.parent];
      return !writes && (await this.isAskedForAsText(at, type)) && !(await this.isCarried(at)) ? [at] : [];
    }));
    return [...new Set(found.flat())];
  }

  /** Finds every form a wording goes by. A function that is handed one may hand it to another. */
  async follow(): Promise<void> {
    const calls = this.tree.program.filter((source) => !standsIn(source, MESSAGES)).flatMap((source) => nodesOf(source).filter(is.isCallExpression));
    for (let before = -1; before !== this.forms.size; ) {
      before = this.forms.size;
      // All at once, for the compiler answers many questions in hardly more time than one. A form that one call adds after another has looked is met in the next round.
      await Promise.all(calls.map((one) => this.noteTaker(one)));
    }
  }
  /** Notes the types a function has no more than a name for, where a call hands it a wording for one. */
  private async noteTaker(call: Node): Promise<void> {
    if (!is.isCallExpression(call)) return;
    const taken = (await (await this.writtenAs(await this.checker.getResolvedSignature(call)))?.own.getParameters()) ?? [];
    for (const [i, one] of [...call.arguments].entries()) {
      const parameter = taken[i] ?? taken.at(-1);
      if (parameter === undefined || !(await this.has(await this.checker.getTypeAtLocation(one)))) continue;
      await holds(this.tree.project, await this.checker.getTypeOfSymbol(parameter), (type) => {
        if (type.isTypeParameter()) this.forms.add(type.id);
        return false;
      });
    }
  }
  /** Whether the place a wording stands at looks into its words. What writes an answer may put several into one text, and look into none. */
  private async isLookedInto(node: Node, kind: "one" | "list", writes: boolean): Promise<boolean> {
    const up = node.parent;
    if (writes && (is.isTemplateSpan(up) || isPlus(up) || JOINS.test(wordOf(memberNamed(up) ?? up) ?? ""))) return false;
    if (!isALook(node, kind)) return kind === "one" && this.isAskedOf(node);
    if (!is.isBinaryExpression(up)) return true;
    // Whether there is one at all is no look at its words.
    const other = await this.checker.getTypeAtLocation(up.left === node ? up.right : up.left);
    return (other.flags & (TypeFlags.Null | TypeFlags.Undefined)) === 0;
  }
  /** Whether a wording is handed to a function of the runtime that looks it up, or compares it, among others. */
  private async isAskedOf(node: Node): Promise<boolean> {
    const call = node.parent;
    if (!is.isCallExpression(call)) return false;
    const name = await runtimesCalled(this.tree, call);
    return name !== null && !KEEPS.test(name) && !(/Map\.set$/.test(name) && call.arguments[1] === node);
  }

  /** Whether a place asks for any text where a wording is given, or in a member, a list or a function of it. */
  private async isAskedForAsText(node: Node, type: Type): Promise<boolean> {
    // Most values are neither a function nor of wordings, and it costs least to ask that first.
    if (!is.isExpression(node) || !((await Promise.all((await partsOf(type)).map(isCalled))).includes(true) || (await this.has(type)))) return false;
    const wanted = await this.checker.getContextualType(node);
    return wanted !== undefined && this.loosens(type, wanted);
  }
  /** Asked one after the other, for the same few pairs of types stand behind most questions, and each then finds what the ones before it were answered. */
  private loosens(from: Type, to: Type): Promise<boolean> {
    return (this.asked = this.asked.then(() => this.isLooser([from, to])));
  }
  /**
   * Whether any pair that is met on the way from this one asks for any text where a wording is given. Each pair is looked at once, as types
   * hold each other in rounds and by many ways. Where none does, none that was met does, whatever asks for it; where one does, the others are not known.
   */
  private async isLooser(first: Pair): Promise<boolean> {
    const met = new Set<string>();
    const open: Pair[] = [];
    const meet = (own: Type, asked: Type): void => {
      const key = `${own.id}>${asked.id}`;
      if (met.has(key) || this.strict.has(key)) return;
      met.add(key);
      open.push([own, asked]);
    };
    // A type asks for nothing else than it gives.
    const beside = (pairs: readonly Pair[]): void => pairs.filter(([one, other]) => one.id !== other.id).forEach((pair) => meet(...pair));
    beside([first]);
    const text = await this.checker.getStringType();
    // What is met is put behind the others, and the loop comes to it.
    for (const [from, to] of open) {
      const owns = await partsOf(from);
      const wanted = await partsOf(to);
      if (from.isUnionType() || to.isUnionType()) {
        // A part that both have is a pair like any other: beside the wording in one of them any text may be asked for.
        for (const own of owns) for (const asked of wanted) meet(own, asked);
        continue;
      }
      const [own] = owns;
      const [asked] = wanted;
      if (own === undefined || asked === undefined) continue;
      if ((asked.flags & (TypeFlags.Any | TypeFlags.Unknown)) !== 0) {
        if (await this.has(own)) return true;
      } else if (this.forms.has(own.id)) {
        if (await this.checker.isTypeAssignableTo(text, asked)) return true;
      } else {
        beside(await this.within(own, asked));
      }
    }
    for (const key of met) this.strict.add(key);
    return false;
  }
  /** What two types hold, each part beside the one that stands in its place. */
  private async within(own: Type, asked: Type): Promise<readonly Pair[]> {
    const found: Pair[] = [];
    const held = own.isTypeReference() ? await this.checker.getTypeArguments(own) : [];
    const wanted = asked.isTypeReference() ? await this.checker.getTypeArguments(asked) : [];
    for (const [i, one] of held.entries()) {
      const beside = wanted[i] ?? wanted[0];
      if (beside !== undefined) found.push([one, beside]);
    }
    for (const mine of await own.getCallSignatures()) {
      for (const theirs of await asked.getCallSignatures()) {
        if (this.standsInOneThatCarries(mine)) continue;
        found.push([await mine.getReturnType(), await theirs.getReturnType()]);
        const taken = await mine.getParameters();
        const given = await theirs.getParameters();
        for (const [i, one] of taken.entries()) {
          const beside = given[i];
          // What the other is called with is what this one takes.
          if (beside !== undefined) found.push([await this.checker.getTypeOfSymbol(beside), await this.checker.getTypeOfSymbol(one)]);
        }
      }
    }
    const any = (await this.checker.getIndexInfosOfType(asked))[0]?.valueType;
    for (const member of await ownMembers(own)) {
      const beside = await this.checker.getPropertyOfType(asked, member.name);
      const type = beside === undefined ? any : await this.checker.getTypeOfSymbol(beside);
      if (type !== undefined) found.push([await this.checker.getTypeOfSymbol(member), type]);
    }
    return found;
  }
  private standsInOneThatCarries({ declaration }: Signature): boolean {
    const source = fileAt(this.tree, declaration?.path);
    return source !== undefined && standsIn(source, CARRIES);
  }
  /** Whether what takes it is a part that only carries it on. */
  private async isCarried(node: Node): Promise<boolean> {
    const taker = overInStatement(node).find(is.isCallExpression);
    return taker !== undefined && this.standsInOneThatCarries(await this.checker.getResolvedSignature(taker));
  }

  /** Whether a text of the adapter's is made of wordings, be it by another name, in another function or out of a longer one. */
  private async isWorded(text: Node, deep: 0 | 1 = 0, met: readonly [Set<Node>, Set<Node>] = [new Set(), new Set()]): Promise<boolean> {
    if (met[deep].has(text)) return false;
    met[deep].add(text);
    const from: readonly From[] = [{ node: text, by: "made" }, ...(await this.flow.of(text, deep))];
    for (const one of await this.flow.addedTo(from)) if (await this.isWorded(one, 0, met)) return true;
    for (const { node, declared } of from) {
      if (is.isExpression(node) && (await this.kindOf(await this.checker.getTypeAtLocation(node))) !== null) return true;
      const pieces = is.isTemplateExpression(node) ? [...node.templateSpans].map((one) => one.expression)
        : is.isBinaryExpression(node) ? [node.left, node.right]
        : is.isCallExpression(node) ? [...(is.isPropertyAccessExpression(node.expression) ? [node.expression.expression] : []), ...node.arguments] : [];
      const given = declared === undefined ? [] : ((await this.givenTo()).get(declared) ?? []);
      for (const one of pieces) if (await this.isWorded(one, 0, met)) return true;
      // What is asked for may be a member of what was handed over, so what that holds is asked too.
      for (const one of given) if (await this.isWorded(one, 1, met)) return true;
    }
    return false;
  }
  private async calledWith(): Promise<ReadonlyMap<Node, readonly Node[]>> {
    const all = new Map<Node, readonly Node[]>();
    const give = (to: Node, given: readonly Node[]): void => void all.set(to, [...(all.get(to) ?? []), ...given]);
    for (const source of this.tree.program.filter((one) => standsIn(one, ADAPTER))) {
      for (const node of nodesOf(source)) {
        if (!is.isCallExpression(node)) continue;
        for (const called of await this.flow.functionsBehind(node.expression)) {
          for (const [one, given] of handedTo(called, node.arguments.map((value) => ({ value, deep: 0 })))) give(one, given.map(({ value }) => value));
        }
        // A member that is handed a function calls it with what is in the object it belongs to.
        if (!is.isPropertyAccessExpression(node.expression)) continue;
        for (const handed of node.arguments) {
          for (const called of await this.flow.functionsBehind(handed)) if (is.isFunctionLikeDeclaration(called)) for (const one of called.parameters) give(one, [node.expression.expression]);
        }
      }
    }
    return all;
  }
}

/** Whether a place looks into what stands at it, by its form alone. */
function isALook(node: Node, kind: "one" | "list"): boolean {
  const up = node.parent;
  // A wording in brackets is a key that is looked up.
  if (is.isPropertyAccessExpression(up) || is.isElementAccessExpression(up)) return kind === "one" || OF_A_LIST.test(wordOf(memberNamed(up) ?? up) ?? "");
  if (kind === "list") return is.isTemplateSpan(up);
  if (is.isBinaryExpression(up)) return COMPARES.has(up.operatorToken.kind) || is.isObjectLiteralExpression(up.left) || is.isArrayLiteralExpression(up.left);
  if (is.isForOfStatement(up) || is.isForInStatement(up)) return up.expression === node;
  return is.isTemplateSpan(up) || is.isSwitchStatement(up) || is.isCaseClause(up) || is.isSpreadElement(up) || is.isComputedPropertyName(up) || (is.isYieldExpression(up) && up.asteriskToken !== undefined);
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const found: string[] = [];
  const flow = Flow.over(tree);
  const wording = await typeGiven(tree.project, tree.program.find(({ path }) => path === WORDING), "Wording");
  const wordings = wording === null ? null : new Wordings(flow, wording);
  await wordings?.follow();
  for (const source of tree.program) {
    if (source.path === RULES) found.push(...(await moreThanFacts(tree, source)));
    if (wordings !== null && !standsIn(source, MESSAGES)) {
      for (const node of await wordings.madeBy(source)) found.push(shown(source, node, MADE));
      for (const node of await wordings.readBy(source)) found.push(shown(source, node, READ));
    }
    if (!standsIn(source, DECIDES)) continue;
    for (const { node, text } of await textsOf(flow, source)) {
      if (SENTENCE.test(text) && !(await isSaidToNobody(tree, node))) found.push(shown(source, node, "words are put together where something is decided"));
    }
  }
  return found;
});

/** Where the type of what a rule says, or of a message, has another member than its name, its kind and its facts, by whatever way it got it. */
async function moreThanFacts({ project }: Tree, source: Source): Promise<readonly string[]> {
  const all = await Promise.all(Object.entries(SAID).map(async ([name, members]): Promise<readonly string[]> => {
    const type = await typeGiven(project, source, name);
    if (type === null) return [`${source.path}: has no type ${name}`];
    const types = await partsOf(type);
    const more = (await Promise.all(types.map((one) => one.getProperties()))).flat().filter((one) => !members.includes(one.name));
    return Promise.all([...new Set(more)].map(async (one) => {
      const declared = await one.declarations[0]?.resolve(project);
      const why = "what is said has a member beside its name and its facts";
      return declared?.getSourceFile() === source.file ? shown(source, declared, why) : `${source.path}: ${why}: ${one.name}`;
    }));
  }));
  return all.flat();
}
