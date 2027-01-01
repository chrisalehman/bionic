// What a run does at each of its steps, and the names of the two approvals a task may wait for. A rule that goes by a step names it from
// here, so that no two rules mean another step by one name.
import type { Step } from "./types.ts";

/** From this step on the plan is made from the design, and the records of its decisions are there to be read. */
export const STEP_OF_THE_PLAN = 3 satisfies Step;
/** From this step on the work is done by tasks, and a commit of one is held to what this step asks. */
export const STEP_OF_THE_WORK = 4 satisfies Step;
/** Whether the work of a run has begun. */
export const isBuilding = ({ step, planIsApproved }: { readonly step: Step; readonly planIsApproved: boolean }): boolean => planIsApproved && step >= STEP_OF_THE_WORK;
export const STEP_OF_THE_EVIDENCE = 5 satisfies Step;
export const STEP_OF_THE_REVIEWS = 6 satisfies Step;
/** From this step on a document is one the release is made with. */
export const STEP_OF_THE_DOCUMENTS = 7 satisfies Step;
/** The working branch was reviewed, and the release is merged. What is found wrong after the merge is corrected at this step too. */
export const STEP_OF_THE_RELEASE = 8 satisfies Step;
export const LAST_STEP = 9 satisfies Step;

/** An approval by this name is of the plan. */
export const PLAN = "plan";
/** An approval by this name is of the release. */
export const RELEASE = "release";
