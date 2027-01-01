// The use of a stop request: its agent was told of it, once.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { agent, claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, agent });
export interface StopRequestUse extends ValueOf<typeof shape> {}

export const stopRequestUse: OneUseFormat<StopRequestUse, "stop-request"> = {
  form: "one-use-file",
  name: "stop-request-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("stop-requests"), idPart("stop-request"), fixedName("used.json")] },
  shape,
};
