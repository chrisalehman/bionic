// What an instruction of the run is: which agents it binds, which message to an agent is one, and which has to live on after the run. What
// an agent is told at its start and what its work is held to rest on whom it binds.
import type { AgentId, TaskId } from "../../core/ids.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { Instruction } from "../run/types.ts";
import { isReadOnly } from "./roles.ts";

/** The agent is null while its id is not known. One for an agent binds that one alone. Any other binds the agents of its task, and every agent where it names none: one that names a task binds no agent that has none. */
export const binds = (instruction: Pick<Instruction, "task" | "agent">, { task, agent }: { readonly task: TaskId | null; readonly agent: AgentId | null }): boolean =>
  instruction.agent === null ? instruction.task === null || instruction.task === task : instruction.agent === agent;

interface Bound {
  readonly to: "every-agent" | "task" | "agent";
  /** Which task or which agent. Empty for every agent. */
  readonly of: string;
}
/** Whom it is for. One for an agent is for that one also where its task is kept with it, as it is of a message. */
export const boundBy = ({ task, agent }: Pick<Instruction, "task" | "agent">): Bound =>
  agent !== null ? { to: "agent", of: agent } : task !== null ? { to: "task", of: task } : { to: "every-agent", of: "" };

/** Whether it still waits for a place where it lives on after the run. One for a single agent, as a message to it is, ends with the work of that agent. */
export const needsAHome = ({ agent, settled }: Pick<Instruction, "agent" | "settled">): boolean => agent === null && settled === null;

/** A message to an agent of the run, with what is known of both as it is sent. */
export interface MessageToWrite {
  /** The agent that sends it. Null for the orchestrator. */
  readonly from: AgentId | null;
  readonly isText: boolean;
  readonly words: string;
  /** The type of the agent it goes to. */
  readonly role: string | null;
  /** Whether the entry of that agent was open before the message. */
  readonly isOpen: boolean;
  readonly hasLanded: boolean;
  /** Whether the plan of the run was ever approved. */
  readonly isApproved: boolean;
}
/**
 * The orchestrator's words to an agent that may write bind it as an instruction does, so that no work of its own lands before it has read
 * them. Before the plan is approved there is no such work, and after a landing or once its entry was closed there is none any more.
 */
export const isAnInstruction = ({ from, isText, words, role, isOpen, hasLanded, isApproved }: MessageToWrite): boolean =>
  from === null && isText && !isBlank(words) && !isReadOnly(role) && isOpen && !hasLanded && isApproved;
