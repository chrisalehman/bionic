// § FLOW: where a value comes from, through the functions that hand it on.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import * as is from "typescript/ast/is";
import { Flow, type From } from "./flow.ts";
import { isPlainText, isValue, nodesOf, plant, reading } from "./program.ts";
import { textsOf } from "./texts.ts";

/** The texts a program of one file puts together. */
const textsIn = (program: string): Promise<readonly string[]> => {
  const root = plant({ "payload/ts/case.ts": program });
  return reading(root, async (tree) => (await Promise.all(tree.program.map((source) => textsOf(Flow.over(tree), source)))).flat().map(({ text }) => text));
};

/** What every value of a program of one file comes by, asked of a reader that was asked the others before it, in this order and from the last on, and of one that was asked nothing. */
const inBothWays = (program: string): Promise<readonly { readonly after: readonly From[]; readonly alone: readonly From[] }[]> => reading(plant({ "payload/ts/case.ts": program }), async (tree) => {
  const places = tree.program.flatMap(nodesOf).filter((node) => is.isExpression(node) && isValue(node)).flatMap((node) => [0, 1, 2].map((deep) => ({ node, deep })));
  const found: { readonly after: readonly From[]; readonly alone: readonly From[] }[] = [];
  for (const order of [places, places.toReversed()]) {
    const one = new Flow(tree);
    for (const { node, deep } of order) found.push({ after: await one.of(node, deep), alone: await new Flow(tree).of(node, deep) });
  }
  return found;
});

describe("FLOW", () => {
  test("what a function hands on is found behind forty functions that each have two ways to the next, without going each way through all of them", async () => {
    const steps = Array.from({ length: 40 }, (_, i) => `const f${i + 1} = (a: string, is: boolean): string => (is ? f${i}(a, is) : f${i}(a, !is));`);
    const found = await textsIn(["const f0 = (a: string, is: boolean): string => (is ? a : a.trim());", ...steps, "export const one = `is ${f40(\"first\", true)}`;", "export const other = `is ${f40(\"second\", true)}`;"].join("\n"));
    expect(found.filter((text) => text.startsWith("is "))).toEqual(["is first", "is second"]);
  });

  test("what a function hands on is told apart for each call, a value and a function alike, and a value that is handed on by a function within", async () => {
    const found = await textsIn([
      "const asked = (by: () => string): string => by();",
      "const around = (a: string): string => asked(() => a);",
      "const either = (a: string, b = \"none\"): string => around(b);",
      "export const all = [`is ${asked(() => \"first\")}`, `is ${asked(() => \"second\")}`, `is ${around(\"third\")}`, `is ${around(\"fourth\")}`, `is ${either(\"a\")}`, `is ${either(\"a\", \"fifth\")}`];",
    ].join("\n"));
    expect(found.filter((text) => text.startsWith("is "))).toEqual(["is first", "is second", "is third", "is fourth", "is none", "is fifth"]);
  });

  test("what a function hands on is every value of one expression, where the calls in it hand over functions that differ", async () => {
    const root = plant({ "payload/ts/case.ts": [
      "const asked = (by: () => string): string => by();",
      "const either = (isFirst: boolean): string => (isFirst ? asked(() => \"first\") : asked(() => \"second\"));",
      "export const one = `is ${either(true)}`;",
    ].join("\n") });
    const found = await reading(root, async (tree) => {
      const put = tree.program.flatMap(nodesOf).filter(is.isTemplateExpression).flatMap((one) => one.templateSpans.map(({ expression }) => expression));
      return (await Promise.all(put.map((one) => Flow.over(tree).of(one)))).flat().map(({ node }) => node).filter(isPlainText).map(({ text }) => text);
    });
    expect(found).toEqual(["first", "second"]);
  });

  test("a value that is made of itself comes by the same places whatever was asked before it", async () => {
    const found = await inBothWays([
      "const all = new Map<string, readonly string[]>();",
      "export const add = (key: string): void => void all.set(key, [...(all.get(key) ?? []), \"first\"]);",
      "export const last = all.get(\"a\");",
    ].join("\n"));
    expect(Math.max(...found.map(({ alone }) => alone.length))).toBeGreaterThan(3);
    // A place is one object, however often it is found.
    expect(found.filter(({ after, alone }) => after.length !== alone.length || after.some((one, i) => one !== alone[i]))).toEqual([]);
  });

  test("of two values that a function hands on to each other nothing is missed for what was asked before", async () => {
    const found = await inBothWays([
      "const same = (a: string): string => a;",
      "export let one = \"first\";",
      "export let other = \"second\";",
      "one = same(other);",
      "other = same(one);",
      "export const both = [one, other];",
    ].join("\n"));
    expect(Math.max(...found.map(({ alone }) => alone.length))).toBeGreaterThan(3);
    expect(found.filter(({ after, alone }) => alone.some((one) => !after.includes(one)))).toEqual([]);
  });
});
