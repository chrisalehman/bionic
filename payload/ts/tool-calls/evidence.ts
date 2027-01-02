// The handlers of evidence's tools.
import { add, addInherited } from "../operations/tools/evidence.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const evidence = {
  evidence_add: ({ given, ...called }) => add(given.kind, given.evidence, "environments" in given ? given.environments ?? [] : [], called),
  "evidence_add-inherited": ({ given: { test }, ...called }) => addInherited(test, called),
  evidence_check: NOT_BUILT,
  evidence_list: NOT_BUILT,
} as const satisfies HandlersIn<"evidence">;
