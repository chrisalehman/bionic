// A landing the orchestrator makes where the agent cannot ask for its own, and one somebody made with git alone. Both end in the entry every
// landing has. What a landing by hand is not asked is the queue and what only an agent can answer; each other rule is asked as ever.
import type { Id, TaskId, WorktreeId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { TaskState } from "../run/types.ts";
import type { LandingQueue } from "./types.ts";

type Commit = Id<"commit">;
type Entry<Kind extends RunEntry["entry"]["kind"]> = Extract<RunEntry["entry"], { readonly kind: Kind }>;
interface OfTask {
  readonly task: TaskId;
}

interface ToSayReady extends OfTask {
  readonly state: TaskState;
  readonly worktree: WorktreeId;
  /** The head of its branch. */
  readonly commit: Commit;
}
/** A landing is prepared and recorded only for a task the run knows to be ready, so a task nobody said ready is said so here. */
export const landingByHandSaysItsTaskReady = chooses({
  name: "landing-by-hand-says-its-task-ready",
  decides: "A landing by hand says its task ready with the commit its worktree stands at, and starts the task where no agent was started for it.",
  appliesTo: "tool",
  decide: ({ task, state, worktree, commit }: ToSayReady): readonly (Entry<"task-started"> | Entry<"task-ready">)[] => {
    if (state.is === "landed" || state.is === "dropped" || (state.is === "ready" && state.ready.commit === commit)) return [];
    return [...(state.is === "pending" ? [{ kind: "task-started", task, worktree } as const] : []), { kind: "task-ready", task, commit }];
  },
});

export const landingByHandWaitsForNone = chooses({
  name: "landing-by-hand-waits-for-none",
  decides: "A landing by hand does not wait behind the tasks that were ready before it.",
  appliesTo: "tool",
  decide: ({ queue, task }: OfTask & { readonly queue: LandingQueue }): LandingQueue => queue.filter((one) => one.task === task),
});

interface NamedTests extends OfTask {
  /** The branch of the task. */
  readonly branch: string;
  /** The commit as the call names it. */
  readonly passedAt: string;
  /** Whether the branch holds it. Null where it names no commit. */
  readonly isHeld: boolean | null;
}
type NotThere = { readonly task: string; readonly branch: string; readonly passedAt: string; readonly isThere: boolean };
/** That they passed is the caller's word. What can be seen is that they passed on work that lands. */
export const testsNamedByHandPassedInTheWork = refuses({
  name: "tests-named-by-hand-passed-in-the-work",
  decides: "A landing by hand may name the tests that passed only with a commit that the branch of the task holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, branch, passedAt, isHeld }: NamedTests): NotThere | null => (isHeld === true ? null : { task, branch, passedAt, isThere: isHeld !== null }),
});

/** What was done by hand, as its entry says it. The task is null where none is named yet. */
export const actionByHand = (task: TaskId | null): string => `land ${task ?? ""}`;
export const landingByHandLeavesItsReason = chooses({
  name: "landing-by-hand-leaves-its-reason",
  decides: "A landing by hand leaves beside its entry what was done and why, as every action made by hand does, and only once the task landed.",
  appliesTo: "tool",
  decide: ({ landed, why, direction }: { /** Null where the working branch did not move. */ readonly landed: Entry<"landed"> | null; readonly why: string; /** The principal's. Null where the orchestrator decided on it alone. */ readonly direction: Entry<"manual-action">["direction"] }): Entry<"manual-action"> | null =>
    (landed === null ? null : { kind: "manual-action", action: actionByHand(landed.task), reason: why, direction }),
});

interface TaskOfTheMerge extends OfTask {
  readonly hasLanded: boolean;
  /** Whether the task waits to land and the branch holds the commit it was said ready with, which is or holds one that was made in its worktree. */
  readonly holdsReadyWork: boolean;
  /** The commits that were made in the task's worktree. A worktree stands at the head of the working branch from the start, so what its branch holds says nothing of whose work it is. */
  readonly made: readonly Commit[];
}
interface MergedWithGit {
  /** Where the working branch stands now. */
  readonly head: Commit;
  /** Whether a landing of the run has that commit, whatever task landed by it. */
  readonly isLanding: boolean;
  /** Every commit the branch got since the run's last landing, or since the run began. Null where git did not say. */
  readonly brought: readonly Commit[] | null;
  /** Every task of the run. One merge may bring the work of several, and the head is that of a landing once one of them has its entry. */
  readonly tasks: readonly TaskOfTheMerge[];
}
/** It is asked where the landing under way has no entry yet to add: of the two, that one knows which commit was checked. */
export const mergeByHandLandsItsTasks = chooses({
  name: "merge-by-hand-lands-its-tasks",
  decides: "A merge into the working branch that was made with git lands each task whose commits it brought, and nobody has to record it. Where whose work it was is not known, nothing is recorded.",
  appliesTo: "tool",
  decide: ({ head, isLanding, brought, tasks }: MergedWithGit): readonly Entry<"landed">[] => {
    const isBrought = ({ made }: TaskOfTheMerge): boolean => made.some((one) => brought?.includes(one) === true);
    return isLanding ? [] : tasks.filter((one) => !one.hasLanded && (one.holdsReadyWork || isBrought(one))).map(({ task }) => ({ kind: "landed", task, commit: head, how: "by-hand" }));
  },
});

export const byHandRules = [landingByHandSaysItsTaskReady, landingByHandWaitsForNone, testsNamedByHandPassedInTheWork, landingByHandLeavesItsReason, mergeByHandLandsItsTasks] as const;
