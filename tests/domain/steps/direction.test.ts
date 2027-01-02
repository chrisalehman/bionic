// Where the principal's direction is made from: a call they were asked about, and nothing else a call can say.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { directionFoundIn } from "../../../payload/ts/domain/steps/direction.ts";
import { idOf } from "../../formats/samples.ts";

test("a call that was asked about, and then ran, brings the principal's yes, and any other brings no word of theirs", () => {
  const call = idOf("tool-call", "toolu_1");
  const found = (answer: Parameters<typeof directionFoundIn>[0]["answer"]): unknown => directionFoundIn({ how: "permission-prompt", call, answer });
  expect(found({ is: "question", moves: null, question: "Do this on your word?" })).toEqual({ how: "permission-prompt", call });
  expect(found({ is: "no-objection" })).toBeNull();
  expect(found({ is: "refusal", rules: ["tool-is-for-its-caller"] })).toBeNull();
});
