// The principal's settings for the machine. One function writes them, for setup's tool and for the one that sets the share, and each
// value a tool was not given stays as it is.
import { fixedName } from "../../core/ids.ts";
import type { SingleValueFormat } from "../format.ts";
import { digest } from "../parts.ts";
import { absolutePath, amount, members, orNull, text, type ValueOf, variants, wholeNumber } from "../shape.ts";

const shape = members({
  /** The part of the machine the work may use, in percent. */
  sharePercent: wholeNumber,
  /** A part of a core may be kept back too. */
  coresKeptBack: amount,
  /** Null where nothing is sent to the principal's phone. */
  notifications: orNull(members({
    /** Where the topic is read each time something is sent. Whoever knows the topic reads what is sent, so it is never kept here. */
    topicFile: absolutePath,
    topicName: text,
    titlePrefix: text,
    /**
     * Whether a person reads the topic, which a message that went out does not show. `asked` is kept before the test message goes, so
     * that the word it carries can be judged when it is typed back; `confirmed` holds for that topic and no other.
     */
    reader: variants("is", { "asked": { topicAndWord: digest }, "confirmed": { topic: digest } }),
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
