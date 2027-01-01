// The plan as a person wrote it. A plan is valid or has faults, and what has a fault is never read as what it might have meant.
import type { TaskId } from "../../core/ids.ts";
import type { headSettings, INTENTS, OWED, SCALES } from "../../formats/documents/head.ts";
import type { RIGORS } from "../../formats/documents/settings.ts";

/** The three documents a person writes for a run. */
export type RunDocument = "requirements" | "design" | "plan";

/** A run's steps by number. Each step asks for what it needs before the next is taken. */
export type Step = 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9;

export type Intent = (typeof INTENTS)[number];
export type Rigor = (typeof RIGORS)[number];
export type Scale = (typeof SCALES)[number];

/** What a review is asked. A plan deals one or more of them to each review. */
export type ReviewQuestion = "evidence" | "adversarial" | "structure";

type LimitOf<Key> = Key extends `overrun-${infer Limit}` ? Limit : never;
/** What of the repository a plan limits the growth of: each has a setting of its own in the plan's head. */
export type GrowthLimit = LimitOf<keyof typeof headSettings>;
/**
 * A limit of the plan that only the principal's direction raises: how much each part may grow, the lines one landing may add over what
 * its task says, how often the whole work may be reviewed again, and the dollars that runs against paid services may cost.
 */
export type AllowanceName = GrowthLimit | "landing-size" | "review-passes" | "live-spend";

/** The plan's settings. A member is null where the header does not say, which no rule takes for a setting. */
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
  /** Each as the plan states it, before any raise. */
  readonly allowances: { readonly [Name in AllowanceName]: number | null };
  readonly goals: readonly Goal[];
}

/** When the project's whole test command is due: after each landing, after so many, once before the release, or never. */
export type FullTestRuns =
  | { readonly when: "each-landing" | "end" | "never" }
  | { readonly when: "after-landings"; readonly count: number };

/** What the run is to reach, and where the figure that says so is read. */
export interface Goal {
  readonly theme: string;
  readonly measure: string;
  readonly readFrom: string;
}

export type TaskKind = "build" | "test" | "verify" | "walk" | "review" | "document" | "integrate" | "close-out" | "correction" | "prototype";

interface AnyTask {
  readonly id: TaskId;
  readonly step: Step;
  /** What is to be done, in the plan's words. */
  readonly does: string;
  readonly needs: readonly Dependency[];
  readonly minutes: number;
  /** The requirements and criteria it is for. */
  readonly serves: readonly string[];
  readonly files: readonly TaskFile[];
  /** The file that shows the task was done. Null where the plan names none. */
  readonly artifact: string | null;
  /** Complex work is given to an agent that may decide within its task. */
  readonly complexity: "standard" | "complex";
}

/** One piece of work of the plan. A review alone is dealt questions. */
export type Task =
  | AnyTask & { readonly kind: Exclude<TaskKind, "review"> }
  | AnyTask & { readonly kind: "review"; readonly questions: readonly ReviewQuestion[] };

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

/** A plan with no fault. */
export interface Plan {
  readonly header: PlanHeader;
  readonly tasks: ReadonlyMap<TaskId, Task>;
}

export interface PlanFault {
  /** The line of the document it stands on. Null where what is missing has no line. */
  readonly line: number | null;
  readonly in:
    | { readonly part: "header"; readonly setting: string }
    | { readonly part: "task"; readonly task: string; readonly column: string | null }
    | { readonly part: "document" };
  readonly why: "missing" | "not-understood" | "given-twice" | "names-nothing" | "waits-on-itself" | "out-of-order";
  /** What was written. Null where nothing was. */
  readonly found: string | null;
}

/** What reading the document gave. With a fault, what was sound is still there, so that a report can be made of it. */
export type PlanReading =
  | { readonly valid: true; readonly plan: Plan }
  | { readonly valid: false; readonly faults: readonly PlanFault[]; readonly sound: Plan };
