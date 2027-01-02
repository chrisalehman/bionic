// The rules on a step of the lifecycle: to which one a commit is held, what each asks before the run takes it and of each commit made in
// it, and who may take the last. Each condition is one rule, so that what is missing is said by name.
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, type FactsShape, refuses, type RefusingRule, tells } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { QuestionState, wordOwed } from "../evidence/reviews.ts";
import { type CommitsSince, type HeadState, isPassedOrReleasedOver } from "../evidence/test-runs.ts";
import type { CriterionState, Evidence, EvidenceName, TestTier } from "../evidence/types.ts";
import { recordsStated } from "../plan/header.ts";
import { LAST_STEP, STEP_OF_THE_DOCUMENTS, STEP_OF_THE_EVIDENCE, STEP_OF_THE_RELEASE, STEP_OF_THE_REVIEWS, STEP_OF_THE_WORK } from "../plan/steps.ts";
import type { PlanHeader, ReviewQuestion, Rigor, Scale, Step, Task } from "../plan/types.ts";
import type { TaskState } from "../run/types.ts";
import { approvalIn, APPROVED_AT, PLAN, RELEASE } from "./approvals.ts";
import { type AskedStep, type AwaitedCriterion, type Environment, type HeldCommit, isDue, type PlacedCommit, stepOfCommit } from "./asked.ts";
import type { Approval } from "./types.ts";

// ---- the step a commit is held to

export const stepOfACommit = chooses({
  name: "step-of-a-commit",
  decides: "A commit is held to the step its run stands at. One made in a task's worktree is held to that task's step where the run has gone on, and to the step of the work while the task is worked on.",
  appliesTo: "shell-command",
  decide: (commit: PlacedCommit): HeldCommit => stepOfCommit(commit),
});

export const taskOfACommitIsNotAhead = refuses({
  name: "task-of-a-commit-is-not-ahead",
  decides: "No commit is made in the worktree of a task whose step the run has not come to, unless the task is worked on already. The merge of a release and the close wait for their step in any case.",
  appliesTo: "shell-command",
  override: "allowed",
  measuredAfresh: [],
  decide: (commit: PlacedCommit): { readonly task: string; readonly itsStep: number; readonly step: number } | null => {
    const held = stepOfCommit(commit);
    const task = commit.tasks.find(({ id }) => id === held.task);
    return held.heldTo !== null || task === undefined ? null : { task: task.id, itsStep: task.step, step: commit.step };
  },
});

/** Whether it is known in which folder a commit will be made. */
export type PlaceOfACommit = "known" | "move-not-followed" | "outside-not-placed";
export const commitLandsWhereItCanBeTold = refuses({
  name: "commit-lands-where-it-can-be-told",
  decides: "A commit is allowed only where the folder it will be made in can be told from the command, for that says which project, which run and which task it is of.",
  appliesTo: "shell-command",
  override: "allowed",
  measuredAfresh: [],
  decide: (place: PlaceOfACommit): { readonly why: Exclude<PlaceOfACommit, "known"> } | null => (place === "known" ? null : { why: place }),
});

// ---- what a step asks

/** A condition of some steps. In the others it has nothing to say, which is not the same as being met. */
type ConditionRule<Name extends string, Input, Facts extends FactsShape> = RefusingRule<Name, Input, Facts> & { readonly isAsked: (input: Input) => boolean };
interface Condition<Name extends string, Input, Facts extends FactsShape> {
  readonly name: Name;
  readonly decides: string;
  readonly measuredAfresh?: readonly (keyof Facts & string)[];
  readonly isAsked: (input: NoInfer<Input>) => boolean;
  readonly decide: (input: Input) => Facts | null;
}
/** The principal may let a single step or commit go on without any of them, so each allows an override. */
const condition = <const Name extends string, Input, Facts extends FactsShape>({ name, decides, measuredAfresh = [], isAsked, decide }: Condition<Name, Input, Facts>): ConditionRule<Name, Input, Facts> => ({
  ...refuses({ name, decides, appliesTo: "tool", override: "allowed", measuredAfresh, decide: (input: Input) => (isAsked(input) ? decide(input) : null) }),
  isAsked,
});

