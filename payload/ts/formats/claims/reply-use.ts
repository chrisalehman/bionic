// The use of a waiting reply: what the principal answered counts once. It lies under the run whose record holds the waiting reply, so
// that no reply of another run can use it up.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { call, claimHead } from "../parts.ts";
import { members, orNull, text, type ValueOf } from "../shape.ts";

const shape = members({
  ...claimHead,
  /** The tool call that gave the answer on the principal's yes at the permission prompt, and null where the principal typed it. */
  call: orNull(call),
  said: text,
});
export interface ReplyUse extends ValueOf<typeof shape> {}

export const replyUse: OneUseFormat<ReplyUse, "run" | "reply"> = {
  form: "one-use-file",
  name: "reply-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("runs"), idPart("run"), fixedName("replies"), idPart("reply"), fixedName("used.json")] },
  shape,
};
