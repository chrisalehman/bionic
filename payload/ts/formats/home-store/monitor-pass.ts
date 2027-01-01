// The monitor's last pass, for a person who asks whether it runs. The next pass reads nothing from it. The session's monitor alone writes it.
import { fixedName } from "../../core/ids.ts";
import { idPart, type SingleValueFormat } from "../format.ts";
import { listOf, members, processIdentity, text, timestamp, type ValueOf, wholeNumber } from "../shape.ts";

const shape = members({
  at: timestamp,
  core: processIdentity,
  tookMs: wholeNumber,
  /** What the session has to do, by the name of each pending action. */
  pendingActions: listOf(text),
});
export interface MonitorPass extends ValueOf<typeof shape> {}

export const monitorPass: SingleValueFormat<MonitorPass, "session"> = {
  form: "single-value",
  name: "monitor-pass",
  version: 1,
  place: { in: "state-folder", names: [fixedName("sessions"), idPart("session"), fixedName("monitor.json")] },
  shape,
};