const isCommitIn = ({ step, before }: AskedStep, ...steps: readonly Step[]): boolean => before === "commit" && steps.includes(step);
/**
 * Whether a step from this one on is asked about all that was made in it. Before the release is taken only what it rests on is asked:
 * that it is merged, tidied and recorded comes with the commits made in it.
 */
const isAskedFrom = (first: Step) => ({ step, before }: AskedStep): boolean => step >= first && (before === "commit" || step < STEP_OF_THE_RELEASE);
/** The steps that are taken only on what holds for the very version the working branch stands at. */
const takesTheVersion = ({ step, before }: AskedStep): boolean => before === "next-step" && (step === STEP_OF_THE_DOCUMENTS || step === STEP_OF_THE_RELEASE);

export const commitIsJudgedByASoundPlan = condition({
  name: "commit-is-judged-by-a-sound-plan",
  decides: "A step and a commit are judged by the plan, so neither is allowed while the plan has a fault that leaves what it says in doubt.",
  measuredAfresh: ["faults"],
  isAsked: isAskedFrom(0),
  decide: ({ step, faults }: AskedStep & { readonly faults: number }): { readonly step: number; readonly faults: number } | null => (faults > 0 ? { step, faults } : null),
});

// ---- approvals

export interface ApprovedStep extends AskedStep {
  /** What is known of each approval the run could hold. One that is not among them was not given. */
  readonly approvals: readonly Approval[];
}
const isFirst = (step: Step): step is 1 | 2 | 3 => step >= 1 && step <= 3;
const APPROVED_BEFORE = { 1: APPROVED_AT[0], 2: APPROVED_AT[1], 3: APPROVED_AT[2] } as const;
export const stepFollowsAnApproval = condition({
  name: "step-follows-an-approval",
  decides: "The requirements follow the approval of the configuration, the design that of the requirements and the plan that of the design, each as the document now stands.",
  isAsked: ({ step }) => isFirst(step),
  decide: ({ step, approvals }: ApprovedStep): { readonly step: number; readonly of: string; readonly why: "absent" | "out-of-date" } | null => {
    if (!isFirst(step)) return null;
    const { is, of } = approvalIn(approvals, APPROVED_BEFORE[step]);
    return is === "standing" ? null : { step, of, why: is };
  },
});

/** A change to an approved plan does not stop the work: it is for the amendment to put it to the principal. */
const isApproved = ({ is }: Approval): boolean => is !== "absent";
export const workBeginsOnAnApprovedPlan = condition({
  name: "work-begins-on-an-approved-plan",
  decides: "From the work on, every step and commit follows the principal's approval of the plan.",
  isAsked: isAskedFrom(STEP_OF_THE_WORK),
  decide: ({ step, approvals }: ApprovedStep): { readonly step: number } | null => (isApproved(approvalIn(approvals, PLAN)) ? null : { step }),
});

export interface StartedWritingAgent {
  readonly agentType: string;
  /** Whether an agent of its type may change files. */
  readonly writes: boolean;
  /** Whether its task tries something out before the plan is made, and is thrown away. */
  readonly isPrototype: boolean;
  readonly plan: Approval;
}
export const writingAgentStartsOnAnApprovedPlan = refuses({
  name: "writing-agent-starts-on-an-approved-plan",
  decides: "Before the principal approved the plan only an agent that cannot change files is started, or one that tries something out.",
  appliesTo: "agent-start",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ agentType, writes, isPrototype, plan }: StartedWritingAgent):{ readonly agentType: string } | null => (writes && !isPrototype && !isApproved(plan) ? { agentType } : null),
});

export interface WaitingTask {
  readonly task: TaskId;
  /** The names of the approvals it waits for. */
  readonly waitsFor: readonly string[];
  readonly approvals: readonly Approval[];
  /** The approvals the principal was asked for and did not give. */
  readonly declined: readonly string[];
}
export const taskHasTheApprovalsItWaitsFor = refuses({
  name: "task-has-the-approvals-it-waits-for",
  decides: "An agent is started for a task only once the principal gave each approval that task waits for, whatever the agent may do.",
  appliesTo: "agent-start",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ task, waitsFor, approvals, declined }: WaitingTask): { readonly task: string; readonly missing: readonly string[]; readonly declined: readonly string[] } | null => {
    const missing = waitsFor.filter((name) => name !== PLAN && !isApproved(approvalIn(approvals, name)));
    return missing.length === 0 ? null : { task, missing, declined: missing.filter((name) => declined.includes(name)) };
  },
});

