// What a person is shown of a run. Nothing is decided here: each value is one another module worked out.
import type { AgentId, RunName, TaskId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { TaskStart } from "../admission/types.ts";
import type { AgentEntry } from "../agents/types.ts";
import type { Cause, CriterionState, FullTestRun } from "../evidence/types.ts";
import type { FullTestRunDue, LandingQueue } from "../landing/types.ts";
import type { Step } from "../plan/types.ts";
import type { Halt, OpenQuestion, TaskState } from "../run/types.ts";
import type { StepCondition } from "../steps/types.ts";

/** Where a run stands. */
export interface StatusReport {
  readonly run: RunName;
  readonly at: Timestamp;
  readonly step: Step;
  readonly halt: Halt | null;
  /** What the step still needs. */
  readonly needs: readonly StepCondition[];
  readonly tasks: ReadonlyMap<TaskId, TaskState>;
  readonly next: readonly TaskStart[];
  readonly agents: readonly AgentEntry[];
  readonly queue: LandingQueue;
  readonly criteria: ReadonlyMap<string, CriterionState>;
  readonly causes: readonly Cause[];
  readonly lastFullTestRun: FullTestRun | null;
  readonly fullTestRunDue: FullTestRunDue;
  readonly questions: readonly OpenQuestion[];
}

/** One value of a run, by its name, with what it is, which values it may have and where it was read. */
export interface RunValue {
  readonly name: string;
  /** Null where it could not be read. */
  readonly value: string | null;
  readonly means: string;
  readonly mayBe: string;
  readonly from: string;
}
/** Every value a report of the run may state. The words of a report are Claude's, and its figures are from here. */
export type RunSheet = readonly RunValue[];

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
  readonly tasks: { readonly landed: number; readonly workedSeconds: number; readonly plannedMinutes: number };
  /** Those ruled since the plan was approved. */
  readonly decisions: { readonly asRecommended: number; readonly otherwise: number; readonly byTheOrchestrator: number };
  /** What the orchestrator was told to do, each time it was told. */
  readonly actionsTold: readonly string[];
  /** The ends of turns while the run was open, and the checks of one that were not done in time. */
  readonly turnEnds: { readonly all: number; readonly late: number };
}
