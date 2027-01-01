// The cores in use as last measured. The core's faster timer alone writes it, and anyone can measure it again.
import { fixedName } from "../../core/ids.ts";
import type { SingleValueFormat } from "../format.ts";
import { amount, members, timestamp, type ValueOf } from "../shape.ts";

const shape = members({ at: timestamp, cores: amount, overSeconds: amount });
export interface CoresInUse extends ValueOf<typeof shape> {}

export const coresInUse: SingleValueFormat<CoresInUse, never> = {
  form: "single-value",
  name: "cores-in-use",
  version: 1,
  place: { in: "home-store", names: [fixedName("admission"), fixedName("cores-in-use.json")] },
  shape,
};