// ---- the work

export interface BegunStep extends AskedStep {
  readonly header: Pick<PlanHeader, "workingBranch" | "base">;
}
export const workHasABranchAndABase = condition({
  name: "work-has-a-branch-and-a-base",
  decides: "The work begins once the plan names the branch it is made on and the commit it began from.",
  isAsked: ({ step }) => step === STEP_OF_THE_WORK,
  decide: ({ step, header: { workingBranch, base } }: BegunStep): { readonly step: number; readonly missing: readonly string[] } | null => {
    const missing = [...(workingBranch === null ? ["working-branch"] : []), ...(base === null ? ["base-sha"] : [])];
    return missing.length === 0 ? null : { step, missing };
  },
});

export interface StepOfCriteria extends AskedStep {
  /** Each criterion, and the task the plan says shows it. */
  readonly shownBy: readonly { readonly criterion: string; readonly task: Pick<Task, "id" | "kind"> }[];
}
export const prototypeShowsNoCriterion = condition({
  name: "prototype-shows-no-criterion",
  decides: "No criterion is shown by a task that only tries something out, for nothing of it is released.",
  isAsked: isAskedFrom(STEP_OF_THE_WORK),
  decide: ({ step, shownBy }: StepOfCriteria): { readonly step: number; readonly criteria: readonly string[]; readonly tasks: readonly string[] } | null => {
    const wrong = shownBy.filter(({ task }) => task.kind === "prototype");
    return wrong.length === 0 ? null : { step, criteria: wrong.map(({ criterion }) => criterion), tasks: [...new Set(wrong.map(({ task }) => task.id))] };
  },
});

/** The approval by which the text every session of bionic's is given may grow. */
export const GROWTH = "doctrine-growth";
export interface GrowingStep extends ApprovedStep {
  /** By how much the text every session is given is longer with this commit, and the files that are. In any other project it does not grow. */
  readonly grown: { readonly bytes: number; readonly files: readonly string[] };
  /** The task whose worktree the commit is made in. Null where no task has it. */
  readonly task: { readonly id: TaskId; readonly is: TaskState["is"]; readonly waits: boolean } | null;
}
export const loadedTextGrowsByApproval = condition({
  name: "loaded-text-grows-by-approval",
  decides: "The text bionic gives every session grows only in a task that waits for the principal's approval of it and is not over, once they gave it. Any other commit takes out as much as it adds.",
  measuredAfresh: ["bytes"],
  isAsked: isAskedFrom(0),
  decide: ({ grown: { bytes, files }, task, approvals }: GrowingStep): {
    readonly bytes: number; readonly files: readonly string[]; readonly task: string; readonly lacks: readonly ("task" | "open-task" | "wait" | "approval")[];
  } | null => {
    if (bytes <= 0) return null;
    const ofTask = task === null ? "task" as const : task.is === "landed" || task.is === "dropped" ? "open-task" as const : task.waits ? null : "wait" as const;
    const lacks = [ofTask, isApproved(approvalIn(approvals, GROWTH)) ? null : "approval" as const].filter((one) => one !== null);
    return lacks.length === 0 ? null : { bytes, files, task: task?.id ?? "", lacks };
  },
});

export interface RequiredStep extends AskedStep {
  readonly scale: Scale | null;
  readonly rigor: Rigor | null;
  /** Whether several agents work on the run. */
  readonly isMultiAgent: boolean;
  /** The file the plan names. Null where it names none. */
  readonly requirements: { readonly file: string; readonly isThere: boolean } | null;
}
export const requirementsAreThere = condition({
  name: "requirements-are-there",
  decides: "Once they are written, the requirements of a wave or an epic that several agents build at double rigor are there at every later step.",
  isAsked: ({ scale, rigor, isMultiAgent, ...asked }) => isAskedFrom(2)(asked) && (scale === "wave" || scale === "epic") && rigor === "double" && isMultiAgent,
  decide: ({ step, requirements }: RequiredStep): { readonly step: number; readonly file: string } | null => (requirements?.isThere === true ? null : { step, file: requirements?.file ?? "" }),
});

