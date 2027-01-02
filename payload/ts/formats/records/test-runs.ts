// The evidence of each test run in a worktree: what the event before the shell call saw, and what the harness reported after it.
// Whether the two together are evidence is for a rule to say.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { call, commit, digest, entryHead } from "../parts.ts";
import { addedOrNull, flag, maskedText, members, orNull, text, type ValueOf, variants } from "../shape.ts";

/** The commit the worktree was at, and whether it held no uncommitted change. Null where that could not be read, which is not clean. */
const state = orNull(members({ commit, clean: flag }));

const shape = members({
  ...entryHead,
  /** The shell call the run was typed in. The two entries of one run are joined by it and by nothing else, so it is never null. */
  call,
  entry: variants("kind", {
    /**
     * The configuration is the one approved with the plan, by its digest. `typed` is the digest of the command as it was typed: the text
     * kept covers each long hexadecimal number, so two commands that name different commits read alike in it.
     */
    "test-run-intended": { command: maskedText, typed: addedOrNull(digest), configuration: digest, state },
    /** `ran` is the command as the harness gave it after the call, for a person to read. */
    "test-run-reported": { report: variants("as", { passed: {}, failed: { exitLine: text } }), ran: maskedText, state },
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
