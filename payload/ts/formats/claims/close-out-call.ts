// A call of the close-out. One call at a time closes a run out. Where the core that runs it is gone, the next call claims the next count.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead } from "../parts.ts";
import { members, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, call });
export interface CloseOutCall extends ValueOf<typeof shape> {}

/** The id of the kind `close-out` is the count of the call in its run, from 1. */
export const closeOutCall: OneUseFormat<CloseOutCall, "run" | "close-out"> = {
  form: "one-use-file",
  name: "close-out-call",
  version: 1,
  place: { in: "protected-store", names: [fixedName("runs"), idPart("run"), fixedName("close-out"), idPart("close-out"), fixedName("call.json")] },
  shape,
};
