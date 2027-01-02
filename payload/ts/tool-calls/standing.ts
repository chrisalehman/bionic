// The handlers of standing's tools.
import { approveEarly, list, permit, rule, withdraw } from "../operations/tools/standing.ts";
import type { HandlersIn } from "./handler.ts";

export const standing = {
  standing_list: (called) => list(called),
  standing_rule: ({ given, ...called }) => rule(given, called),
  standing_permit: ({ given, ...called }) => permit(given, called),
  "standing_approve-early": ({ given: { names }, ...called }) => approveEarly(names, called),
  standing_withdraw: ({ given, ...called }) => withdraw(given, called),
} as const satisfies HandlersIn<"standing">;
