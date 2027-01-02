// What the event at the end of the orchestrator's turn does: it reads what stands in the run anew, whether a full test run is due among
// it, asks the turn-end rules in their order, and notes what the turn was told of. A turn that is let end is noted as over.
import { consult } from "../../core/consult.ts";
import { parseId, type SessionId } from "../../core/ids.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { Refusal } from "../../domain/declared.ts";
import { type FoundMessage, newsAndActions, turnEndsWithNothingDue } from "../../domain/monitor/news-and-actions.ts";
import { entryOfAction } from "../../domain/monitor/turn-and-notice.ts";
import { runCanBeRead } from "../../domain/run/rules.ts";
import { notKept } from "../../formats/change.ts";
import type { Working } from "../apply.ts";
import { tried } from "../kept.ts";
import { addToRun } from "../runs.ts";
import { type RunSeen, whatIsSeen } from "../seen.ts";
import { addToSession, sessionOf } from "../sessions.ts";

/** Of a run that cannot be read nothing else can be said, so that is told first and alone. */
const RULES = [runCanBeRead, turnEndsWithNothingDue] as const;

/** The end of a turn of the session's main thread, as the harness reports it. */
export interface EndOfTurn {
  readonly session: SessionId;
  readonly heldBefore: boolean;
  /** What the harness still runs for the session, agents and commands alike. Null where the report did not say. */
  readonly stillRunning: readonly string[] | null;
}
export interface AtTurnEnd {
  readonly refusals: readonly Refusal[];
  /** Each action the turn is held for, in the words of the rule that found it. */
  readonly found: readonly FoundMessage[];
}
const NOTHING_DUE: AtTurnEnd = { refusals: [], found: [] };

/** Where the rules could not be asked the harness lets the turn end all the same, so that is noted then too, and the fault is told after. */
export async function atTurnEnd({ session, heldBefore, stillRunning }: EndOfTurn, working: Working): Promise<AtTurnEnd> {
  const own = await sessionOf(session, working.store);
  if (!isActive(own)) return NOTHING_DUE;
  const held = await tried(heldFor({ session, heldBefore, stillRunning }, working));
  if (held.ok && held.value.refusals.length > 0) return held.value;
  if (own.turn !== null) {
    const fault = notKept(await addToSession(session, { kind: "turn-ended", turn: own.turn }, working));
    if (fault !== null) throw new Error(`the end of the turn was not recorded: ${fault}`);
  }
  if (!held.ok) throw new Error(held.error);
  return NOTHING_DUE;
}

async function heldFor({ session, heldBefore, stillRunning }: EndOfTurn, working: Working): Promise<AtTurnEnd> {
  // A turn is held once. What is then still to be done waits for its next moment.
  if (heldBefore) return NOTHING_DUE;
  const running = stillRunning === null ? null : new Set(stillRunning.flatMap((id) => { const agent = parseId("agent", id); return agent.ok ? [agent.value] : []; }));
  const { of } = await whatIsSeen({ session, running }, working);
  if (of.is === "none" || of.is === "several" || (of.seen !== null && of.seen.run.closed !== null)) return NOTHING_DUE;

  const { run, seen } = of;
  const actions = seen === null ? [] : newsAndActions(seen).actions;
  const refusals = consult(RULES, { ...readingOf(of), now: working.clock.now(), actions, heldBefore }, [], "at-first-refusal");
  const covered = refusals.flatMap(({ rule, facts }) => (rule === runCanBeRead.name ? [runCanBeRead.name] : facts.actions));
  const due = actions.filter((action) => covered.includes(action.message.message) || covered.includes(entryOfAction(action)));
  // One that is not noted stands all the same, and the next turn is held for it again.
  await Promise.all(due.map(({ message: { message }, about }) => addToRun(run, session, { kind: "pending-action-told", action: message, about }, working)));
  return { refusals, found: refusals.some(({ rule }) => rule === runCanBeRead.name) ? [] : due.map(({ message }) => message) };
}

/** How the run was read. Where its beginning is not there or cannot be read, its plan was not looked for. */
const readingOf = (of: Exclude<RunSeen, { readonly is: "none" | "several" }>) =>
  of.seen?.reading ?? { run: of.run, record: of.is === "absent" ? "absent" : "not-read", plan: "read" } as const;
