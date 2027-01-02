// What the event at a submitted prompt does. A prompt starts a turn, so the turn request is taken away and the turn is noted. What was
// typed is then held against the questions that wait and the pages that take a run up, and last what stands in the run is read anew and
// told. Each part is made for itself: one that fails is told of and keeps nothing from the others.
import { consult, type SaidIn } from "../../core/consult.ts";
import type { AgentId, SessionId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { SessionState } from "../../domain/agents/types.ts";
import { actionIsToldAtAPrompt, type FoundMessage, newsAndActions, promptIsToldWhatStands } from "../../domain/monitor/news-and-actions.ts";
import { runCanBeRead, sessionHearsItsOpening } from "../../domain/run/rules.ts";
import type { RunQuestion, RunState } from "../../domain/run/types.ts";
import { personSitsAtTheProcess, promptIsReadAsAReply, replyToAQuestionNotShown } from "../../domain/steps/decision-rules.ts";
import type { TypedReply } from "../../domain/steps/types.ts";
import { clearValue, notKept } from "../../formats/change.ts";
import { turnRequest } from "../../formats/home-store/turn-request.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { LONGEST_TEXT, lengthOfMessages } from "../../messages/length.ts";
import type { DeclaredMessage } from "../../messages/message.ts";
import type { Said } from "../../messages/said.ts";
import { readEnvironment } from "../../system/environment.ts";
import type { Store } from "../../system/store.ts";
import { type FoundSession, sessionFound } from "../activation.ts";
import { apply, type Means, type Working } from "../apply.ts";
import { failsOnUnread, idsKept, recordAt, tried, valueAt } from "../kept.ts";
import { openingText } from "../opening-text.ts";
import { recordTypedAnswer } from "../principals-answers.ts";
import { questionsNow } from "../questions.ts";
import { addToRun, openRunOfCall } from "../runs.ts";
import { readingOf, whatIsSeen } from "../seen.ts";
import { addToSession } from "../sessions.ts";
import { PAGES_THAT_TAKE_A_RUN_UP, takeUpTyped } from "../tools/run-course.ts";

/** In the order they speak: first what came of the prompt itself. */
const RULES = [replyToAQuestionNotShown, promptIsToldWhatStands] as const;

/** A prompt as the harness reports it. */
export interface Submitted {
  readonly session: SessionId;
  /** Null where no agent of the session sent it. */
  readonly agent: AgentId | null;
  readonly folder: string;
  readonly text: string;
}
/** What came of a prompt. */
export interface AtPrompt {
  /** For Claude, in its order. */
  readonly says: readonly Said[];
  /** The one line for the principal. */
  readonly notice: DeclaredMessage | null;
}
export async function atPrompt(prompt: Submitted, working: Working): Promise<AtPrompt> {
  // An agent's prompt starts no turn of the session, and nobody types it.
  if (prompt.agent !== null) return { says: [], notice: null };
  const { session } = prompt;
  const request = await requestTakenAway(session, working);
  const { found: own, active } = await sessionFound(session, working.store);
  const turn = await turnNoted(session, own, working);
  const typed = own.ok ? await whatWasTyped(prompt, { own: own.value, active, requestedAt: request.at }, working) : active ? notRead(own.error) : NOTHING_TYPED;
  // What was typed may have taken a run up, so what stands is read after it.
  const [opening, stands] = await Promise.all([
    turn.isFirst ? openingText(session, working) : { context: [], messages: [] },
    active || typed.reply.fits === "typed-command" ? tried(whatStands(session, working)) : NOTHING_STANDS,
  ]);
  const notDone = [...(stands.ok ? [] : [{ part: "stands", fault: stands.error } as const]), ...request.notDone, ...turn.notDone];
  const before: readonly Said[] = [...opening.context, ...opening.messages, ...typed.says, ...notDone.map((facts) => ({ message: "prompt-not-whole", facts } as const))];
  const { says, told } = asMuchAsFits(before, typed.reply, stands.ok ? stands.value : []);
  // Where one could not be noted nothing is lost: it stands, and the next prompt brings it again.
  await Promise.all(told.map((one) => one.note()));
  return { says, notice: typed.notice };
}

// ---- the turn it starts

/** A part that was not done, and why. */
type NotDone = readonly Extract<DeclaredMessage, { readonly message: "prompt-not-whole" }>["facts"][];
interface Request {
  /** When the turn request that stood was made. Null where none stood. */
  readonly at: Timestamp | null;
  readonly notDone: NotDone;
}
/** One that cannot be read counts as made just now: whose prompt this is is then not known, so it is not taken for the principal's. */
async function requestTakenAway(session: SessionId, working: Working): Promise<Request> {
  const request = await tried(valueAt(turnRequest, { session }, working.store, failsOnUnread));
  if (request.ok && request.value === null) return { at: null, notDone: [] };
  const fault = notKept(await apply(clearValue(turnRequest, { session }), working));
  return { at: request.ok && request.value !== null ? request.value.at : working.clock.now(), notDone: fault === null ? [] : [{ part: "request", fault }] };
}

interface Turn {
  /** Whether it is the first of a session in this core, which then has still to be told what a session hears as it opens. */
  readonly isFirst: boolean;
  readonly notDone: NotDone;
}
/**
 * Every turn is noted, in a session in which bionic is not active too: it may become active in a later one, and turns are told apart by
 * their numbers. Where it is not known whether the opening was told, it is told: twice it does no harm, and missing it would.
 */
async function turnNoted(session: SessionId, own: FoundSession, working: Working): Promise<Turn> {
  // Without its record the number of the turn is not known.
  const fault = own.ok ? notKept(await addToSession(session, { kind: "turn-started", turn: (own.value.turn ?? own.value.endedTurn ?? 0) + 1 }, working)) : own.error;
  if (fault !== null) return { isFirst: true, notDone: [{ part: "turn", fault }] };
  const first = await tried(isFirstOfThisCore(session, working));
  return first.ok ? { isFirst: first.value, notDone: [] } : { isFirst: true, notDone: [{ part: "first", fault: first.error }] };
}
/**
 * The turn just noted is the last of the session's. The turns of the other sessions are looked at only where no earlier one of its own says
 * it already. Of a record that is damaged what is sound counts, for another session's would otherwise be told of in this one.
 */
async function isFirstOfThisCore(session: SessionId, { store }: Means): Promise<boolean> {
  const turnsOf = async (one: SessionId) => (await recordAt(sessionRecord, { session: one }, store, () => {})).flatMap(({ core, entry }) => (entry.kind === "turn-started" ? [core] : []));
  const own = await turnsOf(session);
  const core = own.at(-1);
  if (core === undefined) throw new Error("the turn that was just noted does not stand in the session's record");
  if (!sessionHearsItsOpening.decide({ core, before: own.slice(0, -1) })) return false;
  const others = await Promise.all((await idsKept(sessionRecord.place, store)).filter((id) => id !== session).map(turnsOf));
  return sessionHearsItsOpening.decide({ core, before: others.flat() });
}

// ---- what was typed

interface Typed {
  readonly reply: TypedReply;
  /** What came of it, for Claude and for the principal. */
  readonly says: readonly Said[];
  readonly notice: DeclaredMessage | null;
}
const NOTHING_TYPED: Typed = { reply: { fits: "nothing" }, says: [], notice: null };
const notRead = (fault: string): Typed => ({ ...NOTHING_TYPED, says: [{ message: "prompt-not-read", facts: { fault } }] });

interface BeforeIt {
  /** The session as it stood before this prompt. */
  readonly own: SessionState;
  readonly active: boolean;
  readonly requestedAt: Timestamp | null;
}
async function whatWasTyped(prompt: Submitted, before: BeforeIt, working: Working): Promise<Typed> {
  const typed = await tried(takenUp(prompt, before, working));
  return typed.ok ? typed.value : notRead(typed.error);
}
async function takenUp({ session, agent, folder, text }: Submitted, { own, active, requestedAt }: BeforeIt, working: Working): Promise<Typed> {
  // A session in which bionic is not active directs no run, so nothing waits for a reply in it. A command that takes a run up makes it active.
  const run = active ? await openRunOfCall(own, null, working.store) : null;
  const asked = {
    prompt: { text, session, agent, isAttended: personSitsAtTheProcess.decide(readEnvironment()), turnRequestedAt: requestedAt, now: working.clock.now() },
    orchestrator: run?.orchestrator ?? null, endedTurn: own.endedTurn, waiting: [...run?.replies.values() ?? []],
    pages: PAGES_THAT_TAKE_A_RUN_UP,
  };
  // What waits beside it is read from the plan, the reviews and git, so only where the prompt is a reply if nothing does.
  const alone = promptIsReadAsAReply.decide({ ...asked, questions: [] });
  const isReply = alone.fits === "waiting-reply" || alone.fits === "reply-not-shown";
  const reply = isReply && run !== null ? promptIsReadAsAReply.decide({ ...asked, questions: [...await waitingForThePrincipal(run, session, working.store), ...own.questions.map(() => null)] }) : alone;
  if (reply.fits === "waiting-reply" && run !== null) return { reply, ...await recorded(run, reply, { ...working, session }) };
  const answer = reply.fits === "typed-command" ? await takeUpTyped({ session, folder, typed: reply }, working) : null;
  return { reply, says: answer?.says ?? [], notice: null };
}
/** Records the reply, and says what came of it: to the principal in one line, and to Claude so that it does not record the same again. */
async function recorded(run: RunState, reply: Parameters<typeof recordTypedAnswer>[1], by: Parameters<typeof recordTypedAnswer>[2]): Promise<Pick<Typed, "says" | "notice">> {
  const { answer } = reply;
  const came = await recordTypedAnswer(run, reply, by);
  const notRecorded: DeclaredMessage = { message: "reply-not-recorded-notice", facts: { answer } };
  switch (came.is) {
    case "recorded": return { says: [{ message: "reply-recorded", facts: { answer } }, ...came.says], notice: { message: "reply-recorded-notice", facts: { answer } } };
    case "refused": return { says: [{ message: "reply-refused", facts: { answer } }, ...came.says], notice: notRecorded };
    case "not-recorded": return { says: [{ message: "reply-not-recorded", facts: { answer, fault: came.fault } }], notice: notRecorded };
    case "used-already": return { says: [{ message: "reply-used-already", facts: { answer } }], notice: null };
  }
}
/** What each question of the run is about that waits for the principal now. */
async function waitingForThePrincipal(run: RunState, session: SessionId, store: Store): Promise<readonly RunQuestion["about"][]> {
  const waiting = new Set((await questionsNow(run, session, store)).flatMap(({ wait }) => (wait.waitsOn === "principal" ? [wait.question.question] : [])));
  return run.questions.flatMap(({ question, about }) => (waiting.has(question) ? [about] : []));
}

// ---- what stands in the run

/** One thing that is found, with how it is noted once it was told. */
interface ToTell {
  readonly is: "action" | "news";
  readonly message: FoundMessage;
  readonly note: () => Promise<unknown>;
}
const NOTHING_STANDS = { ok: true, value: [] } as const;

/** The actions whose moment it is, and after them the news. */
async function whatStands(session: SessionId, working: Working): Promise<readonly ToTell[]> {
  const { of } = await whatIsSeen({ session, running: null }, working);
  if (of.is === "none" || of.is === "several") return [];
  const { run, seen } = of;
  // With what began the run unread there is no run to note anything in, so this is told at every prompt until it can be read.
  if (seen === null) return consult([runCanBeRead] as const, readingOf(of), [], "never").map(({ rule, facts }) => ({ is: "action", message: { message: rule, facts }, note: async () => {} }));
  const { actions, news } = newsAndActions(seen);
  return [
    ...actions.filter((action) => actionIsToldAtAPrompt.decide({ now: seen.now, action, told: seen.run.pendingActionsTold })).map(({ message, about }): ToTell => ({
      is: "action", message, note: () => addToRun(run, session, { kind: "pending-action-told", action: message.message, about }, working),
    })),
    ...news.map(({ message, about }): ToTell => ({ is: "news", message, note: () => addToSession(session, { kind: "told", what: message.message, about }, working) })),
  ];
}

// ---- its length

interface Text {
  readonly says: readonly Said[];
  readonly told: readonly ToTell[];
}
/** The harness hands on a part of a text that is too long, so as many things are told as fit beside what was said before, and the rest is counted. */
function asMuchAsFits(before: readonly Said[], reply: TypedReply, all: readonly ToTell[]): Text {
  const withFirst = (count: number): Text => {
    const told = all.slice(0, count);
    const [actions, news] = [told.filter(({ is }) => is === "action").length, told.filter(({ is }) => is === "news").length];
    const rules: readonly SaidIn<typeof RULES>[] = consult(RULES, { ...reply, actions, news, left: all.length - count }, [], "never");
    return { says: [...before, ...rules, ...told.map(({ message }) => ({ found: message }))], told };
  };
  const texts = all.map((_, at) => at + 1);
  return withFirst(texts.findLast((count) => lengthOfMessages(withFirst(count).says) <= LONGEST_TEXT) ?? 0);
}
