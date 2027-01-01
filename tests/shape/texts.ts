// The texts a file writes, each put together as far as it is put together there: by a template, by a sign, by joining a list. A piece
// that goes by a name, is a member or is what a function gives back is followed to its words by flow.ts.
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import type { Flow } from "./flow.ts";
import { calledName, getOr, isPlainText, nodesOf, type Source } from "./program.ts";

/** What stands in a text for a value that is put into it. */
const VALUE = "value";
/** Whether an expression adds one value to another, which puts two texts together. */
export const isPlus = (node: Node): boolean => is.isBinaryExpression(node) && (node.operatorToken.kind === SyntaxKind.PlusToken || node.operatorToken.kind === SyntaxKind.PlusEqualsToken);
/** The members that put one text together of several. */
export const JOINS = /^(?:concat|join)$/;
/** Whether an expression puts a text together, or is one. */
const makesText = (node: Node): boolean => isPlainText(node) || is.isTemplateExpression(node) || isPlus(node) || JOINS.test(calledName(node) ?? "");

/** What is worked out once for each expression. What is made of itself has no end: where it is met within itself it gives none. */
function onceFor<T>(work: (node: Node) => Promise<T | null>): (node: Node) => Promise<T | null> {
  const done = new Map<Node, T | null>();
  return async (node) => {
    const before = done.get(node);
    if (before !== undefined) return before;
    done.set(node, null);
    const found = await work(node);
    done.set(node, found);
    return found;
  };
}

/** The reading of one file's texts. Each expression is read once and one after the other, for the same few pieces stand in many texts. */
class Reading {
  private readonly flow: Flow;
  /** The text an expression puts together, with a word for each value that is put into it, and null where no text is written here. */
  readonly text = onceFor((node) => this.put(node));
  /** The words behind an expression, by the first way it comes by any, with what is added to them by a name, and null where it comes by none that is written. */
  private readonly words = onceFor((node) => this.wordsOf(node));
  /** The pieces of a list: what is written in it, in what it is made from, and what is added to it later. Null where no list is written. */
  private readonly list = onceFor((node) => this.piecesOf(node));
  /** The expressions that are pieces of a longer text. */
  readonly pieces = new Set<Node>();
  constructor(flow: Flow) {
    this.flow = flow;
  }

  private async put(node: Node): Promise<string | null> {
    if (isPlainText(node)) return node.text;
    if (is.isTemplateExpression(node)) {
      const values = await this.all([...node.templateSpans].map((one) => one.expression));
      return node.head.text + [...node.templateSpans].map((one, i) => (values[i] ?? VALUE) + one.literal.text).join("");
    }
    if (is.isBinaryExpression(node)) {
      if (!isPlus(node)) return null;
      // What is added to a name is read with the rest of what the name stands for.
      return node.operatorToken.kind === SyntaxKind.PlusEqualsToken ? this.words(node.left) : (await this.all([node.left, node.right])).join("");
    }
    if (!is.isCallExpression(node) || !is.isPropertyAccessExpression(node.expression)) return null;
    const { expression: object, name } = node.expression;
    if (name.text === "concat") {
      const own = await this.words(object);
      return own === null ? null : own + (await this.all([...node.arguments])).join("");
    }
    const pieces = name.text === "join" ? await this.list(object) : null;
    if (pieces === null) return null;
    const [between = ","] = await this.all([...node.arguments]);
    return (await this.all(pieces)).join(between);
  }
  private async wordsOf(node: Node): Promise<string | null> {
    const from = await this.flow.of(node);
    for (const one of from) {
      const text = await this.text(one.node);
      if (text === null) continue;
      this.pieces.add(one.node);
      return text + (await this.all(await this.flow.addedTo(from))).join("");
    }
    return null;
  }
  private async all(nodes: readonly Node[]): Promise<readonly string[]> {
    const found: string[] = [];
    for (const one of nodes) found.push((await this.words(one)) ?? VALUE);
    return found;
  }
  private async piecesOf(list: Node): Promise<readonly Node[] | null> {
    const found: Node[] = [];
    let isWritten = false;
    const from = await this.flow.of(list);
    for (const { node } of from) {
      if (is.isArrayLiteralExpression(node)) {
        isWritten = true;
        for (const one of node.elements) found.push(...(is.isSpreadElement(one) ? ((await this.list(one.expression)) ?? [one.expression]) : [one]));
      } else if (is.isCallExpression(node) && is.isPropertyAccessExpression(node.expression)) {
        const own = await this.list(node.expression.expression);
        if (own === null) continue;
        isWritten = true;
        found.push(...own);
        if (node.expression.name.text === "concat") for (const one of node.arguments) found.push(...((await this.list(one)) ?? [one]));
      }
    }
    return isWritten ? [...found, ...(await this.flow.addedTo(from))] : null;
  }
}

export interface Text {
  readonly node: Node;
  readonly text: string;
}
const TEXTS = new WeakMap<Flow, Map<Source, Promise<readonly Text[]>>>();
/** Every text a file writes, worked out once. A piece of a longer one is none by itself. */
export const textsOf = (flow: Flow, source: Source): Promise<readonly Text[]> => getOr(getOr(TEXTS, flow, () => new Map<Source, Promise<readonly Text[]>>()), source, () => read(flow, source));
async function read(flow: Flow, source: Source): Promise<readonly Text[]> {
  const reading = new Reading(flow);
  const found: Text[] = [];
  for (const node of nodesOf(source).filter(makesText)) {
    const text = await reading.text(node);
    if (text !== null) found.push({ node, text });
  }
  return found.filter(({ node }) => !reading.pieces.has(node));
}
