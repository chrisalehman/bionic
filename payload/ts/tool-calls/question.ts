// The handlers of question's tools.
import { close, list } from "../operations/tools/question.ts";
import type { HandlersIn } from "./handler.ts";

export const question = {
  question_list: ({ given, ...called }) => list(given.holding === true, called),
  question_close: ({ given: { question: which, why }, ...called }) => close(which, why, called),
} as const satisfies HandlersIn<"question">;
