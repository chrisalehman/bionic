// The plan as a person wrote it. A plan is valid or has faults, and what has a fault is never read as what it might have meant.
import type { TaskId } from "../../core/ids.ts";
import type { ALLOWANCES, GROWTH_LIMITS, INTENTS, OWED, SCALES, STEPS } from "../../formats/documents/head.ts";
import type { RIGORS } from "../../formats/documents/settings.ts";
import type { COMPLEXITIES, KINDS, REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";

/** The three documents a person writes for a run. */
export type RunDocument = "requirements" | "design" | "plan";

/** A run's steps by number. Each step asks for what it needs before the next is taken. */
export type Step = (typeof STEPS)[number];

export type Intent = (typeof INTENTS)[number];
export type Rigor = (typeof RIGORS)[number];
export type Scale = (typeof SCALES)[number];

/** What a review is asked. A plan deals one or more of them to each review. */
export type ReviewQuestion = (typeof REVIEW_QUESTIONS)[number];

/** What of the repository a plan limits the growth of. */
export type GrowthLimit = (typeof GROWTH_LIMITS)[number];
/**
 * A limit of the plan that only the principal's direction raises: how much each part may grow, the lines one landing may add over what
 * its task says, how often the whole work may be reviewed again, and the dollars that runs against paid services may cost.
 */
export type AllowanceName = (typeof ALLOWANCES)[number];

/**
 * The plan's settings. A member is null where the header does not say, which no rule takes for a setting. Where the header says what is
 * no value of the setting it is null too, and the reading has a fault for it.
 */
export interface PlanHeader {
  readonly intent: Intent | null;
  readonly rigor: Rigor | null;
  readonly scale: Scale | null;
  readonly epic: string | null;
  readonly wave: string | null;
  /** The commit the run began from. */
  readonly base: string | null;
  readonly workingBranch: string | null;
  /** The branch the release is merged into. */
  readonly integrationBranch: string | null;
  /** Each is a path from the project's folder of documents. */
  readonly requirements: string | null;
  readonly design: string | null;
  /** The version the run releases. */
  readonly release: string | null;
  readonly walk: (typeof OWED)[number] | null;
  readonly architecture: (typeof OWED)[number] | null;
  readonly fullTestRuns: FullTestRuns | null;
  readonly deployTarget: string | null;
  /** Each as the plan states it, before any raise. No header states how far a landing may grow: that allowance is given by its approval. */
  readonly allowances: { readonly [Name in Exclude<AllowanceName, "landing-size">]: number | null };
  readonly goals: readonly Goal[];
}

/** A test, as somebody names one. */
export interface NamedTest {
  readonly file: string;
  readonly title: string;
}

/** When the project's whole test command is due: after so many landings, once before the release, or never. */
export type FullTestRuns =
  | { readonly when: "end" | "never" }
  | { readonly when: "after-landings"; readonly count: number };

/** What the run is to reach, and where the figure that says so is read. Null where the plan does not say. */
export interface Goal {
  readonly theme: string;
  readonly measure: string | null;
  readonly readFrom: string | null;
}

export type TaskKind = (typeof KINDS)[keyof typeof KINDS];

interface AnyTask {
  readonly id: TaskId;
  readonly step: Step;
  /** What is to be done, in the plan's words. */
  readonly does: string;
  /** What its own cell names. What its kind and its files make it wait for beside them is for a rule to say. */
  readonly needs: readonly Dependency[];
  /** Null where its size does not begin with a whole number. */
  readonly minutes: number | null;
  /** The requirements and criteria it is for. */
  readonly serves: readonly string[];
  readonly files: readonly TaskFile[];
  /** The file that shows the task was done. Null where the plan names none. */
  readonly artifact: string | null;
  /** Complex work is given to an agent that may decide within its task. Null where the plan does not say. */
  readonly complexity: (typeof COMPLEXITIES)[number] | null;
}

/** One piece of work of the plan. A review alone is dealt questions: null where the plan names none, and it is then dealt all its rigor asks. */
export type Task =
  | AnyTask & { readonly kind: Exclude<TaskKind, "review"> }
  | AnyTask & { readonly kind: "review"; readonly questions: readonly ReviewQuestion[] | null };

/** A path a task may write. Two tasks may work at once on a file git can merge, and on no other. */
export interface TaskFile {
  readonly path: string;
  readonly mergeable: boolean;
}

/** What a task waits for before it may start. */
export type Dependency =
  | { readonly on: "task"; readonly task: TaskId }
  | { readonly on: "approval"; readonly name: string }
  /** Every task of the steps before its own is done, the latest full test run passed, or every review the plan asks for stands. */
  | { readonly on: "earlier-steps" | "full-test-run" | "reviews" }
  /** Something outside the run, which only a person can say has come. */
  | { readonly on: "outside"; readonly name: string };
/** What a task waits for before it may start. By its kind it may wait too for the code, each other task that writes some, and for the merge. */
export type WaitsFor = Dependency | { readonly on: "code" | "merge" };

/** A plan with no fault. */
export interface Plan {
  readonly header: PlanHeader;
  readonly tasks: ReadonlyMap<TaskId, Task>;
}

export interface PlanFault {
  /** The line of the document it stands on. Null where what is missing has no line. */
  readonly line: number | null;
  /** With no column it is the whole row of the task. A column of the table is missing for every task. */
  readonly in:
    | { readonly part: "header"; readonly setting: string }
    | { readonly part: "tasks"; readonly column: string }
    | { readonly part: "task"; readonly task: string; readonly column: string | null };
  /** `out-of-place`: it is written where it says nothing, as a question dealt to a task that is no review. */
  readonly why: "missing" | "not-understood" | "given-twice" | "names-nothing" | "out-of-place";
  /** What was written. Null where nothing was. */
  readonly found: string | null;
}

/**
 * What reading the document gave. With a fault, what was sound is still there, so that a report can be made of it: every setting that is
 * a value, and every task that has no fault and can name all it waits for. What it waits for may itself be left out.
 */
export type PlanReading =
  | { readonly valid: true; readonly plan: Plan }
  | { readonly valid: false; readonly faults: readonly PlanFault[]; readonly sound: Plan };
