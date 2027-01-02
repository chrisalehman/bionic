// The handlers of evidence's tools.
import { add, addInherited, list } from "../operations/tools/evidence.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const evidence = {
  evidence_add: ({ given, ...called }) => add(given.kind, given.evidence, "environments" in given ? given.environments ?? [] : [], called),
  "evidence_add-inherited": ({ given: { test }, ...called }) => addInherited(test, called),
  evidence_check: NOT_BUILT,
  evidence_list: ({ given: { commit, kind, task }, ...called }) => list({ commit: commit ?? null, kind: kind ?? null, task: task ?? null }, called),
} as const satisfies HandlersIn<"evidence">;
