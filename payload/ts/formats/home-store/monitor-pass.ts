// The monitor's last pass, for a person who asks whether it runs and for Claude when passes fail. The next pass reads nothing from it. The session's monitor alone writes it.
import { fixedName } from "../../core/ids.ts";
import { idPart, type SingleValueFormat } from "../format.ts";
import { addedOrNull, listOf, maskedText, members, oneOf, processIdentity, text, timestamp, type ValueOf, wholeNumber } from "../shape.ts";

const shape = members({
  at: timestamp,
  core: processIdentity,
  tookMs: wholeNumber,
  /** What the session has to do, by the name of each pending action. It is empty where the pass failed, since what is pending is not known then. */
  pendingActions: listOf(text),
  /** Null where the pass was made to its end. */
  failed: addedOrNull(members({
    /** How many passes of this core have failed since one was made to its end, with this one. */
    passes: wholeNumber,
    why: oneOf("too-long", "fault"),
    fault: maskedText,
  })),
});
export interface MonitorPass extends ValueOf<typeof shape> {}

export const monitorPass: SingleValueFormat<MonitorPass, "session"> = {
  form: "single-value",
  name: "monitor-pass",
  version: 1,
  place: { in: "state-folder", names: [fixedName("sessions"), idPart("session"), fixedName("monitor.json")] },
  shape,
};
