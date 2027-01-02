// Where the principal's direction is made from: a call they were asked about or a page they typed the call of, and nothing else.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { type AnsweredCall, directionFoundIn } from "../../../payload/ts/domain/steps/direction.ts";
import type { TypedReply } from "../../../payload/ts/domain/steps/types.ts";
import { idOf } from "../../formats/samples.ts";

test("a call that was asked about, and then ran, brings the principal's yes, and any other brings no word of theirs", () => {
  const call = idOf("tool-call", "toolu_1");
  const found = (answer: AnsweredCall["answer"]): unknown => directionFoundIn({ how: "permission-prompt", call, answer });
  expect(found({ is: "question", moves: null, question: "Do this on your word?" })).toEqual({ how: "permission-prompt", call });
  expect(found({ is: "no-objection" })).toBeNull();
  expect(found({ is: "refusal", rules: ["tool-is-for-its-caller"] })).toBeNull();
});

test("a prompt read as the typed call of a page brings what was typed, and one that is read as anything else brings no direction to begin a run", () => {
  const reply = idOf("reply", "r1");
  const found = (typed: TypedReply): unknown => directionFoundIn({ how: "typed-command", typed });
  expect(found({ fits: "typed-command", said: "/bionic:canonical-sdlc plans/one.plan.md" })).toEqual({ how: "typed-command", said: "/bionic:canonical-sdlc plans/one.plan.md" });
  expect(found({ fits: "nothing" })).toBeNull();
  expect(found({ fits: "waiting-reply", reply, said: "2", answer: "D7: 2" })).toBeNull();
  expect(found({ fits: "reply-not-shown", reply, answer: "D7: 2" })).toBeNull();
});

test("a prompt read as a reply that waits brings what was typed with the reply it answers, and one whose question did not stand before them brings none", () => {
  const reply = idOf("reply", "r1");
  const found = (typed: TypedReply): unknown => directionFoundIn({ how: "waiting-reply", typed });
  expect(found({ fits: "waiting-reply", reply, said: "2.", answer: "D7: 2" })).toEqual({ how: "waiting-reply", reply, said: "2." });
  expect(found({ fits: "reply-not-shown", reply, answer: "D7: 2" })).toBeNull();
  expect(found({ fits: "typed-command", said: "/bionic:canonical-sdlc" })).toBeNull();
  expect(found({ fits: "nothing" })).toBeNull();
});
