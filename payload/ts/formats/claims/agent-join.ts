// The claim of an agent entry. An entry is made under the id of the tool call that starts the agent, before the harness gives the
// agent an id of its own, and the one agent that claims it is the agent it is of.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { agent, claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, agent });
export interface AgentJoin extends ValueOf<typeof shape> {}

export const agentJoin: OneUseFormat<AgentJoin, "tool-call"> = {
  form: "one-use-file",
  name: "agent-join",
  version: 1,
  place: { in: "protected-store", names: [fixedName("agents"), idPart("tool-call"), fixedName("joined.json")] },
  shape,
};
