// How a run ends: what is released, what is said of it, and the stages from the merge to the archive.
import type { Id, RunName, SessionId } from "../../core/ids.ts";
import type { MaskedText } from "../../core/mask.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { Timestamp } from "../../core/time.ts";
import type { CloseOutCall } from "../../formats/claims/close-out-call.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Liveness } from "../agents/types.ts";
import type { Cause, TestRunEvidence } from "../evidence/types.ts";
import type { EntryOf } from "../run/types.ts";
import type { Approval } from "../steps/types.ts";

// ---- the release

/** What is released: a version, made of one commit of the working branch. */
export interface Release {
  readonly version: string;
  readonly commit: Id<"commit">;
  readonly branch: string;
  /** The branch it is merged into. */
  readonly into: string;
  /** The causes it is released with. */
  readonly knownLimits: readonly Cause[];
  readonly approval: Approval;
}

/** The run of the project's tests a release needs, and what it showed. */
export interface ReleaseCheck {
  readonly commit: Id<"commit">;
  readonly command: string;
  /** Null until it has been run. */
  readonly showed: TestRunEvidence | null;
}

/** The text of the release's pull request. Others read all of it, so each known secret and each mail address in it is covered. */
export interface PullRequestText {
  readonly title: MaskedText;
  readonly sections: readonly { readonly heading: MaskedText; readonly text: MaskedText }[];
}

/** A change to the words of an approved release that leaves what it contains as it was, so the approval stands. */
export interface Correction {
  readonly approved: Id<"commit">;
  readonly corrected: Id<"commit">;
  /** The files it changed, each of them a document. */
  readonly files: readonly string[];
}

// ---- the close-out

/** The parts of a close-out in the order they are done. */
export type CloseOutStage =
  | "merge" | "delivery" | "task-branches" | "worktrees" | "run-files" | "continuation" | "epic" | "steps" | "archive";

/** A close-out as the record shows it. A new call goes on from the first stage that is not done. */
export interface CloseOut {
  readonly done: readonly CloseOutStage[];
  /** The one call that closes the run out. Null where none is under way. */
  readonly underWay: { readonly call: CloseOutCall; readonly alive: Liveness } | null;
}

/** What is kept of a run that was closed. */
export interface Archive {
  readonly run: RunName;
  readonly files: readonly { readonly path: string; readonly digest: Digest }[];
}

/** The page another session goes on from: what the run's record says, and the parts only the session that writes it knows. All that is written in free words is covered. */
export interface Handoff {
  readonly from: SessionId;
  readonly at: Timestamp;
  /** Null outside a run. */
  readonly run: RunName | null;
  readonly purpose: MaskedText;
  readonly sections: readonly { readonly heading: HandoffHeading; readonly text: MaskedText }[];
}
export type HandoffHeading =
  | "summary" | "goal" | "state" | "findings" | "decisions" | "ruled-out" | "open" | "suggested-skills" | "next" | "resume";

/** Whether a closed run can be opened again. */
export type Reopening =
  | { readonly may: true; readonly closed: EntryOf<RunEntry, "run-closed"> }
  | { readonly may: false; readonly why: "not-closed" | "released" | "another-run-open" };
