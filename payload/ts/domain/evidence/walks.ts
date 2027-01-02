// The walks a plan asks for, and which of them nobody has recorded yet.
import type { TaskId } from "../../core/ids.ts";
import type { Plan } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";

/** What is known of the walks of a run. */
export interface KnownWalks extends Pick<RunState, "walks"> {
  /** Whether a task has landed or was dropped. */
  readonly isOver: (task: TaskId) => boolean;
  /** The place of a file a task names, as the place of a recorded walk is given. */
  readonly placeOf: (named: string) => string;
}
/**
 * The walks still to be recorded, in the order of the plan. A walk is a task of that kind alone, whatever its record is called. It is
 * recorded once the run has a walk from a file the task names, and one that is over is owed by nobody.
 */
export const walksStillOwed = ({ tasks }: Pick<Plan, "tasks">, { walks, isOver, placeOf }: KnownWalks): readonly TaskId[] =>
  [...tasks.values()].filter(({ id, kind }) => kind === "walk" && !isOver(id))
    .filter(({ files, artifact }) => ![...(artifact === null ? [] : [artifact]), ...files.map(({ path }) => path)].some((named) => walks.some(({ file }) => file === placeOf(named))))
    .map(({ id }) => id);
