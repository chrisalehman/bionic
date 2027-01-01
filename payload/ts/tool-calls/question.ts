// The handlers of question's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const question = {
  question_list: NOT_BUILT,
  question_close: NOT_BUILT,
} as const satisfies HandlersIn<"question">;
