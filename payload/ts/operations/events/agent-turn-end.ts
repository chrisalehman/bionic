// What the event at the end of an agent's turn does: it gathers what the agent was given and what it left, asks the turn-end rules on it
// in their order, and notes each that holds it. An agent that is let end gives its slot back.
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId } from "../../core/ids.ts";
import { slotsGivenBackAtTheEnd } from "../../domain/admission/slot-rules.ts";
import { noTurnEndBeforeDelivery, noTurnEndWithUndeclaredFiles } from "../../domain/agents/briefs.ts";
import { entryOfAgent, isOpen } from "../../domain/agents/entries.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { AgentEntry } from "../../domain/agents/types.ts";
import type { Refusal } from "../../domain/declared.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { worktreeOwner } from "../../formats/records/worktree-owner.ts";
import { askGit, COMMANDS } from "../../system/git.ts";
import { deadlineIn } from "../../system/signals.ts";
import type { Store } from "../../system/store.ts";
import { admissionEntries, endSlots } from "../admission.ts";
import type { Working } from "../apply.ts";
import { failsOnUnread, recordAt, tried, valueAt } from "../kept.ts";
import { briefOf, deliveryNow } from "../seen.ts";
import { addToSession, sessionOf } from "../sessions.ts";

/** What the agent changed and what it owes are two things to mend, so it is told of both at once. */
const RULES = [noTurnEndWithUndeclaredFiles, noTurnEndBeforeDelivery] as const;

/** The end of an agent's turn, as the harness reports it. */
export interface EndOfAgentTurn {
  readonly session: SessionId;
  /** Null where the report named none. Nothing then says whose work it is, nor whose slot. */
  readonly agent: AgentId | null;
  readonly heldBefore: boolean;
}
type Ended = EndOfAgentTurn & { readonly agent: AgentId };

/**
 * Where the rules could not be asked the harness lets the turn end all the same, so the slot is given back then too, and the fault is
 * told after.
 */
export async function atAgentTurnEnd({ session, agent, heldBefore }: EndOfAgentTurn, working: Working): Promise<readonly Refusal[]> {
  if (agent === null) return [];
  const ended: Ended = { session, agent, heldBefore };
  const refusals = await tried(refusalsOn(ended, working));
  if (refusals.ok && refusals.value.length > 0) return refusals.value;
  await endSlots(slotsGivenBackAtTheEnd.decide({ entries: await admissionEntries(working.store), ended: { agent } }), working);
  if (!refusals.ok) throw new Error(refusals.error);
  return [];
}

async function refusalsOn({ session, agent, heldBefore }: Ended, working: Working): Promise<readonly Refusal[]> {
  const { clock, store } = working;
  const own = await sessionOf(session, store);
  const entry = entryOfAgent(agent, own.agents.entries.values());
  if (!isActive(own) || entry === null || !isOpen(entry) || entry.run === null) return [];
  const [brief, begun] = await Promise.all([briefOf(entry, store), valueAt(runBegun, { run: entry.run }, store, failsOnUnread)]);
  if (brief === null || begun === null) return [];

  const [{ delivery }, changed, held] = await Promise.all([
    deliveryNow({ entry, brief, project: begun.project, now: clock.now(), turnHasJustEnded: true }), changedBy(entry, store), heldFor(agent, session, store),
  ]);
  const refusals = consult(RULES.filter(({ name }) => !held.has(name)), { entry, brief, delivery, changed, heldBefore }, [], "never");
  // One that is not noted stands all the same. The agent is then held for the same thing at the end of its next turn.
  await Promise.all(refusals.map(({ rule }) => addToSession(session, { kind: "told", what: rule, about: agent }, working)));
  return refusals;
}

/** The names of the rules an agent was held by before, whatever turn that was in. */
async function heldFor(agent: AgentId, session: SessionId, store: Store): Promise<ReadonlySet<string>> {
  const told = entriesOfKind(await recordAt(sessionRecord, { session }, store, failsOnUnread), "told");
  return new Set(told.filter(({ about }) => about === agent).map(({ what }) => what));
}

/** The longest one command of git's is waited for. */
const GIT_MS = 4000;
/** The files the agent's branch changed since the worktree was made for it. Null where it has no worktree by now, or git could not be asked. */
async function changedBy({ worktree, name }: AgentEntry, store: Store): Promise<readonly string[] | null> {
  if (worktree === null) return null;
  const made = (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1);
  if (made === undefined || made.agentName !== name) return null;
  const changed = await askGit(COMMANDS.filesAhead(made.path, { of: made.base }), deadlineIn(GIT_MS));
  return changed.ok ? changed.value : null;
}