// ---- what was shown

export interface TestedStep extends AskedStep {
  /** When the plan has the full tests run. */
  readonly runs: Pick<NonNullable<PlanHeader["fullTestRuns"]>, "when">;
  /** Whether a task of the plan runs them before the reviews. */
  readonly isBeforeTheReviews: boolean;
  readonly state: HeadState;
}
/**
 * A commit may mend what a full test run found, so for a commit it is enough that there was one. Taken, the last steps want one that
 * holds for the version.
 */
export const stepHasItsFullTestRun = condition({
  name: "step-has-its-full-test-run",
  decides: "Where the plan owes a full test run, one was made by the evidence and by each step from the release's documents on, and by the reviews where it was to come before them. The release's documents and the release are taken only on one that passed for the version, or that the principal releases over.",
  isAsked: ({ runs, isBeforeTheReviews, ...asked }) =>
    runs.when !== "never" && (takesTheVersion(asked) || (isAskedFrom(STEP_OF_THE_EVIDENCE)(asked) && (asked.step !== STEP_OF_THE_REVIEWS || isBeforeTheReviews))),
  decide: ({ state, ...asked }: TestedStep): { readonly step: number; readonly why: Exclude<HeadState["is"], "passed" | "released-over">; readonly ran: string } | null => {
    if (isPassedOrReleasedOver(state.is) || (state.is !== "never-run" && !takesTheVersion(asked))) return null;
    return { step: asked.step, why: state.is, ran: "run" in state ? state.run.commit : "" };
  },
});

export interface WalkedStep extends AskedStep {
  readonly walk: PlanHeader["walk"];
  readonly criteria: readonly { readonly criterion: string; readonly state: CriterionState["is"] }[];
  /** The record of the newest walk, as it is found now. Null where none was recorded. */
  readonly newest: { readonly file: string; readonly is: "there" | "empty" | "absent" } | null;
}
export const shownCriteriaRestOnAWalk = condition({
  name: "shown-criteria-rest-on-a-walk",
  decides: "From the evidence on, once a criterion was shown, a walk through the real program is recorded too and its record says something, unless the plan says that it owes none.",
  isAsked: ({ walk, ...asked }) => walk !== "exempt" && isAskedFrom(STEP_OF_THE_EVIDENCE)(asked),
  decide: ({ step, criteria, newest }: WalkedStep): { readonly step: number; readonly why: "no-walk" | "empty" | "absent"; readonly file: string } | null => {
    if (newest?.is === "there" || !criteria.some(({ state }) => state === "shown" || state === "refuted")) return null;
    return { step, why: newest?.is ?? "no-walk", file: newest?.file ?? "" };
  },
});

export interface TriedStep extends AskedStep {
  /** The environments the plan names. */
  readonly stated: readonly Environment[];
  /** Those the newest walk says it was made in. */
  readonly covered: readonly string[];
}
type EnvironmentFault = "no-way" | "none-named" | "left-out" | "stated-as-untried" | "not-stated";
export const environmentsWereTried = condition({
  name: "environments-were-tried",
  decides: "The walk was made in every environment the plan names and in no other, but for those the plan says are not tried, and for each of these it says how it will be.",
  isAsked: ({ stated, ...asked }) => stated.length > 0 && isAskedFrom(STEP_OF_THE_EVIDENCE)(asked),
  decide: ({ step, stated, covered }: TriedStep): { readonly step: number; readonly why: EnvironmentFault; readonly environments: readonly string[] } | null => {
    const toTry = stated.filter(({ untried }) => untried === null).map(({ name }) => name);
    const more = covered.filter((name) => !toTry.includes(name));
    const isStated = (name: string): boolean => stated.some((one) => one.name === name);
    const faults: readonly (readonly [EnvironmentFault, readonly string[]])[] = [
      ["no-way", stated.filter(({ untried }) => untried !== null && isBlank(untried.until)).map(({ name }) => name)],
      // Where nothing is to be tried, nothing is asked of the walk.
      ...(toTry.length === 0 ? [] : [
        ["none-named", covered.length === 0 ? toTry : []], ["left-out", toTry.filter((name) => !covered.includes(name))],
        ["stated-as-untried", more.filter(isStated)], ["not-stated", more.filter((name) => !isStated(name))],
      ] as const),
    ];
    const wrong = faults.find(([, names]) => names.length > 0);
    return wrong === undefined ? null : { step, why: wrong[0], environments: wrong[1] };
  },
});

