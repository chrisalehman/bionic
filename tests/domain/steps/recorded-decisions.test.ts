// What the run's record keeps of a decision, a ruling and a second opinion, as the rules on them take it.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import type { Putting, RunState } from "../../../payload/ts/domain/run/types.ts";
import { decisionIn, decisionsThatHold, grantsIn, isRejected, opinionsOn, putAs, rulingIn } from "../../../payload/ts/domain/steps/recorded-decisions.ts";
import { idOf } from "../../formats/samples.ts";
import { at } from "../../support/rule-cases.ts";

const PLAN = digestOf("the plan");
const D7 = idOf("decision", "D7");
const words = { undoing: "costly", undoingWhy: "the pond is dug", principle: "Dig once.", facts: ["the ground is rock"], why: "It is deep.", changed: null } as const;
const WHOLE = {
  form: "options", holds: ["T1"], ...words, measures: ["Cost", "Depth"], options: [{ text: "By hand", patch: true, values: ["two days", "one foot"] }, { text: "By a digger", patch: false, values: ["a day", "two feet"] }], recommends: 2,
  grants: [
    { what: "approval", answer: 1, approval: "deploy", words: "the pond" }, { what: "allowance", answer: 2, allowance: "landing-size", to: 800 }, { what: "plan", answer: 2, shown: PLAN },
    { what: "release-over", answer: 2, commit: idOf("commit", "a".repeat(40)), bad: [{ of: "whole", says: "it failed" }] }, { what: "cause", answer: 1, cause: "reviews/one.md#2", review: PLAN, number: 2, resolution: "defer" },
  ],
} as const satisfies Putting["whole"];
const put = (more: Partial<Putting> = {}): Putting => ({ at: at(1), decision: D7, question: "How is the pond dug?", options: ["By hand", "By a digger"], recommended: "2", whole: WHOLE, ruled: null, ...more });
type Ruled = NonNullable<Putting["ruled"]>;
const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const ruled = (ruling: string, settled: Ruled["settled"], direction: Ruled["direction"] = yes): Putting => put({ ruled: { at: at(2), decision: D7, ruling, settled, direction } });

describe("a decision that was put", () => {
  test("it is given in all its words, and its grants without what was shown of them", () => {
    const grants = [
      { what: "approval", answer: 1, approval: "deploy", words: "the pond" }, { what: "allowance", answer: 2, allowance: "landing-size", to: 800 }, { what: "plan", answer: 2 }, { what: "release-over", answer: 2 },
      { what: "cause", answer: 1, cause: "reviews/one.md#2", resolution: "defer" },
    ] as const;
    expect(grantsIn(put())).toEqual(grants);
    expect(decisionIn(put(), 3)).toEqual({ ...words, title: "How is the pond dug?", round: 3, form: "options", measures: WHOLE.measures, options: WHOLE.options, recommends: 2, grants });
    expect(putAs(put())).toEqual({ form: "options", options: 2 });
  });
  test("one that asks for a yes or a no has no options", () => {
    const one = put({ options: [], recommended: "yes", whole: { form: "yes-or-no", holds: [], ...words, yes: "it is dug", no: "it stays a meadow", recommends: "yes", grants: [] } });
    expect(decisionIn(one, 1)).toMatchObject({ form: "yes-or-no", yes: "it is dug", no: "it stays a meadow", recommends: "yes", grants: [] });
    expect(putAs(one)).toEqual({ form: "yes-or-no" });
  });
  test("where the record keeps no more than the title and the options, there are no words to put again and nothing is granted", () => {
    expect(decisionIn(put({ whole: null }), 1)).toBeNull();
    expect(grantsIn(put({ whole: null }))).toEqual([]);
    expect(putAs(put({ whole: null }))).toEqual({ form: "options", options: 2 });
  });
});

