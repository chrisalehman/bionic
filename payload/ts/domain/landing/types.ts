// How a task's work reaches the working branch, and whether that branch still passes.
import type { RawText } from "../../core/calls.ts";
import type { Id, TaskId, WorktreeId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { FullTestRun } from "../evidence/types.ts";
import type { ReadyTask } from "../run/types.ts";

/** A task that waits to land, with the worktree its work is in. */
export interface QueuedTask extends ReadyTask {
  readonly task: TaskId;
  readonly worktree: WorktreeId;
}

/** The tasks of one run that wait to land. The first is the one whose landing is under way or comes next. */
export type LandingQueue = readonly QueuedTask[];

/** The run of the project's tests a landing needs: this command, to the letter, in this worktree, at this commit. */
export interface LandingCheck {
  readonly task: TaskId;
  readonly worktree: WorktreeId;
  /** The commit that joins the task's work and the head of the working branch. */
  readonly commit: Id<"commit">;
  readonly command: string;
}

/**
 * How a merge ended. It was made, or git refused it: a conflict and a merge that never began are both refusals, and what state they
 * left is asked of git afterwards.
 */
export type MergeEnding =
  | { readonly ending: "made"; readonly commit: Id<"commit"> }
  | { readonly ending: "refused"; readonly printed: RawText };

/** The state a worktree is in with regard to a merge. */
export type MergeStatus =
  | { readonly underWay: false }
  | { readonly underWay: true; readonly conflicts: readonly ConflictedFile[] };

export interface ConflictedFile {
  readonly path: string;
  /** The command that makes the file, for one that is made from others. Null where somebody has to settle it. */
  readonly madeBy: string | null;
}

/** The move of the working branch to a checked commit. It is made only while the branch is still at the head that was checked. */
export interface BranchMove {
  readonly branch: string;
  readonly from: Id<"commit">;
  readonly to: Id<"commit">;
}

/** Whether the project's whole test command is to be run on the working branch now. */
export type FullTestRunDue =
  | {
    readonly due: true; readonly commit: Id<"commit">; readonly command: string; readonly last: FullTestRun | null;
    /** As much has landed as the plan has land between two such runs, or there is nothing else to do. */
    readonly because: "landings" | "nothing-else";
    /** The commits of the branch since the last one a full test run gave a result for. Null where git did not say, which is no reason to wait. */
    readonly landed: number | null;
  }
  /**
   * It ran on the branch's head, one is under way, nothing that counts has landed since, or the plan has it run later or not at all, or
   * the project has no command for one.
   */
  | { readonly due: false; readonly why: "ran-here" | "under-way" | "no-landing-since" | "later" | "never" | "no-command" }
  /** Git did not list what landed. */
  | { readonly due: "not-known" }
  /** Git could not be asked of the branch at all, so one may even be under way. */
  | { readonly due: "not-asked"; readonly why: string };

/** The working branch here and at the code host. */
export interface CodeHostCopy {
  readonly branch: string;
  readonly here: Id<"commit">;
  /** Null where the code host has no such branch. */
  readonly there: Id<"commit"> | null;
  readonly readAt: Timestamp;
}