// ---- the reviews, and what else the release rests on

export interface CheckedStep extends AskedStep {
  /** What the project's release check came to for the version. `behind`: it passed for an earlier one. `none`: the project has no such check. */
  readonly releaseCheck: "none" | "passed" | "failed" | "behind" | "not-run";
}
type NotCovered = Extract<QuestionState, { readonly is: "not-covered" }>;
export interface ReviewedStep extends CheckedStep {
  /** Each question the plan asks of the reviews, and where it stands at the version. */
  readonly questions: readonly { readonly question: ReviewQuestion; readonly state: { readonly is: Exclude<QuestionState["is"], NotCovered["is"]> } | Pick<NotCovered, "is" | "owes"> }[];
}
export const stepHasItsReviews = condition({
  name: "step-has-its-reviews",
  decides: "From the reviews on, each question the plan asks has a newest review that did not fail, or the principal's waiver. The release's documents and the release are taken only where that review read up to the version, or a release check answers for the documents of a release written since.",
  isAsked: ({ step }) => step >= STEP_OF_THE_REVIEWS,
  decide: ({ questions, releaseCheck, ...asked }: ReviewedStep): {
    readonly step: number; readonly notRead: readonly string[]; readonly failing: readonly string[]; readonly notCovered: readonly string[]; readonly notChecked: readonly string[];
  } | null => {
    const those = (isOne: (state: ReviewedStep["questions"][number]["state"]) => boolean): readonly string[] => questions.filter(({ state }) => isOne(state)).map(({ question }) => question);
    // A project with no release check has nothing but a review to answer for what was committed since.
    const owesACheck = (state: ReviewedStep["questions"][number]["state"]): boolean => state.is === "not-covered" && state.owes === "release-check" && releaseCheck !== "none";
    const facts = {
      step: asked.step, notRead: those(({ is }) => is === "not-read"), failing: those(({ is }) => is === "failing"),
      notCovered: takesTheVersion(asked) ? those((state) => state.is === "not-covered" && !owesACheck(state)) : [], notChecked: takesTheVersion(asked) ? those(owesACheck) : [],
    };
    return facts.notRead.length + facts.failing.length + facts.notCovered.length + facts.notChecked.length === 0 ? null : facts;
  },
});

export const releaseCheckHasPassed = condition({
  name: "release-check-has-passed",
  decides: "Where the project has a release check, the release's documents and the release are taken only once it passed for the version.",
  isAsked: ({ releaseCheck, ...asked }) => releaseCheck !== "none" && takesTheVersion(asked),
  decide: ({ step, releaseCheck }: CheckedStep): { readonly step: number; readonly why: "failed" | "behind" | "not-run" } | null =>
    releaseCheck === "none" || releaseCheck === "passed" ? null : { step, why: releaseCheck },
});

export interface OwingStep extends AskedStep {
  /** The test files that landed failing, by the plan's leave, and have not passed since what they waited for came. */
  readonly owed: readonly { readonly suite: string; readonly until: string }[];
}
export const redLandingHasPassedSince = condition({
  name: "red-landing-has-passed-since",
  decides: "From the reviews on, every test file that was allowed to land failing has passed since what it waited for came.",
  isAsked: ({ step }) => step >= STEP_OF_THE_REVIEWS,
  decide: ({ step, owed }: OwingStep): { readonly step: number; readonly suites: readonly string[]; readonly until: readonly string[] } | null =>
    owed.length === 0 ? null : { step, suites: owed.map(({ suite }) => suite), until: owed.map(({ until }) => until) },
});

// ---- the release

