// The evidence of each test run in a worktree: what the event before the shell call saw, and what the harness reported after it.
// Whether the two together are evidence is for a rule to say.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { commit, digest, entryHead } from "../parts.ts";
import { flag, maskedText, members, orNull, text, type ValueOf, variants } from "../shape.ts";

/** The commit the worktree was at, and whether it held no uncommitted change. Null where that could not be read, which is not clean. */
const state = orNull(members({ commit, clean: flag }));

const shape = members({
  ...entryHead,
  entry: variants("kind", {
    /** The configuration is the one approved with the plan, by its digest. */
    "test-run-intended": { command: maskedText, configuration: digest, state },
    /** `ran` is the command as the harness gave it after the call, for a person to read. The exit line is null for a run that passed. */
    "test-run-reported": { passed: flag, exitLine: orNull(text), ran: maskedText, state },
  }),
});
export interface TestRunEntry extends ValueOf<typeof shape> {}

export const testRuns: RecordFormat<TestRunEntry, "worktree"> = {
  form: "record",
  name: "test-runs",
  version: 1,
  place: { in: "protected-store", names: [fixedName("worktrees"), idPart("worktree"), fixedName("test-runs.jsonl")] },
  shape,
};
