// The use of a consent that belongs to no run: it lets one action be done once.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, call });
export interface ConsentUse extends ValueOf<typeof shape> {}

export const consentUse: OneUseFormat<ConsentUse, "consent"> = {
  form: "one-use-file",
  name: "consent-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("consents"), idPart("consent"), fixedName("used.json")] },
  shape,
};
