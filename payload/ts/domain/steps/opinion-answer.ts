// What a fresh agent's words come to as a second opinion.
import type { RawText } from "../../core/calls.ts";
import { maskCommand } from "../../core/mask.ts";
import { type ModelAnswer, modelAnswerIn } from "../../formats/documents/model-answer.ts";
import type { OpinionAnswer } from "./opinions.ts";

/** On one line, and covered: it goes into the run's record and is shown, and the agent may have read a secret in the code. */
const told = (words: string): string => maskCommand({ raw: words.replace(/[\s\p{Cc}]+/gu, " ").trim() });

/** Each place in the code that it says gives already what was to be built, by file and line. Null where it names none. */
function standsIn({ searched }: ModelAnswer): string | null {
  const places = searched.flatMap(({ nearest, same }) => (same && /:[0-9]/.test(nearest) ? [told(nearest)] : []));
  return places.length === 0 ? null : places.join(" · ");
}

/** Null where no answer can be read in them. */
export function answerRead({ raw }: RawText): OpinionAnswer | null {
  const answer = modelAnswerIn(raw);
  if (answer === null) return null;
  return answer.ok ? { result: "agrees", reason: "", stands: null } : { result: "objects", reason: told(answer.reason), stands: standsIn(answer) };
}
