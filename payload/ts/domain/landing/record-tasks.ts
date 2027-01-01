// The rules on a task whose work is a record and no commit: a review, a walk, a check, a document. It lands at the head of the working
// branch once its record is there and what it is for was recorded. Whether the record is a file, is no link and lies in a record folder is
// for the rules on evidence to say.
import type { Id, TaskId } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import { type HeadState, isPassedOrReleasedOver } from "../evidence/test-runs.ts";
import type { ReviewQuestion, TaskKind } from "../plan/types.ts";

type Commit = Id<"commit">;
interface OfTask {
  readonly task: TaskId;
}
interface OfKind extends OfTask {
  readonly kind: TaskKind;
}

type HasWorktree = { readonly task: string; readonly worktree: string };
export const recordTaskHasNoWorktree = refuses({
  name: "record-task-has-no-worktree",
  decides: "A task with a worktree, or whose files are code, lands by its commits and never by its record.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, worktree, writesCode }: OfTask & { readonly worktree: string | null; readonly writesCode: boolean }): HasWorktree | null =>
    (worktree === null && !writesCode ? null : { task, worktree: worktree ?? "" }),
});

type Records = { readonly task: string; readonly records: readonly string[] };
export const taskNamesItsOneRecord = refuses({
  name: "task-names-its-one-record",
  decides: "The plan names the one record a task leaves: as its artifact, or else as the only record among its files.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, artifact, records }: Records & OfTask & { readonly artifact: string | null }): Records | null => (artifact !== null || records.length === 1 ? null : { task, records }),
});

type NotCovered = { readonly task: string; readonly head: string; readonly questions: readonly string[] };
export const reviewTaskCoversTheHead = refuses({
  name: "review-task-covers-the-head",
  decides: "A review of the working branch as it stands lands once each question it is dealt was answered for the branch's head.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, head, notCovered }: OfTask & { readonly head: Commit; /** Empty for a task that is no such review. */ readonly notCovered: readonly ReviewQuestion[] }): NotCovered | null =>
    (notCovered.length === 0 ? null : { task, head, questions: notCovered }),
});

interface OfRecord {
  readonly record: string;
  readonly isRecorded: boolean;
}
type NoReview = { readonly task: string; readonly record: string };
export const reviewTaskHasItsReview = refuses({
  name: "review-task-has-its-review",
  decides: "A review task lands once the review its record holds was recorded: a file alone is no review.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, kind, record, isRecorded }: OfKind & OfRecord): NoReview | null => (kind === "review" && !isRecorded ? { task, record } : null),
});

type NoWalk = { readonly task: string; readonly record: string; readonly isRecorded: boolean };
/** A plan that names no criterion asks nothing of its walk but that it was recorded. */
export const walkTaskHasItsWalk = refuses({
  name: "walk-task-has-its-walk",
  decides: "The task of the walk lands once the walk was recorded and a criterion of the run stands as shown.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (
    { task, isTheWalk, record, isRecorded, criteria, shown }: OfTask & OfRecord & { readonly isTheWalk: boolean; /** How many criteria the run has, and of how many something was shown. */ readonly criteria: number; readonly shown: number },
  ): NoWalk | null => (isTheWalk && (!isRecorded || (criteria > 0 && shown === 0)) ? { task, record, isRecorded } : null),
});

type NoFullRun = { readonly task: string; readonly head: string };
/** A run that failed at the head itself is a result as well: the check was made, and what failed in it is for other tasks to mend. */
export const testTaskWaitsForAFullTestRun = refuses({
  name: "test-task-waits-for-a-full-test-run",
  decides: "A task that is a check of the whole work lands once a full test run has a result for the head of the working branch.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, kind, head, state }: OfKind & { readonly head: Commit; readonly state: HeadState }): NoFullRun | null =>
    (kind !== "test" || isPassedOrReleasedOver(state.is) || (state.is === "failed" && state.run.commit === head) ? null : { task, head }),
});

type NoReviews = { readonly task: string; readonly release: string; readonly branch: string; readonly missing: number };
export const integrationTaskWaitsForTheReviews = refuses({
  name: "integration-task-waits-for-the-reviews",
  decides: "The task that brings the work together lands once the release's entry on the working branch lists every review and waiver of the run, for what is put to merge carries that entry.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (
    { task, kind, release, branch, missing }: OfKind & { readonly release: string; readonly branch: string; /** How many of them the entry leaves out. */ readonly missing: number },
  ): NoReviews | null => (kind === "integrate" && missing > 0 ? { task, release, branch, missing } : null),
});

export const recordTaskRules = [
  recordTaskHasNoWorktree, taskNamesItsOneRecord, reviewTaskCoversTheHead, reviewTaskHasItsReview, walkTaskHasItsWalk, testTaskWaitsForAFullTestRun, integrationTaskWaitsForTheReviews,
] as const;
