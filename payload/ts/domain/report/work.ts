// What the work of a run came to: the time each task was worked on, how many were at work at once, and the minutes its plan gave them.
import type { TaskId } from "../../core/ids.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";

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
