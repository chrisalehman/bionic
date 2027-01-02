// What has been shown of the work: that it passes its tests, that it does what was asked, and what its reviews found. Nothing here
// says what may happen next.
import type { Id, SessionId, ToolCallId, WorktreeId } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { Timestamp } from "../../core/time.ts";
import type { TestType } from "../../formats/documents/criteria-table.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { TestRunEntry } from "../../formats/records/test-runs.ts";
import type { NamedTest } from "../plan/criteria.ts";
import type { ReviewQuestion, Step } from "../plan/types.ts";
import type { EntryOf } from "../run/types.ts";

/** What a piece of evidence shows. Walks and reviews have entries of their own. */
export type EvidenceName =
  | "task" | "landing-check" | "full-test-run" | "criterion" | "release-check"
  /** The test files that hold to a time passed, run by themselves. */
  | "timed-test-run"
  /** A test fails that already failed before the run began. */
  | "earlier-failure"
  | "cleanup" | "temporary-files-removed" | "tasks-done"
  | "delivered" | "archived" | "deployed" | "verified" | "monitored";

export interface Evidence extends EntryOf<RunEntry, "evidence-recorded"> {
  readonly step: Step;
  readonly name: EvidenceName;
}

// ---- criteria and walks

/** How near to a person's use of the program a criterion is shown. */
export type TestTier = TestType;

/** One acceptance criterion, as the requirements and the design give it. */
export interface Criterion {
  readonly id: string;
  readonly tier: TestTier;
  /** What is done and what must then be seen. */
  readonly shows: string;
  /** Null where the criterion is shown by no test. */
  readonly test: NamedTest | null;
}

export type CriterionState =
  | { readonly is: "not-shown" }
  | { readonly is: "shown" | "failed"; readonly by: Evidence | Walk }
  | { readonly is: "waived"; readonly by: EntryOf<RunEntry, "waiver-given"> }
  /** A review found it not met, and no later review has answered that since a fix. No evidence does. */
  | { readonly is: "refuted"; readonly by: Review };

/** A recorded pass through the real program. */
export interface Walk extends EntryOf<RunEntry, "walk-recorded"> {}

// ---- reviews

export type ReviewResult = "pass" | "flag" | "fail";
/** S1 is the gravest. */
export type Severity = "S1" | "S2" | "S3" | "S4";
/** Whether a fault lies on the path a person takes. */
export type Reach = "on" | "off";

/** One reading of the work, by one question, at one commit. */
export interface Review extends EntryOf<RunEntry, "review-recorded"> {
  readonly question: ReviewQuestion;
  readonly result: ReviewResult;
  readonly findings: readonly Finding[];
  readonly causes: readonly Cause[];
}

export interface Finding extends EntryOf<RunEntry, "finding-recorded"> {
  readonly severity: Severity;
  readonly reach: Reach;
}

/** The fault behind one or more findings of a review. It counts for as much as the worst of them. */
export interface Cause {
  readonly review: Digest;
  readonly cause: number;
  readonly severity: Severity;
  readonly reach: Reach;
  /** Null until something is decided for it. */
  readonly resolution: Resolution | null;
}

export interface Resolution extends EntryOf<RunEntry, "cause-resolved"> {}

// ---- test runs

/** A run of the project's tests in a worktree: what was seen before the shell call, and what the harness reported after it. */
export interface TestRun {
  readonly worktree: WorktreeId;
  /** The session whose shell it ran in. */
  readonly session: SessionId;
  readonly call: ToolCallId;
  readonly intended: EntryOf<TestRunEntry, "test-run-intended">;
  /** Null where nothing was reported, as for a run that was sent to the background. */
  readonly reported: EntryOf<TestRunEntry, "test-run-reported"> | null;
}

/** What a test run is evidence of: that a commit passes, that it fails, or nothing. */
export type TestRunEvidence =
  | { readonly shows: "passed" | "failed"; readonly commit: Id<"commit">; readonly at: Timestamp }
  | {
    readonly shows: "nothing";
    readonly why:
      | "not-reported" | "state-not-read" | "uncommitted-change" | "other-commit" | "other-configuration"
      /** A pass, in a session whose shell has shown no failure, or has shown that it loses one. */
      | "no-shown-failure" | "failing-command-passed";
  };

/** Whether the session's shell has been seen to report a command that failed. In a session where it has not, no pass counts. */
export type ShownFailure =
  | { readonly session: SessionId; readonly shown: true; readonly by: "failed-call" | "failing-command"; readonly call: ToolCallId }
  | { readonly session: SessionId; readonly shown: false; readonly why: "none-seen" | "failing-command-passed" };

/** What the project's whole test command showed at one commit. */
export interface FullTestRun {
  readonly commit: Id<"commit">;
  readonly at: Timestamp;
  readonly passed: boolean;
}
