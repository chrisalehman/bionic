// The landing queue: which tasks of a run wait to land, and in what order.
import type { TaskId } from "../../core/ids.ts";
import { refuses, tells } from "../../core/rule.ts";
import type { RunState, TaskState } from "../run/types.ts";
import type { LandingQueue } from "./types.ts";

/**
 * The tasks of one run that wait to land, in the order each was first said ready. It is worked out from that run's record alone, and a run
 * has a working branch of its own, so no task of another run is ever before one of these. A task with no worktree has nothing to merge, and
 * lands as a record.
 */
export const landingQueueOf = ({ tasks }: Pick<RunState, "tasks">): LandingQueue =>
  [...tasks].flatMap(([task, state]) => {
    const worktree = state.is === "ready" ? state.started.worktree : null;
    return state.is === "ready" && worktree !== null ? [{ ...state, task, worktree }] : [];
  }).toSorted((a, b) => a.place - b.place);

/** The tasks that land before this one. Empty for the first, and for a task that does not wait. */
export const tasksBefore = (queue: LandingQueue, task: TaskId): readonly TaskId[] =>
  queue.slice(0, Math.max(0, queue.findIndex((one) => one.task === task))).map((one) => one.task);

interface InQueue {
  readonly queue: LandingQueue;
  readonly task: TaskId;
}

type Behind = { readonly task: string; readonly behind: readonly string[] };
export const landingWaitsItsTurn = tells({
  name: "landing-waits-its-turn",
  decides: "The tasks of a run land one after another, in the order they were said ready, since each is checked on the branch as the one before it left it.",
  appliesTo: "tool",
  decide: ({ queue, task }: InQueue): Behind | null => {
    const behind = tasksBefore(queue, task);
    return behind.length === 0 ? null : { task, behind };
  },
});

interface Withdrawn {
  readonly task: TaskId;
  readonly is: TaskState["is"];
}
export const noWithdrawalOfLandedTask = refuses({
  name: "no-withdrawal-of-landed-task",
  decides: "A task that landed is not taken out of the landing queue: its work is in the working branch.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, is }: Withdrawn): { readonly task: string } | null => (is === "landed" ? { task } : null),
});

type NotQueued = { readonly task: string; readonly queue: readonly string[] };
export const noWithdrawalOfTaskNotQueued = refuses({
  name: "no-withdrawal-of-task-not-queued",
  decides: "Only a task that waits to land is taken out of the landing queue.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ queue, task, is }: InQueue & Withdrawn): NotQueued | null =>
    (is === "landed" || queue.some((one) => one.task === task) ? null : { task, queue: queue.map((one) => one.task) }),
});

export const queueRules = [landingWaitsItsTurn, noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued] as const;