describe("the tasks a decision holds", () => {
  const plan = { tasks: new Map([idOf("task", "T1"), idOf("task", "T2")].map((id) => [id, {} as never])) };
  const held = (one: Putting) => decisionsThatHold({ decisions: new Map([[D7, { ...one, isAsked: true, earlier: [] }]]) }, plan);
  const T1 = [{ decision: D7, holds: [idOf("task", "T1")] }];
  test("they are held until the principal's yes, and a ruling of the orchestrator's own lets them go", () => {
    expect(held(put())).toEqual(T1);
    expect(held(ruled("no", { how: "yes-or-no", answer: "no" }))).toEqual(T1);
    expect(held(ruled("It is no pond.", { how: "rejected", words: "It is no pond." }))).toEqual(T1);
    expect(held(ruled("2", { how: "option", option: 2 }))).toEqual([]);
    expect(held(ruled("Dig once.", { how: "own", rule: "Dig once.", cause: "rock", belongs: "the garden", adds: 5, kept: null }, null))).toEqual([]);
  });
  test("what is no task of the plan is held by none, and neither is anything by a decision that names no task", () => {
    expect(held(put({ whole: { ...WHOLE, holds: ["T9"] } }))).toEqual([]);
    expect(held(put({ whole: null }))).toEqual([]);
  });
});

describe("how a decision was settled", () => {
  test("each way is read from its own members", () => {
    expect(rulingIn(put())).toBeNull();
    expect(rulingIn(ruled("1", { how: "option", option: 1 }))).toEqual({ by: "principal", answer: 1 });
    expect(rulingIn(ruled("no", { how: "yes-or-no", answer: "no" }))).toEqual({ by: "principal", answer: "no" });
    expect(rulingIn(ruled("It is no pond.", { how: "rejected", words: "It is no pond." }))).toEqual({ by: "principal", rejects: "It is no pond." });
    expect(rulingIn(ruled("Dig once.", { how: "own", rule: "Dig once.", cause: "rock", belongs: "the garden", adds: 5, kept: null }, null))).toEqual({ by: "orchestrator", rule: "Dig once." });
  });
  test("an entry that holds the words alone is an answer where they are one", () => {
    expect(rulingIn(ruled("2", null))).toEqual({ by: "principal", answer: 2 });
    expect(rulingIn(ruled("yes", null))).toEqual({ by: "principal", answer: "yes" });
    expect(rulingIn(ruled("It is no pond.", null))).toEqual({ by: "principal", rejects: "It is no pond." });
    expect(rulingIn(ruled("2", null, null))).toEqual({ by: "orchestrator", rule: "2" });
  });
  test("only one that was sent back is rejected", () => {
    expect([ruled("It is no pond.", { how: "rejected", words: "It is no pond." }), ruled("no", { how: "yes-or-no", answer: "no" }), put()].map(isRejected)).toEqual([true, false, false]);
  });
});

describe("the opinions of a run", () => {
  const [first, second, third] = [idOf("opinion", "o1"), idOf("opinion", "o2"), idOf("opinion", "o3")];
  const asked = (opinion: typeof first, question: string) => ({ at: at(1), opinion, question, documents: [PLAN] });
  const given = (opinion: typeof first, result: string, reason: string | null) => ({ at: at(2), opinion, result, reason, file: null });
  const opinions: RunState["opinions"] = [
    { asked: asked(first, "design"), given: given(first, "objects", "It builds the pond twice."), kept: { at: at(3), opinion: first, reason: "The old one leaks." } },
    { asked: asked(second, "call"), given: given(second, "agrees", null), kept: null }, { asked: asked(third, "design"), given: null, kept: null },
  ];
  test("those on one kind of text are given, with why it was kept, and one that never came is not among them", () => {
    expect(opinionsOn("design", { opinions })).toEqual([{ opinion: first, documents: [PLAN], result: "objects", reason: "It builds the pond twice.", keptBecause: "The old one leaks." }]);
    expect(opinionsOn("call", { opinions })).toEqual([{ opinion: second, documents: [PLAN], result: "agrees", reason: "", keptBecause: null }]);
  });
  test("one whose result is no word there is cannot be gone by, and it says so", () => {
    expect(() => opinionsOn("call", { opinions: [{ asked: asked(first, "call"), given: given(first, "maybe", null), kept: null }] })).toThrow("maybe");
  });
});
