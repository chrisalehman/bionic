// What a tool says of its own call before the principal is asked about it: why it would do nothing, so that no yes is asked for what the
// tool then refuses, and what their question shows beside the arguments. A tool without a line here has nothing to say before.
import type { BeforeAsking, CallToCome, ToolToCome } from "../operations/caller.ts";
import { beforeRule } from "../operations/tools/agent-work.ts";
import { beforeRaise, beforeRecord } from "../operations/tools/approval.ts";
import { refusalsOfCorrection, refusalsOfWaiver } from "../operations/tools/criterion.ts";
import { beforeOverride } from "../operations/tools/override.ts";
import { beforeRemoval } from "../operations/tools/removal.ts";
import { beforeDependency, beforeSetup } from "../operations/tools/setup.ts";
import { refusalsOfPermit, refusalsOfRuling, refusalsOfWithdrawal } from "../operations/tools/standing.ts";
import { readEnvironment } from "../system/environment.ts";
import { removalWantedOf } from "./removal.ts";
import { wantedOf } from "./setup.ts";
import { type GivenTo, isToolName, readCall, type ToolName } from "./table.ts";

type Before<Given> = (given: Given, call: CallToCome) => Promise<BeforeAsking>;
export const BEFORE: { readonly [Name in ToolName]?: Before<GivenTo[Name]> } = {
  agent_rule: ({ agent }, call) => beforeRule(agent, call),
  approval_record: async ({ name, undo }, call) => ({ refusals: await beforeRecord(name, undo === true, call), shows: [] }),
  approval_raise: async (given, call) => ({ refusals: await beforeRaise({ ...given, adds: null }, call), shows: [] }),
  override_request: ({ key }, call) => beforeOverride(key, call),
  standing_rule: async (given, call) => ({ refusals: await refusalsOfRuling(given, call), shows: [] }),
  standing_permit: async (given, call) => ({ refusals: await refusalsOfPermit(given, call), shows: [] }),
  standing_withdraw: async (given, call) => ({ refusals: await refusalsOfWithdrawal(given, call), shows: [] }),
  "criterion_set-test": async ({ criterion, test, why }, call) => ({ refusals: await refusalsOfCorrection(criterion, test, why, call), shows: [] }),
  criterion_waive: async ({ criterion, why }, call) => ({ refusals: await refusalsOfWaiver(criterion, why, call), shows: [] }),
  setup_run: (given, call) => beforeSetup(wantedOf(given), readEnvironment(), call),
  setup_dependency: ({ name }, call) => beforeDependency(name, readEnvironment(), call),
  setup_remove: (given, call) => beforeRemoval(removalWantedOf(given), readEnvironment(), call),
};
const NOTHING: BeforeAsking = { refusals: [], shows: [] };

/** What the line of a call's tool says of it. A call whose arguments cannot be read is answered with that by its tool. */
export const saysBefore: ToolToCome["beforeQuestion"] = ({ tool, arguments: given }, call) => (isToolName(tool) ? saidOf(tool, given, call) : Promise.resolve(NOTHING));
async function saidOf<Name extends ToolName>(tool: Name, given: Parameters<typeof readCall>[1], call: CallToCome): Promise<BeforeAsking> {
  const [before, read] = [BEFORE[tool], readCall(tool, given)];
  return before === undefined || !read.ok ? NOTHING : before(read.value, call);
}
