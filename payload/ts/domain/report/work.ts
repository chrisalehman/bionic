// What the work of a run came to: the time each task was worked on, how many were at work at once, and the minutes its plan gave them.
import type { TaskId } from "../../core/ids.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Plan, Task } from "../plan/types.ts";
import type { RunState, TaskState } from "../run/types.ts";
import { isAtWork } from "../steps/asked.ts";
import type { AddedFor, Amount, RunSheet, TimeTaken } from "./types.ts";

/** The nearest whole minute, and the later one of two as near. */
export const wholeMinutes = (seconds: number): number => Math.floor(seconds / 60 + 0.5);
/** What a part is of the whole, in whole percent. Null where the whole is nothing. */
export const shareOf = (part: number, whole: number): number | null => (whole > 0 ? Math.floor((part / whole) * 100 + 0.5) : null);

export const stateOfTask = ({ tasks }: Pick<RunState, "tasks">, task: TaskId): TaskState => tasks.get(task) ?? { is: "pending" };

export interface WorkedTime {
  /** When it was started first. */
  readonly began: Timestamp;
  /** From each start to the drop or the landing that ended it. */
  readonly seconds: number;
  /** The start that nothing has ended yet. Null where the task is not at work. */
  readonly since: Timestamp | null;
  readonly landedAt: Timestamp | null;
}

/**
 * The time each task was worked on, for those the record shows a start of. A landing that came back and another start while it is at work
 * end nothing, for its agent or the next one goes on with the same work. Nothing counts after the landing.
 */
export function timeAtWork(entries: readonly RunEntry[]): ReadonlyMap<TaskId, WorkedTime> {
  const worked = new Map<TaskId, WorkedTime>();
  for (const { at, entry } of entries) {
    if (entry.kind !== "task-started" && entry.kind !== "task-dropped" && entry.kind !== "landed") continue;
    const before = worked.get(entry.task);
    if (before !== undefined && before.landedAt !== null) continue;
    if (entry.kind === "task-started") worked.set(entry.task, before === undefined ? { began: at, seconds: 0, since: at, landedAt: null } : { ...before, since: before.since ?? at });
    else if (before !== undefined) {
      const seconds = before.seconds + (before.since === null ? 0 : secondsOf(at) - secondsOf(before.since));
      worked.set(entry.task, { ...before, seconds, since: null, landedAt: entry.kind === "landed" ? at : null });
    }
  }
  return worked;
}

// ---- the tasks by what became of them

/** A task whose size the plan does not say counts as one of no minutes. */
export const amountOf = (tasks: readonly Task[]): Amount => ({ tasks: tasks.length, minutes: tasks.reduce((sum, { minutes }) => sum + (minutes ?? 0), 0) });

/** The plan as it is now, the run, and each text of the plan that was approved, the first one first. None before the first approval. */
export interface PlannedWork {
  readonly plan: Plan;
  readonly run: Pick<RunState, "tasks" | "resolutions" | "causeLinks">;
  readonly approvedPlans: readonly Plan[] | "not-read";
}
/** What was planned and what was added is asked of the plan as it was approved first. A task it has not was added, and for a finding where one names it. */
export function workAdded({ plan, run, approvedPlans }: PlannedWork): Pick<RunSheet, "planned" | "added" | "addedFor"> {
  if (approvedPlans === "not-read") return { planned: null, added: null, addedFor: null };
  const [first, ...later] = approvedPlans;
  const { planned = [], added = [] } = Object.groupBy(plan.tasks.values(), ({ id }) => (first === undefined || first.tasks.has(id) ? "planned" : "added"));
  const ofFindings = new Set([...run.resolutions, ...run.causeLinks].map(({ task }) => task));
  const because = (task: TaskId): AddedFor => (ofFindings.has(task) ? "finding" : later.some(({ tasks }) => tasks.has(task)) ? "approved-change" : "own-call");
  return { planned: amountOf(planned), added: amountOf(added), addedFor: added.map(({ id }) => ({ task: id, because: because(id) })) };
}

/** What became of the tasks of the plan. */
export function workDone({ plan, run }: Pick<PlannedWork, "plan" | "run">): Pick<RunSheet, "dropped" | "landed" | "landedShare" | "left" | "lastLandingAt"> {
  const { dropped = [], landed = [], left = [] } = Object.groupBy(plan.tasks.values(), ({ id }) => {
    const { is } = stateOfTask(run, id);
    return is === "dropped" || is === "landed" ? is : "left";
  });
  const live = amountOf([...landed, ...left]).minutes;
  const landedAt = [...run.tasks.values()].flatMap((state) => (state.is === "landed" ? [state.landed.at] : []));
  return {
    dropped: amountOf(dropped), landed: amountOf(landed), landedShare: shareOf(amountOf(landed).minutes, live), left: amountOf(left),
    lastLandingAt: landedAt.toSorted((a, b) => secondsOf(a) - secondsOf(b)).at(-1) ?? null,
  };
}

// ---- the time they took

/** The landed tasks of a list whose time is known, against the minutes the plan gave them. */
export function timeTakenBy(landed: readonly Task[], worked: ReadonlyMap<TaskId, WorkedTime>): TimeTaken {
  const timed = landed.flatMap((task) => {
    const time = worked.get(task.id);
    return time === undefined ? [] : [{ task, time }];
  });
  return { tasks: timed.length, minutes: wholeMinutes(timed.reduce((sum, { time }) => sum + time.seconds, 0)), planned: amountOf(timed.map(({ task }) => task)).minutes };
}

/**
 * How many tasks were at work at once, each from its first start to its landing or to now: the most, and the number that was reached or
 * not passed for half the time any task was at work. Null where that is no time at all. What was dropped is left out.
 */
export function atWorkAtOnce({ plan, run }: Pick<PlannedWork, "plan" | "run">, worked: ReadonlyMap<TaskId, WorkedTime>, now: Timestamp): RunSheet["atOnce"] {
  const spans = [...plan.tasks.keys()].flatMap((id) => {
    const time = worked.get(id);
    const state = stateOfTask(run, id);
    const end = state.is === "landed" ? state.landed.at : isAtWork(state.is) ? now : null;
    return time === undefined || end === null || end <= time.began ? [] : [{ from: secondsOf(time.began), to: secondsOf(end) }];
  });
  const moments = [...new Set(spans.flatMap(({ from, to }) => [from, to]))].toSorted((a, b) => a - b);
  const stretches = moments.slice(1).flatMap((to, before) => {
    const from = moments[before] ?? to;
    const count = spans.filter((span) => span.from <= from && span.to >= to).length;
    return count === 0 ? [] : [{ count, seconds: to - from }];
  }).toSorted((a, b) => a.count - b.count);
  const all = stretches.reduce((sum, { seconds }) => sum + seconds, 0);
  let passed = 0;
  const middle = stretches.find(({ seconds }) => (passed += seconds) * 2 >= all);
  const most = stretches.at(-1);
  return middle === undefined || most === undefined ? null : { median: middle.count, most: most.count };
}
