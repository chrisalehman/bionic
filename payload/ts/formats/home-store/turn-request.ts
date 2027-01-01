// That a turn is asked for in an idle session, and nothing more: the sentence that starts the turn is a constant of the hooks module,
// so that no file can put words into a session. The session's monitor alone writes it, and the core clears it.
import { fixedName } from "../../core/ids.ts";
import { idPart, type SingleValueFormat } from "../format.ts";
import { members, timestamp, type ValueOf } from "../shape.ts";

const shape = members({ at: timestamp });
export interface TurnRequest extends ValueOf<typeof shape> {}

export const turnRequest: SingleValueFormat<TurnRequest, "session"> = {
  form: "single-value",
  name: "turn-request",
  version: 1,
  place: { in: "state-folder", names: [fixedName("sessions"), idPart("session"), fixedName("turn-request.json")] },
  shape,
};
