// The handlers of evidence's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const evidence = {
  evidence_add: NOT_BUILT,
  "evidence_add-inherited": NOT_BUILT,
  evidence_check: NOT_BUILT,
  evidence_list: NOT_BUILT,
} as const satisfies HandlersIn<"evidence">;
