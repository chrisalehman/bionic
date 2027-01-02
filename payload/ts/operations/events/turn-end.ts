// What the event at the end of the orchestrator's turn does: it reads what stands in the run anew, whether a full test run is due among
// it, asks the turn-end rules in their order, and notes what the turn was told of. A turn that is let end is noted as over, and each
// question that stood whole in its last message as shown to the principal.
import { consult } from "../../core/consult.ts";
import { parseId, type SessionId } from "../../core/ids.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { SessionState } from "../../domain/agents/types.ts";
import type { Refusal } from "../../domain/declared.ts";
import { type FoundMessage, newsAndActions, turnEndsWithNothingDue } from "../../domain/monitor/news-and-actions.ts";
import { entryOfAction } from "../../domain/monitor/turn-and-notice.ts";
import { runCanBeRead } from "../../domain/run/rules.ts";
import { replyIsShown } from "../../domain/steps/decision-rules.ts";
import type { ShownText } from "../../domain/steps/principal-directions.ts";
import { notKept } from "../../formats/change.ts";
import type { Working } from "../apply.ts";
import { tried } from "../kept.ts";
import { addToRun, openRunOfCall } from "../runs.ts";
import { readingOf, whatIsSeen } from "../seen.ts";
import { addToSession, sessionOf } from "../sessions.ts";

/** Of a run that cannot be read nothing else can be said, so that is told first and alone. */
const RULES = [runCanBeRead, turnEndsWithNothingDue] as const;

/** The end of a turn of the session's main thread, as the harness reports it. */
export interface EndOfTurn extends Pick<ShownText, "lastMessage"> {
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
export async function atTurnEnd({ session, heldBefore, stillRunning, lastMessage }: EndOfTurn, working: Working): Promise<AtTurnEnd> {
  const own = await sessionOf(session, working.store);
  if (!isActive(own)) return NOTHING_DUE;
  const held = await tried(heldFor({ session, heldBefore, stillRunning }, working));
  if (held.ok && held.value.refusals.length > 0) return held.value;
  // A turn that is held goes on, so only here is the message its last.
  const notMarked = await questionsShown(lastMessage, own, working);
  if (own.turn !== null) {
    const fault = notKept(await addToSession(session, { kind: "turn-ended", turn: own.turn }, working));
    if (fault !== null) throw new Error(`the end of the turn was not recorded: ${fault}`);
  }
  if (notMarked !== null) throw new Error(`that a question stood before the principal was not recorded: ${notMarked}`);
  if (!held.ok) throw new Error(held.error);
  return NOTHING_DUE;
}

/** Marks each waiting reply of the session's run whose question this message shows, and gives why where one could not be marked. */
async function questionsShown(lastMessage: string | null, own: SessionState, working: Working): Promise<string | null> {
  const open = await tried(openRunOfCall(own, null, working.store));
  // Where its run cannot be read nothing is marked. The next prompt looks the run up in the same way, says that it could not, and reads no reply.
  if (!open.ok || open.value === null) return null;
  const { run, replies } = open.value;
  const shown = [...replies.values()].filter((one) => !one.shown && replyIsShown.decide({ ...one, lastMessage }));
  const marked = await Promise.all(shown.map(({ reply }) => addToRun(run, own.session, { kind: "reply-shown", reply }, working)));
  return marked.map(notKept).find((fault) => fault !== null) ?? null;
}

async function heldFor({ session, heldBefore, stillRunning }: Omit<EndOfTurn, "lastMessage">, working: Working): Promise<AtTurnEnd> {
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
