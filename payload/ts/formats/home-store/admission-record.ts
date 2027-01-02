// What admission control was asked and what became of it, for every session on the machine. Who is admitted is worked out from the
// order of the entries and is stored nowhere.
import { fixedName } from "../../core/ids.ts";
import type { RecordFormat } from "../format.ts";
import { agent, call, session } from "../parts.ts";
import { addedOrNull, amount, id, members, orNull, processIdentity, timestamp, type ValueOf, variants } from "../shape.ts";

const request = id("slot-request");
const room = members({
  inUse: amount,
  /** The cores there were room for. */
  capacity: amount,
});

const shape = members({
  at: timestamp,
  entry: variants("kind", {
    "slot-requested": {
      request,
      /** The start of an agent and a heavy command ask by a reservation, which lapses. A message to an agent that had ended asks for a slot at once. */
      work: variants("kind", { "agent-start": { session, call }, "agent-message": { session, call, agent }, "heavy-command": { session, call } }),
      /** The process of the harness the work runs in, which holds the slot with it. The core that asks holds nothing. */
      harness: processIdentity,
      /** The cores it is promised. */
      cores: amount,
      /** What it was decided on, and null where the cores in use could not be read: it is then let in only where nothing else is. */
      room: orNull(room),
    },
    /**
     * The room as whoever made the request saw it later, while the request waited to be let in: from here on it is decided on this, at
     * the place it had. None is added once it is let in.
     */
    "room-seen": {
      request,
      /**
       * The cores it asks to be promised from here on, for work of an unknown cost takes what each look finds free. What others were let in
       * on before this entry stays theirs. Null where the look did not say.
       */
      cores: addedOrNull(amount),
      room: orNull(room),
    },
    /** The reservation is the agent's slot from here on. Of a join and a lapse the first one stands. */
    "reservation-joined": { request, agent },
    "reservation-lapsed": { request },
    "slot-given-back": { request },
    /** The process that held the slot is gone. It is noted once, so that the system is not asked about it again. */
    "holder-dead": { request },
  }),
});
export interface AdmissionEntry extends ValueOf<typeof shape> {}

export const admissionRecord: RecordFormat<AdmissionEntry, never> = {
  form: "record",
  name: "admission-record",
  version: 1,
  place: { in: "home-store", names: [fixedName("admission"), fixedName("record.jsonl")] },
  shape,
};