export interface DocumentedStep extends AskedStep {
  /** The line `adrs:` of the plan. Null where it has none. */
  readonly records: readonly string[] | null;
  /** Those that are not there. */
  readonly absent: readonly string[];
}
export const releaseNamesItsDecisionRecords = condition({
  name: "release-names-its-decision-records",
  decides: "The release's documents name the records of the decisions made, each of which is there, or say that there are none and why.",
  isAsked: ({ step }) => step === STEP_OF_THE_DOCUMENTS,
  decide: ({ step, records, absent }: DocumentedStep): { readonly step: number; readonly why: "not-said" | "no-reason" | "absent"; readonly records: readonly string[] } | null => {
    const stated = recordsStated(records);
    if (stated.is === "not-said") return { step, why: "not-said", records: [] };
    if (stated.is === "none") return stated.hasReason ? null : { step, why: "no-reason", records: [] };
    return absent.length === 0 ? null : { step, why: "absent", records: absent };
  },
});

export interface MergedStep extends AskedStep {
  /** The states of the plan's tasks that merge the release. */
  readonly integrations: readonly TaskState["is"][];
  /** Whether the branch the release is merged into, as it was last fetched, holds the merge. */
  readonly merge: "seen" | "not-seen" | "not-known" | "no-branch";
  /** Whether the release was put off by the principal. */
  readonly isParked: boolean;
}
export const releaseIsMerged = condition({
  name: "release-is-merged",
  decides: "A commit of the release is made once the release is merged, and the branch it goes to shows that merge. A release that was put off asks for neither.",
  isAsked: ({ integrations, isParked, ...asked }) => isCommitIn(asked, STEP_OF_THE_RELEASE) && integrations.length > 0 && !isParked,
  decide: ({ step, integrations, merge }: MergedStep): { readonly step: number; readonly why: "not-landed" | "not-seen" | "not-known" } | null => {
    if (!integrations.includes("landed")) return { step, why: "not-landed" };
    return merge === "seen" || merge === "no-branch" ? null : { step, why: merge };
  },
});

export interface TidyStep extends AskedStep {
  /** The worktrees of the run's tasks that are still there. */
  readonly standing: readonly { readonly worktree: string; readonly kind: Task["kind"] }[];
}
export const noWorktreeIsLeft = condition({
  name: "no-worktree-is-left",
  decides: "Once the release is merged no worktree of a task is left, but for one of a correction, which comes after the release.",
  isAsked: (asked) => isCommitIn(asked, STEP_OF_THE_RELEASE),
  decide: ({ step, standing }: TidyStep): { readonly step: number; readonly worktrees: readonly string[] } | null => {
    const worktrees = standing.filter(({ kind }) => kind !== "correction").map(({ worktree }) => worktree);
    return worktrees.length === 0 ? null : { step, worktrees };
  },
});

export interface RecordedStep extends AskedStep {
  readonly evidence: readonly Pick<Evidence, "step" | "name" | "value">[];
  readonly deployTarget: string | null;
}
/** By these words the plan or the entry says itself that nothing is owed. */
const saysNotOwed = (words: string): boolean => /^n\/a(:|$)/i.test(words);
const isDeployed = (target: string | null): boolean => target !== null && !isBlank(target) && !saysNotOwed(target) && target.toLowerCase() !== "none";
const OF_THE_TIDYING = ["cleanup", "temporary-files-removed", "tasks-done"] as const satisfies readonly EvidenceName[];
const OF_A_DEPLOYMENT = ["deployed", "verified", "monitored"] as const satisfies readonly EvidenceName[];
export const stepHasItsEvidence = condition({
  name: "step-has-its-evidence",
  decides: "A commit of the release is made once its tidying is recorded, and one of the last step once the release is recorded as delivered and, where it is deployed, as deployed, verified and monitored.",
  isAsked: (asked) => isCommitIn(asked, STEP_OF_THE_RELEASE, LAST_STEP),
  decide: ({ step, evidence, deployTarget }: RecordedStep): { readonly step: number; readonly missing: readonly string[] } | null => {
    const recorded = evidence.filter((one) => one.step === step);
    const hasNothingToTidy = recorded.some(({ name, value }) => name === "cleanup" && saysNotOwed(value));
    const owed: readonly EvidenceName[] = step === LAST_STEP ? ["delivered", ...(isDeployed(deployTarget) ? OF_A_DEPLOYMENT : [])] : hasNothingToTidy ? [] : OF_THE_TIDYING;
    const missing = owed.filter((name) => !recorded.some((one) => one.name === name));
    return missing.length === 0 ? null : { step, missing };
  },
});

