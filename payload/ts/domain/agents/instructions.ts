// Which agents an instruction of the run binds. What an agent is told at its start and what its work is held to both rest on it.
import type { AgentId, TaskId } from "../../core/ids.ts";
import type { Instruction } from "../run/types.ts";

/** The agent is null while its id is not known. One for an agent binds that one alone. Any other binds the agents of its task, and every agent where it names none: one that names a task binds no agent that has none. */
export const binds = (instruction: Pick<Instruction, "task" | "agent">, { task, agent }: { readonly task: TaskId | null; readonly agent: AgentId | null }): boolean =>
  instruction.agent === null ? instruction.task === null || instruction.task === task : instruction.agent === agent;
