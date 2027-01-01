// Which agents an instruction of the run binds. What an agent is told at its start and what its work is held to both rest on it.
import type { TaskId } from "../../core/ids.ts";
import type { Instruction } from "../run/types.ts";

/** One that names no task binds every agent. One that names a task binds no agent that has none. */
export const bindsTask = (instruction: Pick<Instruction, "task">, task: TaskId | null): boolean => instruction.task === null || instruction.task === task;
