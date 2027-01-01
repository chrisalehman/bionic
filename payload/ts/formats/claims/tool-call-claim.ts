// The taking up of what the event before a tool call left for that call. It is taken once, so a call that arrives a second time
// finds it taken.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead });
export interface ToolCallClaim extends ValueOf<typeof shape> {}

export const toolCallClaim: OneUseFormat<ToolCallClaim, "tool-call"> = {
  form: "one-use-file",
  name: "tool-call-claim",
  version: 1,
  place: { in: "protected-store", names: [fixedName("calls"), idPart("tool-call"), fixedName("taken.json")] },
  shape,
};
