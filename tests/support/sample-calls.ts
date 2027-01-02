// Calls of bionic's own tools, made from the table itself: for each argument a value it takes, so that a test can call every tool in
// every way its line has and none is forgotten.
import type { Plan } from "../../payload/ts/formats/shape.ts";
import type { Form } from "../../payload/ts/tool-calls/arguments.ts";

export type Arguments = Readonly<Record<string, unknown>>;
interface Values {
  readonly takes: readonly unknown[];
  readonly not: readonly unknown[];
}
/** For each kind of single value: values it takes, and values near them that it does not. */
export const SINGLES: Readonly<Record<string, Values>> = {
  "text": { takes: ["some words"], not: ["", "  \n", 7] },
  "absolute path": { takes: ["/some/folder"], not: ["some/folder", ""] },
  "timestamp": { takes: ["2026-10-20T16:43:24Z"], not: ["2026-10-20", "yesterday"] },
  "whole number": { takes: [0, 12], not: [-1, 1.5, "12"] },
  "flag": { takes: [true, false], not: ["true", 1] },
  "mark": { takes: [true], not: [false, "true", 1] },
  "number from 1": { takes: [1, 30], not: [0, -1, 1.5, "1"] },
  "answer to a decision": { takes: [1, "yes", "no"], not: [0, "maybe", true] },
  "percentage": { takes: [1, 100], not: [0, 101, "92"] },
  "step": { takes: [0, 9], not: [10, -1, "5"] },
  "span of time": { takes: ["90m", "2h"], not: ["soon", "90", ""] },
  "how often the full test run is made": { takes: ["yes", "no", "end", "5"], not: ["sometimes", "0", 5] },
  "name for git": { takes: ["work/one", "2f45ba492"], not: ["--force", "two words", ""] },
  "web address": { takes: ["https://code.invalid/pull/7"], not: ["code.invalid/pull/7", "file:///etc", "https://code.invalid/two words"] },
  "finding": { takes: ["record/wave/critic.md#3", "record/wave/critic.md#AC-1.2"], not: ["record/wave/critic.md", "#3", "critic.md#"] },
  "requirement": { takes: ["REQ-2", "REQ-12"], not: ["REQ-", "REQ-2b", "AC-2.1", "2", ""] },
  "criterion's test": { takes: ["tests/one.test.ts § ONE"], not: ["tests/one.test.ts", "§ ONE", "tests/one.test.ts § "] },
};
export function single(of: string): Values {
  const own = SINGLES[of];
  if (own !== undefined) return own;
  if (of.endsWith(" id")) return { takes: ["T7"], not: ["../T7", "", 7] };
  throw new Error(`this test knows no value of the kind ${of}`);
}

export const mapped = <From, To>(of: Readonly<Record<string, From>>, make: (one: From, name: string) => To): Readonly<Record<string, To>> =>
  Object.fromEntries(Object.entries(of).map(([name, one]) => [name, make(one, name)]));
/** Each object a word of a variants' plan makes. */
export const variantPlans = (plan: Extract<Plan, { readonly is: "variants" }>): readonly Extract<Plan, { readonly is: "members" }>[] =>
  Object.entries(plan.variants).map(([word, parts]) => ({ is: "members", members: { [plan.by]: { is: "word", words: [word] }, ...parts } }));

/** Values the plan takes: between them, each value of every kind within it and each closed word. */
export function taken(plan: Plan): readonly unknown[] {
  switch (plan.is) {
    case "one": return single(plan.of).takes;
    case "word": return plan.words;
    case "or-null": return taken(plan.plan);
    case "list": return taken(plan.plan).map((one) => [one]);
    case "members": {
      const whole = mapped(plan.members, sample);
      return [whole, ...Object.entries(plan.members).flatMap(([name, part]) => taken(part).slice(1).map((one) => ({ ...whole, [name]: one })))];
    }
    case "variants": return variantPlans(plan).flatMap(taken);
  }
}
export const sample = (plan: Plan): unknown => taken(plan)[0];
/** A call in this form with every argument, or only with those it needs. */
export const callIn = (form: Form, which: "every" | "needed"): Arguments =>
  Object.fromEntries(Object.entries(form).filter(([, one]) => which === "every" || one.needed).map(([name, { shape }]) => [name, sample(shape)]));
