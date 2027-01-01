// The use of a waiting reply: what the principal answered counts once.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { claimHead } from "../parts.ts";
import { members, text, type ValueOf } from "../shape.ts";

const shape = members({ ...claimHead, said: text });
export interface ReplyUse extends ValueOf<typeof shape> {}

export const replyUse: OneUseFormat<ReplyUse, "reply"> = {
  form: "one-use-file",
  name: "reply-use",
  version: 1,
  place: { in: "protected-store", names: [fixedName("replies"), idPart("reply"), fixedName("used.json")] },
  shape,
};
