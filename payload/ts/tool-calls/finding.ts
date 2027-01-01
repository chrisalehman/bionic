// The handlers of finding's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const finding = {
  finding_resolve: NOT_BUILT,
  finding_link: NOT_BUILT,
  finding_sentence: NOT_BUILT,
  finding_list: NOT_BUILT,
} as const satisfies HandlersIn<"finding">;
