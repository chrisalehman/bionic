// The use of an override, which lets one refused action go on once. An override is known by the tool call that gave it and not by its
// key: the same action may be refused and opened again, and the second override has the same key as the first, which is used up.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead, overrideKey } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

/** The call is the one that went on by the override, and not the one that gave it. */
const shape = members({ ...claimHead, call, key: overrideKey });
export interface OverrideUse extends ValueOf<typeof shape> {}

/** The id is of the call the principal was asked about, which the run's record holds as how the override was given. */
export const overrideUse: OneUseFormat<OverrideUse, "tool-call"> = {
  form: "one-use-file",
  name: "override-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("overrides"), idPart("tool-call"), fixedName("used.json")] },
  shape,
};
