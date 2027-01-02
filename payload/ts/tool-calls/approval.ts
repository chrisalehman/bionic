// The handlers of approval's tools.
import { noAsker } from "../operations/opinions.ts";
import { raise, record, request, show } from "../operations/tools/approval.ts";
import type { HandlersIn } from "./handler.ts";

export const approval = {
  approval_request: ({ given, ...called }) => request(given.name, { whole: "whole" in given, keep: "keepDesign" in given ? given.keepDesign : null, amend: "amend" in given ? given.why : null }, noAsker, called),
  approval_record: ({ given: { name, undo }, ...called }) => record(name, undo === true, called),
  approval_raise: ({ given, ...called }) => raise({ ...given, adds: "adds" in given ? given.adds : null }, called),
  approval_show: ({ given: { name }, ...called }) => show(name, called),
} as const satisfies HandlersIn<"approval">;
