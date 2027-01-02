// What a tool says of its own call before the principal is asked about it: why it would do nothing, so that no yes is asked for what the
// tool then refuses, and what their question shows beside the arguments. A tool without a line here has nothing to say before.
import type { BeforeAsking, CallToCome } from "../operations/caller.ts";
import { beforeRaise, beforeRecord } from "../operations/tools/approval.ts";
import type { GivenTo, ToolName } from "./table.ts";

type Before<Given> = (given: Given, call: CallToCome) => Promise<BeforeAsking>;
export const BEFORE: { readonly [Name in ToolName]?: Before<GivenTo[Name]> } = {
  approval_record: async ({ name, undo }, call) => ({ refusals: await beforeRecord(name, undo === true, call), shows: [] }),
  approval_raise: async (given, call) => ({ refusals: await beforeRaise({ ...given, adds: null }, call), shows: [] }),
};
