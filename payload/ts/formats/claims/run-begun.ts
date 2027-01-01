// The beginning of a run. Of several sessions that begin the run of one plan, the one whose file this is began it.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { claimHead } from "../parts.ts";
import { absolutePath, flag, members, text, type ValueOf } from "../shape.ts";

const shape = members({
  ...claimHead,
  /** The version of bionic that began it. */
  bionic: text,
  plan: absolutePath,
  project: absolutePath,
  recordFolder: absolutePath,
  /** An older bionic had begun a run of this plan and the principal had it begun again here, so nobody is told of the older one any more. */
  beginsAgain: flag,
});
export interface RunBegun extends ValueOf<typeof shape> {}

export const runBegun: OneUseFormat<RunBegun, "run"> = {
  form: "one-use-file",
  name: "run-begun",
  version: 1,
  place: { in: "protected-store", names: [fixedName("runs"), idPart("run"), fixedName("begun.json")] },
  shape,
};