// ---- criteria

export const criterionIsDue = chooses({
  name: "criterion-is-due",
  decides: "A criterion is owed once its task is done, or the run has gone past that task's step. One of the last step is owed once the release is delivered.",
  appliesTo: "tool",
  decide: (criterion: AwaitedCriterion): boolean => isDue(criterion),
});

export interface EvidentStep extends AskedStep {
  readonly evident: readonly {
    readonly criterion: string;
    readonly state: CriterionState["is"];
    readonly isDue: boolean;
    /** Whether the file that shows it can be found now. Null where it has none. */
    readonly isFileThere: boolean | null;
  }[];
}
export const criterionHasItsEvidence = condition({
  name: "criterion-has-its-evidence",
  decides: "From the reviews on, and so before the release is taken, each criterion that is due was shown, or waived by the principal. From the evidence on what shows a criterion is still there to be read.",
  // The release rests on what was shown, and the word on a criterion says nothing of that: it is not owed on each, and a walk may fail after it was given.
  isAsked: ({ step }) => step >= STEP_OF_THE_EVIDENCE,
  decide: ({ step, evident }: EvidentStep): { readonly step: number; readonly notShown: readonly string[]; readonly failed: readonly string[]; readonly fileGone: readonly string[] } | null => {
    const those = (which: (one: EvidentStep["evident"][number]) => boolean): readonly string[] => evident.filter((one) => one.isDue && which(one)).map(({ criterion }) => criterion);
    const isAwaited = step > STEP_OF_THE_EVIDENCE;
    const facts = {
      step, notShown: those(({ state }) => isAwaited && state === "not-shown"), failed: those(({ state }) => isAwaited && state === "failed"),
      fileGone: those(({ state, isFileThere }) => (state === "shown" || state === "refuted") && isFileThere === false),
    };
    return facts.notShown.length + facts.failed.length + facts.fileGone.length === 0 ? null : facts;
  },
});

export interface WordedStep extends AskedStep {
  readonly judged: readonly {
    readonly criterion: string;
    readonly tier: TestTier;
    readonly state: CriterionState["is"];
    readonly isDue: boolean;
    /** Whether the principal said that they saw it. */
    readonly isSeen: boolean;
    /** What it still waits on beside its evidence, as the reviews and the rulings on it come to. */
    readonly owes: ReturnType<typeof wordOwed>;
  }[];
}
/** One that a review refuted waits for the ruling on that first. Where no ruling is asked for, it waits for the principal as any other. */
const waitsToBeSeen = ({ tier, state, isSeen, owes }: WordedStep["judged"][number]): boolean => tier === "human" && !isSeen && (state === "shown" || (state === "refuted" && owes === "nothing"));
export const criterionHasTheWordItOwes = condition({
  name: "criterion-has-the-word-it-owes",
  decides: "From the reviews on each criterion that is due has the word of an evidence review, and from the release on one that confirms it or the principal's ruling.",
  isAsked: ({ step }) => step >= STEP_OF_THE_REVIEWS,
  decide: ({ step, judged }: WordedStep): { readonly step: number; readonly word: readonly string[]; readonly ruling: readonly string[] } | null => {
    const those = (what: "word-of-the-review" | "ruling"): readonly string[] =>
      judged.filter((one) => one.isDue && one.owes === what && !(step >= STEP_OF_THE_RELEASE && waitsToBeSeen(one))).map(({ criterion }) => criterion);
    const facts = { step, word: those("word-of-the-review"), ruling: those("ruling") };
    return facts.word.length + facts.ruling.length === 0 ? null : facts;
  },
});
/** No agent's word takes its place, so it is asked at single rigor too. */
export const criterionIsSeenByThePrincipal = condition({
  name: "criterion-is-seen-by-the-principal",
  decides: "From the release on each criterion a person is to see, once it was shown, has the principal's direction that they saw it.",
  isAsked: ({ step }) => step >= STEP_OF_THE_RELEASE,
  decide: ({ step, judged }: WordedStep): { readonly step: number; readonly criteria: readonly string[] } | null => {
    const criteria = judged.filter(waitsToBeSeen).map(({ criterion }) => criterion);
    return criteria.length === 0 ? null : { step, criteria };
  },
});

