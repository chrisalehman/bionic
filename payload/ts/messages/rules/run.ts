// What the rules of `domain/run/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/run/rules.ts";
import type { Wordings } from "../wording.ts";

const HOW = { "read": "can be read", "absent": "is not there", "not-read": "is there and cannot be read" } as const;

export const wordings: Wordings<FactsIn<typeof rules>> = {
  "run-can-be-read": ({ run, record, plan }) =>
    `The run ${run} rests on its record, which ${HOW[record]}, and on its plan, which ${HOW[plan]}. So where the run stands is not known: it is not closed and not gone, no other run is taken in its place, and nothing was done. Restore read access to what is named here, then ask for the same again.`,
  "manual-action-says-why": ({ missing, action }) =>
    missing === "action"
      ? "Nothing was recorded: an action by hand is recorded with what was done, and that is empty. Say what was done and why."
      : `Nothing was recorded: an action by hand is recorded with why it was done, and “${action}” has no reason. Say why it was done outside bionic's tools.`,
  "approved-text-is-kept": ({ run, approved, missing }) =>
    `The run ${run} holds the principal's approval of the ${approved}, and no copy is kept of a text it was given for (${missing.join(", ")}). So no limit is read from it and nothing was done. Put the ${approved} as it stands to the principal again: approving it keeps its text.`,
};
