// The rules on the task that is to land: that the run has it and its work is under way, where the run stands, what its agent has read, and
// what its record says.
import type { AgentId, RunName, TaskId } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import { bindsTask } from "../agents/instructions.ts";
import { STEP_OF_THE_RELEASE } from "../plan/steps.ts";
import type { Step, TaskKind } from "../plan/types.ts";
import type { Instruction, TaskState } from "../run/types.ts";
import type { LineOfFix, TaskRecord } from "./task-record.ts";

interface OfTask {
  readonly task: TaskId;
}
type Named = { readonly named: string; readonly tasks: readonly string[] };
export const landingNamesATaskOfThePlan = refuses({
  name: "landing-names-a-task-of-the-plan",
  decides: "What lands is the work of a task of the plan: the one that is named, or else the one the worktree was made for.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ named, tasks }: { /** Null where none is named and the call is made in no task's worktree. */ readonly named: string | null; readonly tasks: readonly string[] }): Named | null =>
    (named !== null && tasks.includes(named) ? null : { named: named ?? "", tasks }),
});

type NotAtWork = { readonly task: string; readonly is: "pending" | "dropped" | "landed" };
export const noLandingOfTaskNotAtWork = refuses({
  name: "no-landing-of-task-not-at-work",
  decides: "Only the work of a task that was started and is not over lands. Of a task whose work is a record the orchestrator may do it itself, with no agent started.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, is, leaves }: OfTask & { readonly is: TaskState["is"]; readonly leaves: "commits" | "record" }): NotAtWork | null =>
    (is === "dropped" || is === "landed" || (is === "pending" && leaves === "commits") ? { task, is } : null),
});

type Anothers = { readonly worktree: string; readonly madeFor: string; readonly run: string };
export const noLandingIntoAnotherRun = refuses({
  name: "no-landing-into-another-run",
  decides: "A worktree lands in the run it was made for, whatever run the call belongs to.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, madeFor, run }: { readonly worktree: string; readonly madeFor: RunName; readonly run: RunName }): Anothers | null => (madeFor === run ? null : { worktree, madeFor, run }),
});

// ---- where the run stands

interface AtStep extends OfTask {
  readonly kind: TaskKind;
  readonly step: Step;
}
/** From this step on the working branch is the one that was reviewed. */
const REVIEWED = STEP_OF_THE_RELEASE;

/** It is asked from that step alone: before it such a worktree lands as any other does. */
export const noLandingOfIntegrationTask = refuses({
  name: "no-landing-of-integration-task",
  decides: "Once the run was reviewed, the task that brings the work of others together lands by its record and never from a worktree.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, kind, step }: AtStep): { readonly task: string } | null => (step >= REVIEWED && kind === "integrate" ? { task } : null),
});
type PastReview = { readonly task: string; readonly step: number };
export const noLandingPastTheReviewedHead = refuses({
  name: "no-landing-past-the-reviewed-head",
  decides: "Once the run was reviewed, only the fix of what a failed review found lands, and after the release was merged a correction: anything else would move the branch past what was reviewed.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (
    { task, kind, step, answersAFailedReview, isMerged }: AtStep & { readonly answersAFailedReview: boolean; /** Whether the release was seen merged. */ readonly isMerged: boolean },
  ): PastReview | null => (step < REVIEWED || kind === "integrate" || answersAFailedReview || (kind === "correction" && isMerged) ? null : { task, step }),
});

// ---- what the agent has read

/**
 * The instructions that bind the agent of a task and were not shown to it, in their order. One whose work is done binds all the same. The
 * list of a run holds none that was taken back.
 */
export const unreadInstructions = (instructions: readonly Instruction[], task: TaskId, agent: AgentId): readonly Instruction[] =>
  instructions.filter((one) => bindsTask(one, task) && !one.shownTo.has(agent));

type Unread = { readonly task: string; readonly instructions: readonly string[] };
/** The answer shows them, so the call that is made again after it is let through. */
export const noLandingUnderUnreadInstructions = refuses({
  name: "no-landing-under-unread-instructions",
  decides: "An agent's work lands only once the agent was shown every instruction that binds its task.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, agent, instructions }: OfTask & { /** Null for a task the orchestrator does itself. */ readonly agent: AgentId | null; readonly instructions: readonly Instruction[] }): Unread | null => {
    const unread = agent === null ? [] : unreadInstructions(instructions, task, agent);
    return unread.length === 0 ? null : { task, instructions: unread.map(({ instruction, words }) => `${instruction}: ${words}`) };
  },
});

// ---- what the record of the task says

interface ByRecord extends OfTask {
  readonly record: string;
}
/** The instruction a place says it was answered by. It is empty where the place names none, and null where it says no such thing. */
const answeredBy = (place: string): string | null => /^ruled ([^:]*):/.exec(place)?.[1] ?? null;

type OpenFacts = { readonly task: string; readonly record: string; readonly open: readonly string[]; readonly unknown: readonly string[] };
export const noLandingWithOpenPlaces = refuses({
  name: "no-landing-with-open-places",
  decides: "A task lands once each place its record lists as open says that it was fixed, or by which instruction of the run it was answered.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, record, open, instructions }: ByRecord & Pick<TaskRecord, "open"> & { /** The ids of every instruction that was given in the run. */ readonly instructions: readonly string[] }): OpenFacts | null => {
    const left = open.filter((place) => !place.startsWith("fixed:") && !instructions.includes(answeredBy(place) ?? ""));
    return left.length === 0 ? null : { task, record, open: left, unknown: left.flatMap((place) => answeredBy(place) || []) };
  },
});
type OneCaseOnly = { readonly task: string; readonly record: string; readonly missing: readonly LineOfFix[] };
export const fixNamesItsClass = refuses({
  name: "fix-names-its-class",
  decides: "The fix of a finding names the class of fault it mends and a case of it nobody had named, so that a fix of the one case alone does not land.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, record, answersAFinding, hasLines }: ByRecord & Pick<TaskRecord, "hasLines"> & { readonly answersAFinding: boolean }): OneCaseOnly | null => {
    const missing = (["class", "planted"] as const).filter((name) => !hasLines.includes(name));
    return answersAFinding && missing.length > 0 ? { task, record, missing } : null;
  },
});
type NoResult = { readonly task: string; readonly goal: string; readonly record: string };
export const goalHasItsResult = refuses({
  name: "goal-has-its-result",
  decides: "A task that leaves the record a goal of the plan is read from lands once that record says whether the goal was reached.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, goal, record, result }: ByRecord & Pick<TaskRecord, "result"> & { readonly goal: string }): NoResult | null => (result === null ? { task, goal, record } : null),
});

type Broken = { readonly task: string; readonly plan: string; readonly broken: readonly string[] };
export const noLandingOnInvalidPlan = refuses({
  name: "no-landing-on-invalid-plan",
  decides: "Nothing lands while the plan breaks a rule it is held to, for the plan says what the task is and who waits for it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, plan, broken }: OfTask & { readonly plan: string; /** The names of the rules on a plan that refuse it as it stands. */ readonly broken: readonly string[] }): Broken | null =>
    (broken.length === 0 ? null : { task, plan, broken }),
});

export const taskRules = [
  landingNamesATaskOfThePlan, noLandingOfTaskNotAtWork, noLandingIntoAnotherRun, noLandingOfIntegrationTask, noLandingPastTheReviewedHead,
  noLandingUnderUnreadInstructions, noLandingWithOpenPlaces, fixNamesItsClass, goalHasItsResult, noLandingOnInvalidPlan,
] as const;
