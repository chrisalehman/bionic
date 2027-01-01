// The use of a stop request for an agent that is on no agent list: the orchestrator's word lets one stop of it go on, once. A request
// to stop an agent that is on the list is not used up. The use lies under the session whose record holds the request, so that no
// request of another session can use it up.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { agent, call, claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

/** The call is the one that stops the agent. */
const shape = members({ ...claimHead, call, agent });
export interface StopRequestUse extends ValueOf<typeof shape> {}

export const stopRequestUse: OneUseFormat<StopRequestUse, "session" | "stop-request"> = {
  form: "one-use-file",
  name: "stop-request-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("sessions"), idPart("session"), fixedName("stop-requests"), idPart("stop-request"), fixedName("used.json")] },
  shape,
};
