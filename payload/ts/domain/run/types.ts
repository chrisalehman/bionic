// What a run's log entries add up to: where it stands, what was put to the principal and answered, and what stands on it by the
// principal's direction. It is worked out again from the record each time it is asked for.
import type { AgentId, Id, RunName, SessionId, TaskId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { ReplyUse } from "../../formats/claims/reply-use.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { AllowanceName, Step } from "../plan/types.ts";

/** An entry of any record: when it was added, and what it says by its kind. */
export interface Logged {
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
/** An instruction binds until it is taken back. The direction is null where the orchestrator gave it itself. */
export interface Instruction extends EntryOf<RunEntry, "instruction-given"> {
  /** The agents that have it from here on. */
  readonly shownTo: ReadonlySet<AgentId>;
  /** Where what it asks was done. It binds all the same. */
  readonly settled: EntryOf<RunEntry, "instruction-ended"> | null;
}
/** One that binds nobody any more. */
export interface InstructionTakenBack extends Instruction {
  readonly withdrawn: EntryOf<RunEntry, "instruction-ended">;
}

/** A limit of the plan as the principal raised it. */
export interface Allowance extends EntryOf<RunEntry, "allowance-raised"> {
  readonly allowance: AllowanceName;
}

/** A change that landed though a second opinion objects to it. What it says stands with the opinion. */
export interface LandingObjection extends EntryOf<RunEntry, "landing-objected-to"> {
  /** The task that is to answer it. Null while it was given to none. */
  readonly givenTo: EntryOf<RunEntry, "objection-given-to-task"> | null;
}

/** An approval as it was given. Whether it still counts turns on the documents as they now stand. */
export interface GivenApproval extends EntryOf<RunEntry, "approval-given"> {}
export interface EarlyApproval extends GivenApproval {
  readonly early: true;
}

/** A question that waits on the principal. A run's record and a session's hold the same. */
export interface OpenQuestion extends EntryOf<RunEntry | SessionEntry, "open-question-asked"> {}
/** One of a run, whose record also keeps what it is about. */
export interface RunQuestion extends EntryOf<RunEntry, "open-question-asked"> {}

/** A reply that was waited for. It counts once, and only where its sentence and its reply line were both found in front of the principal. */
export interface WaitingReply extends EntryOf<RunEntry, "reply-awaited"> {
  /** The one its question was put in. */
  readonly session: SessionId;
  readonly shown: boolean;
  readonly used: ReplyUse | null;
}

/** One time a decision was put, and the ruling on it where there is one. A ruling of the orchestrator's own has no direction. */
export interface Putting extends EntryOf<RunEntry, "decision-put"> {
  readonly ruled: EntryOf<RunEntry, "decision-ruled"> | null;
}
/** A decision as it was put the last time, with each time before it in their order. */
export interface PutDecision extends Putting {
  /** False for one that the orchestrator ruled by itself and never put to the principal. Its question is then the cause it ruled on. */
  readonly isAsked: boolean;
  readonly earlier: readonly Putting[];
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
  /** Its place among the tasks that wait, counted over all the entries that said a task was ready. Said again while it waits, it keeps its place. */
  readonly place: number;
  /** A landing that was made ready and whose end the record does not tell: the branch may have moved to its commit or not. */
  readonly prepared: EntryOf<RunEntry, "landing-prepared"> | null;
}

/** An entry that changed nothing, so that nobody takes it for something that stands. */
export interface NotCounted {
  readonly entry: RunEntry;
  /**
   * `names-nothing`: it ends, answers or goes on with something the record does not hold. `not-known`: no step or no limit has that
   * name. `reply-not-shown`: its direction is a reply that the record does not hold to have waited in front of the principal.
   * `not-at-the-prompt`: a reply raises what the live runs may spend, which only a yes at the permission prompt does.
   * `stands-already`: the decision is ruled, the task has landed, another session has taken the run up, or the instruction has its home,
   * or its number is another's.
   */
  readonly why: "names-nothing" | "not-known" | "reply-not-shown" | "not-at-the-prompt" | "stands-already";
}

/**
 * What a run's entries add up to. It holds as it was recorded what a later module decides about, such as a review, and that module
 * reads it more narrowly.
 */
export interface RunState {
  readonly run: RunName;
  readonly begunAt: Timestamp;
  /** The one session that directs the run. Null where the record names none, and then nobody does. */
  readonly orchestrator: SessionId | null;
  /** Each time a session took the run up, in the order of the record. The last of them directs it. */
  readonly takenUp: readonly EntryOf<RunEntry, "orchestrator-named">[];
  readonly step: Step;
  readonly settings: readonly SettingChoice[];

  readonly halt: Halt | null;
  /** Those not taken back, settled ones among them. */
  readonly instructions: readonly Instruction[];
  readonly instructionsTakenBack: readonly InstructionTakenBack[];
  /** The principal's rulings on what no decision asked, those not taken back. They stand while the run is open. */
  readonly standingRulings: readonly EntryOf<RunEntry, "standing-ruling-given">[];
  readonly allowances: readonly Allowance[];
  readonly approvals: readonly GivenApproval[];
  readonly permissions: readonly EntryOf<RunEntry, "standing-permission-given">[];
  readonly permittedActions: readonly EntryOf<RunEntry, "action-permitted">[];
  readonly overrides: readonly EntryOf<RunEntry, "override-given">[];
  readonly waivers: readonly EntryOf<RunEntry, "waiver-given">[];

  readonly replies: ReadonlyMap<Id<"reply">, WaitingReply>;
  readonly decisions: ReadonlyMap<PutDecision["decision"], PutDecision>;
  /** Those not closed. */
  readonly questions: readonly RunQuestion[];

  /** A task the record does not name is pending. */
  readonly tasks: ReadonlyMap<TaskId, TaskState>;

  readonly planChanges: readonly EntryOf<RunEntry, "plan-changed">[];
  readonly evidence: readonly EntryOf<RunEntry, "evidence-recorded">[];
  readonly walks: readonly EntryOf<RunEntry, "walk-recorded">[];
  readonly criterionTests: readonly EntryOf<RunEntry, "criterion-test-changed">[];
  readonly reviews: readonly EntryOf<RunEntry, "review-recorded">[];
  readonly findings: readonly EntryOf<RunEntry, "finding-recorded">[];
  readonly resolutions: readonly EntryOf<RunEntry, "cause-resolved">[];
  readonly causeLinks: readonly EntryOf<RunEntry, "cause-linked">[];
  readonly causeSentences: readonly EntryOf<RunEntry, "cause-sentence-given">[];
  readonly diagnoses: readonly EntryOf<RunEntry, "diagnosis-recorded">[];
  readonly opinions: readonly { readonly asked: EntryOf<RunEntry, "opinion-asked">; readonly given: EntryOf<RunEntry, "opinion-given"> | null; /** Why the text stands over what it says. */ readonly kept: EntryOf<RunEntry, "opinion-kept"> | null }[];
  /** In the order the changes landed in. A landing has one or none. */
  readonly landingObjections: readonly LandingObjection[];

  readonly pendingActionsTold: readonly EntryOf<RunEntry, "pending-action-told">[];
  /** The latest for each action and what it is about. It holds while the facts are those of its digest. */
  readonly pendingActionsAcknowledged: readonly EntryOf<RunEntry, "pending-action-acknowledged">[];
  readonly notifications: readonly EntryOf<RunEntry, "notification-sent">[];
  /** In the order of the record. The run is gone on with from the last. */
  readonly handoffs: readonly EntryOf<RunEntry, "handoff-written">[];
  /** The commits none of bionic's rules was asked about, without each that an action by hand has named since, in the order they were found. */
  readonly unadmittedCommits: readonly Id<"commit">[];

  readonly closeOutParts: readonly EntryOf<RunEntry, "close-out-part-done">[];
  readonly closeOutCallsEnded: readonly EntryOf<RunEntry, "close-out-call-ended">[];
  /** Null while the run is open. */
  readonly closed: EntryOf<RunEntry, "run-closed"> | null;

  /** In the order of the record. */
  readonly notCounted: readonly NotCounted[];
}

/** What of a run's state says which session directs it and whether it is open. */
export interface DirectedRun extends Pick<RunState, "run" | "orchestrator" | "closed"> {}

/** Who makes a call, as far as its run turns on that. */
export type CallBy =
  /** The main thread of a session, or an agent on no list, which has no run but its session's. */
  | {
    readonly by: "session";
    readonly session: SessionId;
    /** The run the session's record names last. */
    readonly last: RunName | null;
    readonly runs: readonly DirectedRun[];
  }
  /** The run its entry names, and null where that names none. */
  | { readonly by: "agent"; readonly entryRun: RunName | null };

/**
 * The run a call belongs to or a reading is about. With several, nothing is taken for the one that was meant. One that is found may be
 * closed, so this says nothing of whether the session directs an open run.
 */
export type RunOfCall =
  | { readonly found: "one"; readonly run: RunName }
  | { readonly found: "none" }
  | { readonly found: "several"; readonly runs: readonly RunName[] };

/** A run of the project, as a session could be told of it. */
export interface SeenRun extends DirectedRun {
  readonly lastEntryAt: Timestamp;
}
/** What a session could be told of the project's runs. */
export interface RunsSeen {
  readonly session: SessionId;
  /** Whether bionic is active in it. */
  readonly active: boolean;
  /** The closed ones may stand among them. Nothing is told of those. */
  readonly runs: readonly SeenRun[];
  /** The sessions known to live. One that is not known to is not among them. */
  readonly living: ReadonlySet<SessionId>;
  readonly now: Timestamp;
}
