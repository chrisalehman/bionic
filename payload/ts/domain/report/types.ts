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
  readonly landed: number;
  readonly returned: number;
  /** Landed by hand, and so without the queue. */
  readonly byHand: number;
  /** From the entry that says a task is ready to the one that says it landed. Null with no landing. */
  readonly medianMinutes: number | null;
  readonly slowest: { readonly task: TaskId; readonly minutes: number } | null;
}

/** Where a run's time went, in seconds. What two agents did at once counts for each. */
export interface TimeAccount {
  readonly began: Timestamp;
  /** When it was worked out, or when the run was closed. */
  readonly until: Timestamp;
  readonly agents: readonly { readonly agent: AgentId; readonly task: TaskId | null; readonly seconds: number }[];
  readonly waitingForPrincipal: number;
  readonly waitingForRoom: number;
  readonly halted: number;
}
