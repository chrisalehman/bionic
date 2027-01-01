// The rule that a tool does nothing for a caller nobody knows. What keeps the caller and what takes it up is in tests/slice/.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { noToolWithoutCaller } from "../../../payload/ts/domain/permissions/rules.ts";
import { wordingOfRule } from "../../../payload/ts/messages/rule.ts";

type Input = Parameters<typeof noToolWithoutCaller.decide>[0];
const LEFT = { tool: "task_land", answer: { is: "no-objection" } } as const;
const ASKED = { ...LEFT, answer: { is: "question", question: "May it?" } } as const;
const SERVED: Input = { tool: "task_land", file: LEFT, change: { gave: "done" } };

describe("no-tool-without-caller", () => {
  test("lets pass a call whose file is its own, before it is taken up and once it is, also where the principal was asked", () => {
    for (const file of [LEFT, ASKED]) for (const change of [null, { gave: "done" }] as const) expect([file, change, noToolWithoutCaller.decide({ ...SERVED, file, change })]).toEqual([file, change, null]);
  });

  const refused: readonly (readonly [string, Partial<Input>, string, string, string])[] = [
    ["a call nothing was kept of", { file: null }, "not-told-of", "", "bionic was not told of this call before it came"],
    ["a call whose file cannot be read", { file: "unread" }, "unread", "", "cannot be read"],
    ["a call whose file is of another tool", { file: { ...LEFT, tool: "task_start" } }, "of-another-tool", "", "is of another tool"],
    ["a call that was refused before it came", { file: { ...LEFT, answer: { is: "refusal", rules: ["a-rule"] } } }, "refused-before", "", "Do what that refusal says."],
    ["a call whose file another one took up", { change: { gave: "name-taken" } }, "used-already", "", "a call is carried out once"],
    ["a call whose caller could not be kept", { change: { gave: "failed", why: "EACCES, at /a" } }, "not-kept", "EACCES, at /a", "(EACCES, at /a)"],
  ];
  for (const [what, changed, because, fault, words] of refused) {
    test(`refuses ${what}, in words of its own`, () => {
      const said = noToolWithoutCaller.consult({ ...SERVED, ...changed });
      expect<unknown>(said).toEqual({ rule: "no-tool-without-caller", says: "refuse", facts: { tool: "task_land", because, fault } });
      const text: string = said === null ? "" : wordingOfRule(said);
      expect(text).toStartWith("bionic: task_land did nothing, because ");
      expect(text).toContain(words);
    });
  }

  test("nobody may pass it", () => {
    expect([noToolWithoutCaller.override, noToolWithoutCaller.appliesTo, noToolWithoutCaller.measuredAfresh]).toEqual(["never", "tool", []]);
  });
});
