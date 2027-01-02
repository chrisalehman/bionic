// How a refusal names the tasks a plan has, where it was asked about one it does not have.
import type { FactsByRule } from "../domain/declared.ts";

export const tasksOfPlan = ({ tasks }: Pick<FactsByRule["named-task-is-of-the-plan"], "tasks">): string => (tasks.length === 0 ? "The plan has no task." : `Its tasks are: ${tasks.join(", ")}.`);
