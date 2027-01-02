// § FLOW: where a value comes from, through the functions that hand it on.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import * as is from "typescript/ast/is";
import { Flow } from "./flow.ts";
import { isPlainText, nodesOf, plant, reading } from "./program.ts";
import { textsOf } from "./texts.ts";

/** The texts a program of one file puts together. */
const textsIn = (program: string): Promise<readonly string[]> => {
  const root = plant({ "payload/ts/case.ts": program });
  return reading(root, async (tree) => (await Promise.all(tree.program.map((source) => textsOf(Flow.over(tree), source)))).flat().map(({ text }) => text));
};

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
});
