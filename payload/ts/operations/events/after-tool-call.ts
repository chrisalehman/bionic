// What the event after a tool call does: it joins an agent that was started to the entry made before its call, and tells an agent the
// instructions it has yet to be shown. It can refuse nothing, and the harness goes on where it is lost. So whatever a rule rests on was
// recorded before the call, such as the plan a file write gave the session, and nothing is recorded of that again.
import type { AgentStartCall } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { AddedContext } from "../../domain/declared.ts";
import { toldByAnother } from "../../domain/steps/instructions.ts";
import { instructionIsToldToItsAgent } from "../../domain/steps/question-rules.ts";
import { claimName } from "../../formats/change.ts";
import { agentJoin } from "../../formats/claims/agent-join.ts";
import { runRecord } from "../../formats/records/run-record.ts";
import { joinSlot } from "../admission.ts";
import type { Working } from "../apply.ts";
import { byThisCore } from "../caller.ts";
import { markShown } from "../instructions.ts";
import { failsOnUnread, recordAt, valueAt } from "../kept.ts";
import { openRunOfCall } from "../runs.ts";
import { sessionOf } from "../sessions.ts";

/** A tool call that did not fail, as the harness reports it. */
export interface ReportedEnd {
  readonly session: SessionId;
  /** The agent that made the call. Null for the main thread. */
  readonly agent: AgentId | null;
  readonly toolCall: ToolCallId;
  /** Null for a call that set no agent to work. `agent` is the one that was started, and null where the report names none. */
  readonly started: { readonly call: AgentStartCall; readonly agent: AgentId | null } | null;
}
/** What the event works with. `deadline` is the moment from which on its answer is not given. */
export interface UntilDeadline extends Working {
  readonly deadline: number;
}

export async function afterCall({ started, agent, ...by }: ReportedEnd, working: UntilDeadline): Promise<readonly AddedContext[]> {
  if (started !== null && started.call.how === "new" && started.agent !== null) await joinToItsEntry({ ...by, agent: started.agent, inBackground: started.call.background }, working);
  return agent === null ? [] : told({ ...by, agent }, working);
}

// ---- an agent that was started

interface StartedAgent extends Pick<ReportedEnd, "session" | "toolCall"> {
  readonly agent: AgentId;
  readonly inBackground: boolean;
}
/** A start the event before the call made no entry for, or whose entry it took back, is nobody's that bionic knows. The first agent that is joined to an entry is the one it is of. */
async function joinToItsEntry({ session, toolCall, agent, inBackground }: StartedAgent, working: Working): Promise<void> {
  const { store } = working;
  if (!(await sessionOf(session, store)).agents.entries.has(toolCall)) return;
  const ids = { "tool-call": toolCall };
  const change = await byThisCore(working, (by) => claimName(agentJoin, ids, { ...by, session, agent }));
  if (change.gave === "failed") throw new Error(`the agent was not joined to its entry: ${change.why}`);
  // Where it was joined before, by this same report, only its slot may still be owed.
  if ((await valueAt(agentJoin, ids, store, failsOnUnread))?.agent === agent) await joinSlot({ call: toolCall, agent, inBackground }, working);
}

// ---- what an agent is told

const TOLD = [instructionIsToldToItsAgent] as const;

/**
 * Each instruction is recorded as shown before it is told, for after the answer nothing more is done. So none is recorded once the answer
 * is late, and a commit then waits for the instruction all the same. Of calls that end at one moment the one whose entry stands first tells it.
 */
async function told({ session: id, agent, toolCall }: Pick<ReportedEnd, "session" | "toolCall"> & { readonly agent: AgentId }, working: UntilDeadline): Promise<readonly AddedContext[]> {
  const { store, clock, deadline } = working;
  const session = await sessionOf(id, store);
  if (!isActive(session)) return [];
  const entry = entryOfAgent(agent, session.agents.entries.values());
  const run = await openRunOfCall(session, entry, store);
  if (run === null) return [];
  const instructed = { task: entry?.task ?? null, agent, instructions: run.instructions };
  if (consult(TOLD, instructed, [], "never").length === 0 || clock.passed() >= deadline) return [];
  await markShown(instructed, { run: run.run, session: id, call: toolCall }, working);
  const others = toldByAnother(await recordAt(runRecord, { run: run.run }, store, failsOnUnread), { agent, call: toolCall });
  return consult(TOLD, { ...instructed, instructions: run.instructions.filter(({ instruction }) => !others.has(instruction)) }, [], "never");
}
