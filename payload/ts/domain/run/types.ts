// What a run's log entries add up to: where it stands, what was put to the principal and answered, and what stands on it by the
// principal's direction. It is worked out again from the record each time it is asked for.
import type { Id, RunName, SessionId, TaskId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { ReplyUse } from "../../formats/claims/reply-use.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { AllowanceName, Step } from "../plan/types.ts";

/** An entry of any record: when it was added, and what it says by its kind. */
interface Logged {
  readonly at: Timestamp;
  readonly entry: { readonly kind: string };
}
/** What one kind of a record's entries says, and when it was added. It asks for a kind the record has, so a wrong one does not compile. */
export type EntryOf<Entry extends Logged, Kind extends Entry["entry"]["kind"]> =
  & { readonly at: Timestamp }
  & Omit<Extract<Entry["entry"], { readonly kind: Kind }>, "kind">;

/** The principal's choice of a setting of the plan, which stands over its header. The latest for a setting counts. */
export interface SettingChoice extends EntryOf<RunEntry, "setting-chosen"> {}
/** While it stands no task and no test run starts. */
export interface Halt extends EntryOf<RunEntry, "halt-given"> {}
export interface Instruction extends EntryOf<RunEntry, "instruction-given"> {}

/** A limit of the plan as the principal raised it. */
export interface Allowance extends EntryOf<RunEntry, "allowance-raised"> {
  readonly allowance: AllowanceName;
}

/** An approval as it was given. Whether it still counts turns on the documents as they now stand. */
export interface GivenApproval extends EntryOf<RunEntry, "approval-given"> {}
export interface EarlyApproval extends GivenApproval {
  readonly early: true;
}

/** A question that waits on the principal. A run's record and a session's hold the same. */
export interface OpenQuestion extends EntryOf<RunEntry | SessionEntry, "open-question-asked"> {}

/** A reply that was waited for. It counts once, and only where its sentence and its reply line were both found in front of the principal. */
export interface WaitingReply extends EntryOf<RunEntry, "reply-awaited"> {
  readonly shown: boolean;
  readonly used: ReplyUse | null;
}

/** A decision as it was put, and the ruling where there is one. */
export interface PutDecision extends EntryOf<RunEntry, "decision-put"> {
  readonly ruled: EntryOf<RunEntry, "decision-ruled"> | null;
}

/** What a task is in at one moment. */
export type TaskState =
  | { readonly is: "pending" }
  | { readonly is: "working"; readonly started: EntryOf<RunEntry, "task-started"> }
  | ReadyTask
  | { readonly is: "returned"; readonly started: EntryOf<RunEntry, "task-started">; readonly returned: EntryOf<RunEntry, "landing-returned"> }
  | { readonly is: "landed"; readonly landed: EntryOf<RunEntry, "landed"> }
  | { readonly is: "dropped"; readonly dropped: EntryOf<RunEntry, "task-dropped"> };

/** A task whose agent says the work is done, which waits to land. */
export interface ReadyTask {
  readonly is: "ready";
  readonly started: EntryOf<RunEntry, "task-started">;
  readonly ready: EntryOf<RunEntry, "task-ready">;
  /** The place of its entry in the record, which is its place among the tasks that wait. */
  readonly place: number;
  /** A landing that was made ready and whose end the record does not tell: the branch may have moved to its commit or not. */
  readonly prepared: EntryOf<RunEntry, "landing-prepared"> | null;
}

/**
 * What a run's entries add up to. It holds as it was recorded what a later module decides about, such as a review, and that module
 * reads it more narrowly.
 */
export interface RunState {
  readonly run: RunName;
  readonly begunAt: Timestamp;
  /** The one session that directs the run. */
  readonly orchestrator: SessionId;
  readonly step: Step;
  readonly settings: readonly SettingChoice[];

  readonly halt: Halt | null;
  /** Those that still stand. */
  readonly instructions: readonly Instruction[];
  readonly allowances: readonly Allowance[];
  readonly approvals: readonly GivenApproval[];
  readonly permissions: readonly EntryOf<RunEntry, "standing-permission-given">[];
  readonly permittedActions: readonly EntryOf<RunEntry, "action-permitted">[];
  readonly overrides: readonly EntryOf<RunEntry, "override-given">[];
  readonly waivers: readonly EntryOf<RunEntry, "waiver-given">[];

  readonly replies: ReadonlyMap<Id<"reply">, WaitingReply>;
  readonly decisions: ReadonlyMap<PutDecision["decision"], PutDecision>;
  /** Those not closed. */
  readonly questions: readonly OpenQuestion[];

  /** A task the record does not name is pending. */
  readonly tasks: ReadonlyMap<TaskId, TaskState>;

  readonly evidence: readonly EntryOf<RunEntry, "evidence-recorded">[];
  readonly walks: readonly EntryOf<RunEntry, "walk-recorded">[];
  readonly criterionTests: readonly EntryOf<RunEntry, "criterion-test-changed">[];
  readonly reviews: readonly EntryOf<RunEntry, "review-recorded">[];
  readonly findings: readonly EntryOf<RunEntry, "finding-recorded">[];
  readonly resolutions: readonly EntryOf<RunEntry, "cause-resolved">[];
  readonly opinions: readonly { readonly asked: EntryOf<RunEntry, "opinion-asked">; readonly given: EntryOf<RunEntry, "opinion-given"> | null }[];

  readonly closeOutParts: readonly EntryOf<RunEntry, "close-out-part-done">[];
  /** Null while the run is open. */
  readonly closed: EntryOf<RunEntry, "run-closed"> | null;
}

/** The run a session works on. With several, nothing is taken for the one that was meant. */
export type RunOfCall =
  | { readonly found: "one"; readonly run: RunName }
  | { readonly found: "none" }
  | { readonly found: "several"; readonly runs: readonly RunName[] };
