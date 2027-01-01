// The rules on what has happened in a run, which run a session works on, and what stands on the run by the principal's direction.
import type { RunName } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { GivenApproval } from "./types.ts";

/** How the two files an open run rests on were read. A run that has begun has a record, so one that is absent was lost. */
export interface ReadingOfRun {
  readonly run: RunName;
  readonly record: "read" | "absent" | "not-read";
  readonly plan: "read" | "not-read";
}
type ReadingFacts = { readonly run: string; readonly record: ReadingOfRun["record"]; readonly plan: ReadingOfRun["plan"] };

const runCanBeRead = refuses({
  name: "run-can-be-read",
  decides: "What rests on a run waits until its record and its plan can be read: a run that cannot be read is neither closed nor gone.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, record, plan }: ReadingOfRun): ReadingFacts | null => (record === "read" && plan === "read" ? null : { run, record, plan }),
});

const isBlank = (words: string): boolean => words.trim() === "";

const manualActionSaysWhy = refuses({
  name: "manual-action-says-why",
  decides: "Something done outside bionic's tools is recorded with what was done and why it was done so.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ action, reason }: { readonly action: string; readonly reason: string }): { readonly missing: "action" | "reason"; readonly action: string } | null => {
    if (isBlank(action)) return { missing: "action", action };
    // A lone hyphen stands for no reason in the lists of bionic, so it is none here.
    return isBlank(reason) || reason === "-" ? { missing: "reason", action } : null;
  },
});

/** An approval and the digests of the documents that bionic holds a copy of. */
export interface ApprovedText {
  readonly run: RunName;
  readonly approval: GivenApproval;
  readonly kept: ReadonlySet<Digest>;
}

const approvedTextIsKept = refuses({
  name: "approved-text-is-kept",
  decides: "A limit is read from the text the principal approved, and where no copy of that text is kept it is read from nothing else.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ run, approval, kept }: ApprovedText): { readonly run: string; readonly approved: string; readonly missing: readonly string[] } | null => {
    const missing = approval.documents.filter((document) => !kept.has(document));
    return missing.length === 0 ? null : { run, approved: approval.of, missing };
  },
});

export const rules = [runCanBeRead, manualActionSaysWhy, approvedTextIsKept] as const;
