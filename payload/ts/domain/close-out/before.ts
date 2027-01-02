// What a close-out asks before it does anything: that the run is at its release, that nobody works on it any more, that nothing is
// owed which the close could not put right afterwards, and that the release is merged.
import type { Id, RunName, TaskId } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import type { HeldAgent } from "../agents/entries.ts";
import { agentName, isOpen } from "../agents/entries.ts";
import { needsAHome } from "../agents/instructions.ts";
import type { CriterionState } from "../evidence/types.ts";
import { LAST_STEP, STEP_OF_THE_RELEASE } from "../plan/steps.ts";
import type { Step } from "../plan/types.ts";
import type { Instruction } from "../run/types.ts";
import { stepHasItsEvidence } from "../steps/condition-rules.ts";

export const closeOutBeginsAtTheReleaseStep = refuses({
  name: "close-out-begins-at-the-release-step",
  decides: "A run is closed out at the step of its release and at no other.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ step }: { readonly step: Step }): { readonly step: number; readonly asked: number } | null => (step === STEP_OF_THE_RELEASE ? null : { step, asked: STEP_OF_THE_RELEASE }),
});

// ---- who is still at work

interface AgentsOfARun {
  readonly run: RunName;
  /** The agents of every session that had some of the run. */
  readonly held: readonly HeldAgent[] | "not-read";
  /** The tasks that landed or were dropped. */
  readonly over: ReadonlySet<TaskId>;
}
export const closeOutWaitsForAgentsAtWork = refuses({
  name: "close-out-waits-for-agents-at-work",
  decides: "No run is closed out while an agent has a task of it that is not over, whichever session started it. Where the agents of a session could not be read, nobody knows that there is none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ run, held, over }: AgentsOfARun): { readonly tasks: readonly string[]; readonly agents: readonly string[]; readonly isRead: boolean } | null => {
    if (held === "not-read") return { tasks: [], agents: [], isRead: false };
    const atWork = held.flatMap(({ entry }) => (entry.run === run && entry.task !== null && !over.has(entry.task) && isOpen(entry) ? [{ task: entry.task, agent: agentName(entry) }] : []));
    return atWork.length === 0 ? null : { tasks: [...new Set(atWork.map(({ task }) => task))], agents: atWork.map(({ agent }) => agent), isRead: true };
  },
});

// ---- what is still owed

const OF_A_DEPLOYMENT = ["deployed", "verified", "monitored"] as const;
/** Whether these words alone stand there, which a person writes to come back to. */
const KEEPS_A_PLACE = /^(?:todo|pending|in progress|inprogress|xxx|tbd|placeholder)$/i;
/** What the last step would miss with these words in its record. To write such words down is to say that it was done. */
const missingWith = (target: string | null, said: readonly (typeof OF_A_DEPLOYMENT)[number][]): readonly string[] =>
  stepHasItsEvidence.decide({
    step: LAST_STEP, before: "commit", deployTarget: target,
    evidence: [{ step: LAST_STEP, name: "delivered", value: "" }, ...said.map((name) => ({ step: LAST_STEP, name, value: "" }) as const)],
  })?.missing ?? [];

interface ToldDeployment extends Readonly<Record<(typeof OF_A_DEPLOYMENT)[number], string | null>> {
  /** What the plan says of where the release is deployed. Null where it says nothing. */
  readonly target: string | null;
}
export const deploymentIsToldWhereOneIsOwed = refuses({
  name: "deployment-is-told-where-one-is-owed",
  decides: "Where the plan names a place the release is deployed to, the close-out is told what was deployed, how it was seen to work and how it is watched, each in words that say something. Where the plan names none it is told nothing of the kind.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (told: ToldDeployment): { readonly target: string; readonly why: "missing" | "not-owed"; readonly of: readonly string[] } | null => {
    const target = told.target ?? "";
    if (missingWith(told.target, []).length === 0) {
      const given = OF_A_DEPLOYMENT.filter((name) => told[name] !== null);
      return given.length === 0 ? null : { target, why: "not-owed", of: given };
    }
    const missing = missingWith(told.target, OF_A_DEPLOYMENT.filter((name) => {
      const words = told[name] ?? "";
      return !isBlank(words) && !KEEPS_A_PLACE.test(trimmed(words.trimEnd()));
    }));
    return missing.length === 0 ? null : { target, why: "missing", of: missing };
  },
});

