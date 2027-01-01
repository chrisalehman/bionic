// The process of a session, so that any other session can ask the system whether it lives. It is a record, because a session that is
// continued has a new process and the old one's core may still be ending.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { absolutePath, members, processIdentity, timestamp, type ValueOf } from "../shape.ts";

const shape = members({ at: timestamp, core: processIdentity, harness: processIdentity, project: absolutePath });
export interface LiveSession extends ValueOf<typeof shape> {}

export const liveSession: RecordFormat<LiveSession, "session"> = {
  form: "record",
  name: "live-session",
  version: 1,
  place: { in: "home-store", names: [fixedName("sessions"), idPart("session"), fixedName("processes.jsonl")] },
  shape,
};
