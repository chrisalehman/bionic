// Who made a call of one of bionic's tools, and what was answered before it. The call itself names nobody, so the event before it
// writes this file under the call's id, and the tool takes its session, its caller and its run from here and from nowhere else.
import { fixedName } from "../../core/ids.ts";
import { idPart, type OneUseFormat } from "../format.ts";
import { agent, claimHead, run, session } from "../parts.ts";
import { absolutePath, listOf, members, orNull, text, type ValueOf, variants, wordedText } from "../shape.ts";

const shape = members({
  ...claimHead,
  /** Null for the main thread of the session. */
  agent: orNull(members({ id: agent, type: text })),
  /** Null for a call that belongs to no run. */
  run: orNull(run),
  tool: text,
  /** The folder the call is made in, from which it names a file. */
  folder: absolutePath,
  /** Where the principal was asked, the tool's taking up of this file is their yes to that question, so the question is always there. */
  answer: variants("is", {
    "no-objection": {},
    "question": {
      question: wordedText,
      /** The run the question said would be moved, and the session that directed it then. Null where it spoke of no such move. */
      moves: orNull(members({ run, from: session })),
    },
    "refusal": { rules: listOf(text) },
  }),
});
export interface ToolCallFile extends ValueOf<typeof shape> {}

export const toolCall: OneUseFormat<ToolCallFile, "tool-call"> = {
  form: "one-use-file",
  name: "tool-call",
  version: 1,
  place: { in: "protected-store", names: [fixedName("calls"), idPart("tool-call"), fixedName("call.json")] },
  shape,
};