export interface CriterionAtTheEnd {
  readonly criterion: string;
  readonly state: CriterionState["is"];
  /** The task that is to show it. Null where the plan names none of its own. */
  readonly task: { readonly step: Step; readonly isDone: boolean } | null;
  /** Whether what shows it is an act of the close-out itself, which cannot be asked for before it is done. */
  readonly isMeasuredByTheCloseOut: boolean;
}
export const closeOutLeavesNoCriterionOwed = refuses({
  name: "close-out-leaves-no-criterion-owed",
  decides: "A criterion of the last step is shown or waived before the run is closed out, except one that only the close-out itself can show. Those of earlier steps were asked for there.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (criteria: readonly CriterionAtTheEnd[]): { readonly criteria: readonly string[] } | null => {
    const owed = criteria.filter(({ state, task, isMeasuredByTheCloseOut }) => task?.step === LAST_STEP && state !== "shown" && state !== "waived" && !isMeasuredByTheCloseOut);
    return owed.length === 0 ? null : { criteria: owed.map(({ criterion }) => criterion) };
  },
});

export const standingInstructionHasAHome = refuses({
  name: "standing-instruction-has-a-home",
  decides: "Each instruction that stands at the end of a run for more than one agent was given a place where it lives on. One that could not be read may be one that has none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (standing: readonly Instruction[] | "not-read"): { readonly instructions: readonly string[]; readonly words: readonly string[]; readonly isRead: boolean } | null => {
    if (standing === "not-read") return { instructions: [], words: [], isRead: false };
    const open = standing.filter(needsAHome);
    return open.length === 0 ? null : { instructions: open.map(({ instruction }) => instruction), words: open.map(({ words }) => words), isRead: true };
  },
});

// ---- the merge

/** Whether the release was seen merged. What was not seen is no merge, whatever the reason. */
export type SeenMerge =
  | { readonly is: "merged"; readonly commit: Id<"commit"> }
  | { readonly is: "not-merged"; /** The address of the pull request. */ readonly request: string | null; readonly cause: string }
  | { readonly is: "closed"; readonly request: string }
  | { readonly is: "not-read"; readonly cause: string };
export interface MergeToFind {
  readonly branch: string;
  /** Null where the branch is not there. */
  readonly head: Id<"commit"> | null;
  readonly into: string;
  /** The tasks that correct the release after it was merged and are not over. */
  readonly corrections: readonly TaskId[];
  readonly merge: SeenMerge;
}
type NoMerge = {
  readonly why: "no-branch" | "correction-open" | Exclude<SeenMerge["is"], "merged">;
  readonly branch: string; readonly head: string; readonly into: string; readonly tasks: readonly string[]; readonly request: string; readonly cause: string;
};
export const closeOutFollowsTheMerge = refuses({
  name: "close-out-follows-the-merge",
  decides: "A run that was not put off is closed out once its working branch was seen merged, with no correction of it still open. A merge that could not be read was not seen.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, head, into, corrections, merge }: MergeToFind): NoMerge | null => {
    const found = { branch, head: head ?? "", into, tasks: [], request: "", cause: "" };
    if (head === null) return { ...found, why: "no-branch" };
    if (merge.is === "merged") return corrections.length === 0 ? null : { ...found, why: "correction-open", tasks: corrections };
    return { ...found, why: merge.is, request: "request" in merge ? merge.request ?? "" : "", cause: "cause" in merge ? merge.cause : "" };
  },
});

export const beforeRules = [
  closeOutBeginsAtTheReleaseStep, closeOutWaitsForAgentsAtWork, deploymentIsToldWhereOneIsOwed, closeOutLeavesNoCriterionOwed, standingInstructionHasAHome, closeOutFollowsTheMerge,
] as const;
