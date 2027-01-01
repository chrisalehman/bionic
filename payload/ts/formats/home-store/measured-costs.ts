// What the work cost the machine, as measured when it was over, for every project on the machine. What the next piece of work is
// promised, and by how much all promises are raised, is worked out from these entries and is stored nowhere.
import { fixedName } from "../../core/ids.ts";
import type { RecordFormat } from "../format.ts";
import { agent } from "../parts.ts";
import { absolutePath, amount, flag, id, maskedText, members, orNull, timestamp, type ValueOf, variants, wholeNumber } from "../shape.ts";

const shape = members({
  /** When the measured work was over. */
  at: timestamp,
  entry: variants("kind", {
    "command-measured": {
      project: id("project"),
      /** What the command is known by from one run to the next: a test file's name, or the words that stand for the command. */
      key: maskedText,
      /** Git's id of the test file as it ran, and null where the key names no file. */
      fileVersion: orNull(id("blob")),
      seconds: wholeNumber,
      /** A run that failed may have stopped early, so it sets no fastest time. */
      passed: flag,
      /** The cores in use as it was let in, and null where they could not be read. */
      inUse: orNull(amount),
      /** The cores it used, and null for a run of every test, which would raise what one file is promised. */
      cores: orNull(amount),
    },
    /** The cores an agent's commands were promised, spread over the seconds from its start to its landing. */
    "agent-measured": { agent, plan: absolutePath, cores: amount, seconds: wholeNumber },
    /** What the promises showed as. Each is in cores, and `factor` is what they had been raised by. */
    "promises-measured": { promised: amount, inUse: amount, withoutBionic: amount, factor: amount },
    /** What the machine had in use while bionic had let nothing in. */
    "cores-without-bionic": { cores: amount },
    "memory-without-bionic": { percent: wholeNumber },
  }),
});
export interface MeasuredCost extends ValueOf<typeof shape> {}

export const measuredCosts: RecordFormat<MeasuredCost, never> = {
  form: "record",
  name: "measured-costs",
  version: 1,
  place: { in: "home-store", names: [fixedName("admission"), fixedName("costs.jsonl")] },
  shape,
};
