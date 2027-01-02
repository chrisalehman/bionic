// The handlers of decision's tools.
import { put, putAgain } from "../operations/tools/decision.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const decision = {
  decision_list: NOT_BUILT,
  decision_show: NOT_BUILT,
  decision_put: ({ given, ...called }) => {
    if ("again" in given) return putAgain(given.decision, called);
    const { decision: number, ...asked } = given;
    const of = number === "next" ? null : number;
    return "options" in asked ? put(of, { ...asked, form: "options", grants: asked.grants ?? [] }, called) : put(of, { ...asked, form: "yes-or-no", grants: asked.grants ?? [] }, called);
  },
  decision_rule: NOT_BUILT,
} as const satisfies HandlersIn<"decision">;