// ---- taking the last steps

export interface ReleasedStep extends ApprovedStep {
  /** Whether the plan merges a release. */
  readonly isMerged: boolean;
  /** The commit the principal approved. Null where the approval names none. */
  readonly approvedAt: Id<"commit"> | null;
  /** Null in a repository that has no commit yet. */
  readonly head: Id<"commit"> | null;
  /** What was committed between the two. */
  readonly since: CommitsSince;
}
export const versionIsApprovedForRelease = condition({
  name: "version-is-approved-for-release",
  decides: "The release is taken at the version the principal approved, or at a later one that differs from it in prose alone and in no document a release writes.",
  isAsked: ({ step, before, isMerged }) => step === STEP_OF_THE_RELEASE && before === "next-step" && isMerged,
  decide: ({ approvals, approvedAt, head, since }: ReleasedStep): { readonly head: string; readonly approved: string; readonly why: "no-version" | "absent" | "no-commit" | "changed-since" | "elsewhere" | "not-read" } | null => {
    if (head === null) return { head: "", approved: "", why: "no-version" };
    if (!isApproved(approvalIn(approvals, RELEASE))) return { head, approved: "", why: "absent" };
    if (approvedAt === null) return { head, approved: "", why: "no-commit" };
    if (typeof since === "string") return { head, approved: approvedAt, why: since };
    return since.every(({ changes }) => changes === "prose") ? null : { head, approved: approvedAt, why: "changed-since" };
  },
});

/** In the order they are asked: what the plan is, what was approved, what was made and shown, what the reviews say, and the release. */
export const conditionRules = [
  commitIsJudgedByASoundPlan, stepFollowsAnApproval, workHasABranchAndABase, requirementsAreThere, workBeginsOnAnApprovedPlan, prototypeShowsNoCriterion, loadedTextGrowsByApproval,
  shownCriteriaRestOnAWalk, environmentsWereTried, stepHasItsFullTestRun, stepHasItsReviews, releaseCheckHasPassed, redLandingHasPassedSince,
  releaseNamesItsDecisionRecords, releaseIsMerged, noWorktreeIsLeft, stepHasItsEvidence,
  criterionHasItsEvidence, criterionHasTheWordItOwes, criterionIsSeenByThePrincipal, versionIsApprovedForRelease,
] as const;

export const lastStepIsTheCloseOuts = refuses({
  name: "last-step-is-the-close-outs",
  decides: "The last step is taken by the close-out, together with the delivery of the release, and by nothing else.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ step, before }: AskedStep): { readonly step: number } | null => (step === LAST_STEP && before === "next-step" ? { step } : null),
});
export const runStandsAtTheStep = tells({
  name: "run-stands-at-the-step",
  decides: "Where the run stands at the step it is to take, nothing is recorded and the agent is told.",
  appliesTo: "tool",
  decide: ({ step, before, now }: AskedStep & { readonly now: Step }): { readonly step: number } | null => (before === "next-step" && step === now ? { step } : null),
});
export const releaseGoesWhereItsEpicDoes = tells({
  name: "release-goes-where-its-epic-does",
  decides: "A plan that merges its release into another branch than the plan of its epic names is told of it, and goes on.",
  appliesTo: "tool",
  decide: ({ own, ofTheEpic, ...asked }: AskedStep & { readonly own: string | null; readonly ofTheEpic: string | null }): { readonly own: string; readonly ofTheEpic: string } | null =>
    isCommitIn(asked, STEP_OF_THE_RELEASE) && own !== null && ofTheEpic !== null && own !== ofTheEpic ? { own, ofTheEpic } : null,
});

export const stepRules = [
  stepOfACommit, taskOfACommitIsNotAhead, commitLandsWhereItCanBeTold, ...conditionRules, writingAgentStartsOnAnApprovedPlan,taskHasTheApprovalsItWaitsFor, criterionIsDue,
  lastStepIsTheCloseOuts, runStandsAtTheStep, releaseGoesWhereItsEpicDoes,
] as const;
