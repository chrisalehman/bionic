// The principal's settings for the machine. Setup's tool alone writes it.
import { fixedName } from "../../core/ids.ts";
import type { SingleValueFormat } from "../format.ts";
import { digest } from "../parts.ts";
import { absolutePath, members, orNull, text, type ValueOf, wholeNumber } from "../shape.ts";

const shape = members({
  /** The part of the machine the work may use, in percent. */
  sharePercent: wholeNumber,
  coresKeptBack: wholeNumber,
  /** Null where nothing is sent to the principal's phone. */
  notifications: orNull(members({
    /** Where the topic is read each time something is sent. Whoever knows the topic reads what is sent, so it is never kept here. */
    topicFile: absolutePath,
    topicName: text,
    titlePrefix: text,
    /** The digest of the topic the principal confirmed a test message on, and null until then. */
    confirmed: orNull(digest),
  })),
});
export interface MachineSettings extends ValueOf<typeof shape> {}

export const machineSettings: SingleValueFormat<MachineSettings, never> = {
  form: "single-value",
  name: "machine-settings",
  version: 1,
  place: { in: "home-store", names: [fixedName("settings.json")] },
  shape,
};
