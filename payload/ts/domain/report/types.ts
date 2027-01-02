// What a person is shown of a run. Nothing is decided here: each value is one another module worked out.
import type { AgentId, Id, RunName, TaskId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { TaskStart } from "../admission/types.ts";
import type { AgentEntry, AgentList, JoinedAgentEntry } from "../agents/types.ts";
import type { Cause, CriterionState, FullTestRun } from "../evidence/types.ts";
import type { FullTestRunDue, LandingQueue } from "../landing/types.ts";
import type { Goal, RunDocument, Step } from "../plan/types.ts";
import type { Halt, NotCounted, OpenQuestion, TaskState } from "../run/types.ts";
import type { QuestionWait, StepCondition } from "../steps/types.ts";

/**
 * An agent of the run whose start was joined to no entry of its own. Whatever needs an identity is refused it, so it is stopped and its
 * work is started again. `stop`: whether its stop is asked for as that of an agent on the list, by its name, or of one on no list, by its id.
 */
export type UnjoinedAgent =
  | { readonly stop: "listed"; readonly entry: AgentEntry }
  | { readonly stop: "unlisted"; readonly agent: AgentId; readonly mayBe: AgentList["notToldApart"][number]["agentCalls"]; readonly at: Timestamp };

/** An entry that the record holds under the principal's name. `notCounted` says why it counts for nothing, and is null where it counts. */
export interface SaidByPrincipal {
  readonly entry: RunEntry;
  readonly notCounted: NotCounted["why"] | null;
}

/** A cause of the reviews that nobody fixed, refuted or waived, with the name it goes by, what a person is told of it and what was decided. */
export interface OpenCause {
  readonly cause: Cause;
  readonly name: string;
  readonly told: string;
  readonly state: "undecided" | "asked" | "to-fix" | "deferred";
}

/** Where a run stands. */
export interface StatusReport {
  readonly run: RunName;
  readonly at: Timestamp;
  readonly step: Step;
  readonly halt: Halt | null;
  /** What the step still needs. */
  readonly needs: readonly StepCondition[];
  /** Every task of the plan, in its order, and after them those the record alone names. */
  readonly tasks: ReadonlyMap<TaskId, TaskState>;
  readonly next: readonly TaskStart[];
  /** Those whose entries are open. */
  readonly agents: readonly JoinedAgentEntry[];
  readonly unjoined: readonly UnjoinedAgent[];
  readonly queue: LandingQueue;
  readonly criteria: ReadonlyMap<string, Pick<CriterionState, "is">>;
  readonly causes: readonly OpenCause[];
  readonly lastFullTestRun: FullTestRun | null;
  /** Null for a run that is closed, of which none is due any more. */
  readonly fullTestRunDue: FullTestRunDue | null;
  readonly questions: readonly OpenQuestion[];
  readonly saidByPrincipal: readonly SaidByPrincipal[];
}

// ---- the sheet of values

/** Some tasks, and the minutes the plan gives them together. */
export interface Amount {
  readonly tasks: number;
  readonly minutes: number;
}

/** Why a task was added after the plan was approved. What the record gives no reason for, the orchestrator added by its own call. */
export type AddedFor = "finding" | "approved-change" | "own-call";

/** What an open question holds back until it is answered. */
export type Held =
  | { readonly is: "nothing" }
  | { readonly is: "step"; readonly step: number }
  | { readonly is: "change"; readonly to: RunDocument }
  | { readonly is: "work"; readonly tasks: readonly TaskId[]; readonly ends: readonly ("release" | "merge")[] };
export interface HeldQuestion {
  readonly wait: QuestionWait;
  readonly holds: Held;
  /** It holds something and waits on the principal. */
  readonly blocks: boolean;
}

/**
 * The open tasks that can only go one after another and take the longest, with the minutes the plan gives them. It is empty where no
 * task is open. Tasks that wait for each other in a circle never end.
 */
export type LongestLine =
  | { readonly is: "chain"; readonly tasks: readonly TaskId[]; readonly minutes: number }
  | { readonly is: "circle"; readonly tasks: readonly TaskId[] };

/** When the run is expected to end. */
export type ExpectedEnd =
  | { readonly is: "ended"; readonly at: Timestamp }
  | { readonly is: "not-known"; readonly why: "plan-not-approved" | "circle" }
  | {
    readonly is: "expected";
    readonly at: Timestamp;
    /** The same with every task at the minutes its plan gives it. */
    readonly atPlannedMinutes: Timestamp;
    /** What the build tasks that landed took, by which the open ones are measured. Null while too few landed to measure by. */
    readonly measuredBy: TimeTaken | null;
    /** The questions it takes for answered now. */
    readonly ifAnswered: readonly OpenQuestion[];
  };
/** Landed tasks, the time agents were at work on them, and the minutes the plan gave them. */
export type TimeTaken = {
  readonly tasks: number;
  readonly seconds: number;
  /** The same in whole minutes. */
  readonly minutes: number;
  readonly planned: number;
};

/** A section of the requirements, and how many of its criteria were shown. Those the principal looks at are counted apart. */
export interface ThemeReading {
  /** Null for the whole run, where its plan is of one task. */
  readonly theme: string | null;
  readonly is: GoalState;
  readonly shown: CriteriaCount;
  readonly byPrincipal: CriteriaCount;
  /** The requirements with a criterion that is open. */
  readonly open: readonly string[];
}
export interface CriteriaCount {
  readonly of: number;
  readonly shown: number;
  readonly waived: number;
}
/** How the criteria were dealt to the requirements. */
export interface ThemeReadings {
  readonly themes: readonly ThemeReading[];
  /** Criteria that name no requirement and were dealt by the number in their own name. */
  readonly byTheirNumber: readonly string[];
  /** Criteria that serve several requirements and were dealt to the first. */
  readonly toTheFirst: readonly string[];
  /** Criteria that could be dealt to none. */
  readonly toNone: readonly string[];
}

export type GoalState = "met" | "not-met" | "on-course" | "not-measured";
/** A goal of the plan, and what was read where it says it is measured. */
export type GoalReading = Goal & (
  | { readonly is: "met" | "not-met"; readonly measured: Measured }
  | { readonly is: "not-measured"; readonly why: "no-target" | "nothing-yet" | "no-time" }
  /** What it names is none of the things a goal can be read from. */
  | { readonly is: "unreadable" }
);
export type Measured =
  | { readonly in: "manual-actions"; readonly count: number }
  | { readonly in: "landings"; readonly minutes: number; readonly landings: number; readonly ofOneFile: boolean }
  | { readonly in: "full-test-run"; readonly minutes: number; readonly commit: Id<"commit"> }
  | { readonly in: "record"; readonly file: string }
  | { readonly in: "test-file"; readonly file: string; readonly commit: Id<"commit"> };

/**
 * Every value a report of the run may state beside where it stands, by its name. The words of a report are Claude's, and its figures are
 * from here. A value is null where there is nothing it could be worked out from yet; a share is a whole percent.
 */
export interface RunSheet {
  readonly release: string | null;
  readonly steps: readonly { readonly step: Step; readonly is: "done" | "running" | "pending"; readonly tasks: number }[];

  readonly approvedAt: Timestamp | null;
  /** How long the plan said the run would take, and when that ends: by its own forecast, or by the minutes of its tasks where it gives none. */
  readonly forecast: { readonly by: "plan" | "tasks"; readonly minutes: number; readonly ends: Timestamp } | null;
  /** The minutes since the approval. */
  readonly elapsed: number | null;
  /** The share of the forecast that has passed. */
  readonly forecastPassed: number | null;
  /** The same without the time the run waited on the principal. */
  readonly forecastUsed: number | null;

  /** The tasks the approved plan had. These three are null where no copy of that plan can be read. */
  readonly planned: Amount | null;
  readonly added: Amount | null;
  readonly addedFor: readonly { readonly task: TaskId; readonly because: AddedFor }[] | null;
  readonly dropped: Amount;
  readonly landed: Amount;
  /** The share of the minutes of every task that was not dropped. */
  readonly landedShare: number | null;
  readonly left: Amount;
  readonly lastLandingAt: Timestamp | null;
  /** How many tasks were at work at once. */
  readonly atOnce: { readonly median: number; readonly most: number } | null;
  readonly timeTaken: TimeTaken;
  /** The landed tasks whose record shows no start. */
  readonly notTimed: number;

  readonly longestLine: LongestLine;
  readonly expectedEnd: ExpectedEnd;

  readonly reviews: { readonly passed: number; readonly failed: number; readonly notCovered: number; readonly notRead: number; readonly atWork: number };
  readonly openCauses: number;
  readonly manualActions: number;
  readonly questions: readonly HeldQuestion[];
  readonly goals: readonly GoalReading[];
  readonly themes: ThemeReadings;

  readonly landings: LandingReport;
  readonly time: TimeAccount;
}

/** What the landings of a run came to. */
export interface LandingReport {
  /** The tasks that were ever said ready. */
  readonly madeReady: number;
  /** Those that changed files. */
  readonly landed: number;
  readonly returned: number;
  /** Landed by hand, and so without the queue. */
  readonly byHand: number;
  /** From the entry that says a task is ready to the one that says it landed. Null where none landed through the queue. */
  readonly medianMinutes: number | null;
  /** What three quarters of the landings did not take longer than. */
  readonly threeQuartersMinutes: number | null;
  readonly slowest: { readonly task: TaskId; readonly minutes: number } | null;
  /** The median of each part by itself, so the three are not the parts of one landing. */
  readonly medianParts: LandingParts | null;
  readonly checks: LandingChecks;
  /** In the order they landed. */
  readonly tasks: readonly TaskLanding[];
  readonly returns: readonly ReturnedLanding[];
}
/** What the minutes of a landing went into. */
export type LandingParts = {
  /** It waited its turn. */
  readonly queued: number;
  /** Its merge was there to be tested. */
  readonly checked: number;
  /** It was worked on again, after it came back or because more was asked of it. */
  readonly reworked: number;
};
/** What the tests run on the merges showed. */
export type LandingChecks = {
  readonly passed: number;
  readonly failed: number;
  readonly nothing: number;
  /** The merges that passed after they had failed with nothing changed. */
  readonly passedAfterFailing: number;
};
/** One task that landed. Its time is null but where it went through the queue and was said ready before. */
export interface TaskLanding {
  readonly task: TaskId;
  readonly at: Timestamp;
  /** A task without a worktree has no file to land. */
  readonly how: "queue" | "by-hand" | "no-files";
  readonly minutes: number | null;
  readonly parts: LandingParts | null;
  readonly returned: number;
}
/** One landing that was sent back. */
export interface ReturnedLanding {
  readonly task: TaskId;
  readonly reason: string;
  /** Until the task was ready again. Null where it is not. */
  readonly reworkedSeconds: number | null;
}
/** How often bionic's own way was gone round, by kind. */
export type ActionsByHand = {
  readonly landings: number;
  readonly overrides: number;
  readonly waivers: number;
  readonly halts: number;
  readonly moreTime: number;
  readonly takenOver: number;
  /** What was recorded as done by hand, each with its reason. */
  readonly others: readonly string[];
};

/** What was put to the principal, and how long it stood open. */
export type QuestionsPut = {
  readonly put: number;
  readonly answered: number;
  /** The time each that was answered stood open, added up. */
  readonly waitedSeconds: number;
  /** The time in which at least one of all that were put stood open. */
  readonly openSeconds: number;
};

/** Where a run's time went, in seconds. What two agents did at once counts for each, and what came after the run was closed for nothing. */
export interface TimeAccount {
  readonly began: Timestamp;
  /** When the plan was approved first. Null where it is not. */
  readonly approved: Timestamp | null;
  /** When it was worked out, or when the run was closed. */
  readonly until: Timestamp;
  /** Null while the run is open. */
  readonly ended: "finished" | "abandoned" | null;
  /** From the start of each to its last end. */
  readonly agents: readonly { readonly agent: AgentId; readonly task: TaskId | null; readonly seconds: number }[];
  /** Those put to the principal since the plan was approved. Null where it is not. */
  readonly questions: QuestionsPut | null;
  /** Null where it is not known what waited. */
  readonly waitingForRoom: number | null;
  readonly halted: number;
  readonly halts: number;
  /** The tasks that were ever said ready. With none, that nothing was sent back says nothing. */
  readonly madeReady: number;
  readonly returns: readonly ReturnedLanding[];
  /** From the first review to the last landing of a task that mends a cause, and how many of those landed. Null without a review. */
  readonly review: { readonly seconds: number; readonly fixes: number } | null;
  /** Those that showed a result. */
  readonly fullTestRuns: { readonly passed: number; readonly failed: number; readonly seconds: number };
  /** The landed tasks the plan gives minutes. */
  readonly tasks: TimeTaken;
  /** Those ruled since the plan was approved. */
  readonly decisions: { readonly asRecommended: number; readonly otherwise: number; readonly byTheOrchestrator: number };
  /** What the orchestrator was told to do, each time it was told. */
  readonly actionsTold: readonly string[];
  /** The ends of turns while the run was open, and the checks of one that were not done in time. */
  readonly turnEnds: { readonly all: number; readonly late: number };
}
