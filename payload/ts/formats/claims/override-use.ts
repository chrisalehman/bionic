// The use of an override, which lets one refused action go on once.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead, overrideKey } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, call, key: overrideKey });
export interface OverrideUse extends ValueOf<typeof shape> {}

export const overrideUse: OneUseFormat<OverrideUse, "override"> = {
  form: "one-use-file",
  name: "override-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("overrides"), idPart("override"), fixedName("used.json")] },
  shape,
};
