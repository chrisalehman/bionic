// When an idle session is given a turn, and when the principal is notified and of what: all from what is pending and what the run's
// record holds, so that nothing is asked for or sent twice. A notification leaves the machine, so each part of it is public or covered.
import type { RunName, TaskId } from "../../core/ids.ts";
import { type MaskedText, maskPage } from "../../core/mask.ts";
import { chooses, type FactsShape, type Message, type Said, type Spoken, tells, type TellingRule } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { Digest } from "../../core/text/digest.ts";
import { later, secondsBetween, type Timestamp } from "../../core/time.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";
import type { SessionState } from "../agents/types.ts";
import { isReadByThePrincipal } from "../install/offers.ts";
import type { RunState } from "../run/types.ts";
import type { Notification, PassDecision, PendingAction } from "./types.ts";

type AnyMessage = Message<string, FactsShape>;
type Settings = MachineSettings["notifications"];

// ---- what one pass is decided from

export interface WeighedAction<Says extends AnyMessage> extends PendingAction<Says> {
  /** An open question holds it: it waits for the answer and not for a turn. */
  readonly isHeld: boolean;
}
export interface SessionTurn extends Pick<SessionState, "turn"> {
  /** When the session last wrote or was answered, by its transcript. Null where that shows nothing. */
  readonly lastSign: Timestamp | null;
  /** The longest a shell call of the session may last, in milliseconds, where it is set. */
  readonly longestCall: number | null;
}
/** An open question that waits for the principal and for nothing else. */
export interface WaitingQuestion extends Pick<RunState["questions"][number], "question" | "words" | "at"> {
  /** What cannot go on before its answer, each by its name. */
  readonly holds: readonly string[];
}
/** What a pass is decided from, with the moment it is made at. */
export interface Pass<Says extends AnyMessage> {
  readonly now: Timestamp;
  readonly session: SessionTurn;
  /** When the turn request that stands was made. Null where none stands. */
  readonly requestedAt: Timestamp | null;
  readonly actions: readonly WeighedAction<Says>[];
  readonly run: Pick<RunState, "run" | "pendingActionsTold" | "notifications">;
  readonly questions: readonly WaitingQuestion[];
  /** Nothing in the run can go on before the principal answers. */
  readonly waitsOnlyOnThePrincipal: boolean;
  /** The gaps before a question is repeated, as the project's configuration sets them. */
  readonly repeats: readonly number[];
  readonly to: Settings;
}

const MINUTE = 60;
const HOUR = 3600;
const minutesOf = (seconds: number): number => Math.floor(seconds / MINUTE);

// ---- when a turn is asked for

/** The gap after something was done so many times: the first one, doubled with each time after, up to the longest. */
export const repeatGap = (first: number, longest: number, times: number): number => Math.min(first * 2 ** (times - 1), longest);

/** Whether an action is to be taken now. One that an open question holds is not, for the answer may make it needless. */
export const isDue = ({ due, isHeld }: Pick<WeighedAction<AnyMessage>, "due" | "isHeld">, now: Timestamp): boolean => !isHeld && due <= now;

type Standing = Pick<PendingAction<AnyMessage>, "message" | "about" | "since">;
/** When a turn was told of the action, since it stands. */
export const tellingsOf = ({ message, about, since }: Standing, told: RunState["pendingActionsTold"]): readonly Timestamp[] =>
  told.filter((one) => one.action === message.message && one.about === about && one.at >= since).map(({ at }) => at);

export const pendingActionHasItsMoment = chooses({
  name: "pending-action-has-its-moment",
  decides: "An idle session is started for an action once it has stood for a minute, so that what is found together is told together; after each turn that was told of it the gap to the next doubles, from the time between two passes up to an hour.",
  appliesTo: "monitor",
  decide: ({ action, told, interval }: {
    readonly action: Standing;
    readonly told: RunState["pendingActionsTold"];
    /** The seconds between two passes. */
    readonly interval: number;
  }): Timestamp => {
    const tellings = tellingsOf(action, told);
    const last = tellings.at(-1);
    const stood = later(action.since, MINUTE);
    if (last === undefined) return stood;
    const again = later(last, repeatGap(interval, HOUR, tellings.length));
    return again > stood ? again : stood;
  },
});

/** The longest a shell call of Claude Code's may last where nothing is set, in milliseconds. */
export const USUAL_LONGEST_CALL = 600_000;
/** The seconds a session may take after a call before it shows a sign again. */
const AFTER_A_CALL = 300;
/** An interrupted turn leaves no end, so one that has shown nothing for longer than a call can last is taken for over. */
function isInTurn({ session: { turn, lastSign, longestCall }, now }: Pick<Pass<AnyMessage>, "session" | "now">): boolean {
  return turn !== null && lastSign !== null && secondsBetween(lastSign, now) <= (longestCall ?? USUAL_LONGEST_CALL) / 1000 + AFTER_A_CALL;
}

export const idleSessionIsGivenATurn = chooses({
  name: "idle-session-is-given-a-turn",
  decides: "An idle session with something due is asked for one turn at a time: a request that stands is never renewed, and it is taken away once nothing is due.",
  appliesTo: "monitor",
  decide: (pass: Pick<Pass<AnyMessage>, "now" | "session" | "requestedAt" | "actions">): PassDecision<AnyMessage>["turnRequest"] => {
    const isAnythingDue = pass.actions.some((action) => isDue(action, pass.now));
    if (pass.requestedAt !== null) return isAnythingDue ? "leave" : "take-away";
    return isAnythingDue && !isInTurn(pass) ? "ask" : "leave";
  },
});

// ---- what goes to the principal's phone

/** What may stand in a notification: a name of bionic's own, a count, or a text whose secrets and addresses are covered. */
type PublicFacts = { readonly [fact: string]: RunName | TaskId | MaskedText | number | readonly MaskedText[] };
/** A rule whose facts leave the machine. The compiler lets no fact through that may hold a secret. */
export const notifies = <const Name extends string, Input, Facts extends PublicFacts>(rule: Parameters<typeof tells<Name, Input, Facts>>[0]): TellingRule<Name, Input, Facts> => tells(rule);

/** What the record knows a notification by, so that each of these is the same words at every pass. */
export const entryOfAction = ({ message, about }: Standing): string => `${message.message} ${about}`;
const entryOfQuestion = ({ question }: WaitingQuestion): string => `question ${question}`;
const RUN_FINISHED = "run-finished";

const notificationsOf = (about: string, since: Timestamp, all: RunState["notifications"]): RunState["notifications"] => all.filter((one) => one.about === about && one.at >= since);

type Were = "told" | "not-told";
/** The seconds an action may stand before the principal is notified: where a turn was told of it and it still stands, and where none was. */
const STANDS_AT_MOST: { readonly [one in Were]: number } = { "told": HOUR, "not-told": 10 * MINUTE };
/** The actions that have stood too long and that the principal was not notified of. What was sent and did not go is not sent again. */
function overdue({ actions, run, ...pass }: Pass<AnyMessage>, were: Were): readonly WeighedAction<AnyMessage>[] {
  if (isInTurn(pass)) return [];
  return actions.filter((one) => !one.isHeld && secondsBetween(one.since, pass.now) >= STANDS_AT_MOST[were]
    && (tellingsOf(one, run.pendingActionsTold).length > 0) === (were === "told")
    && notificationsOf(entryOfAction(one), one.since, run.notifications).length === 0);
}
type ActionFacts = { readonly run: RunName; readonly actions: readonly MaskedText[]; readonly minutes: number };
function overdueFacts(pass: Pass<AnyMessage>, were: Were): ActionFacts | null {
  const actions = overdue(pass, were);
  return actions.length === 0 ? null : { run: pass.run.run, actions: actions.map((one) => maskPage(entryOfAction(one))), minutes: minutesOf(STANDS_AT_MOST[were]) };
}

const actionNotTakenIsNotified = notifies({
  name: "action-not-taken-is-notified",
  decides: "The principal is notified once of an action that has stood for ten minutes while no turn was told of it: the session may be closed or stuck.",
  appliesTo: "monitor",
  decide: (pass: Pass<AnyMessage>) => overdueFacts(pass, "not-told"),
});
const actionStillDueIsNotified = notifies({
  name: "action-still-due-is-notified",
  decides: "The principal is notified once of an action that still stands after an hour though a turn was told of it.",
  appliesTo: "monitor",
  decide: (pass: Pass<AnyMessage>) => overdueFacts(pass, "told"),
});

/** The gaps before a question is repeated, where the project sets none. */
const USUAL_REPEATS = [1800, 14_400] as const;
/** How often a question is sent in all, the first time among them. */
const SENDS_AT_MOST = 5;
/**
 * When the question was sent since it was asked, up to the last time it went. What did not go is tried again at the next pass; once one
 * has gone, each try before it counts as one of the times.
 */
function sendsOf(question: WaitingQuestion, notifications: RunState["notifications"]): readonly Timestamp[] {
  const tries = notificationsOf(entryOfQuestion(question), question.at, notifications);
  return tries.slice(0, tries.findLastIndex(({ failure }) => failure === null) + 1).map(({ at }) => at);
}

interface QuestionInPass {
  readonly question: WaitingQuestion;
  readonly pass: Pass<AnyMessage>;
}
/** A question is sent at once. It is repeated only while nothing else goes on, and only so often. */
function isToBeSent({ question, pass: { run, waitsOnlyOnThePrincipal, repeats, now } }: QuestionInPass): boolean {
  const sends = sendsOf(question, run.notifications);
  const last = sends.at(-1);
  if (last === undefined) return true;
  const gaps = repeats.length > 0 ? repeats : USUAL_REPEATS;
  return waitsOnlyOnThePrincipal && question.holds.length > 0 && sends.length < SENDS_AT_MOST
    && secondsBetween(last, now) >= repeatGap(gaps[0] ?? USUAL_REPEATS[0], Math.max(...gaps), sends.length);
}

type QuestionFacts = { readonly run: RunName; readonly question: MaskedText; readonly sent: number; readonly minutes: number; readonly holds: readonly MaskedText[] };
const waitingQuestionIsNotified = notifies({
  name: "waiting-question-is-notified",
  decides: "The principal is notified of each open question that waits for them, and again at growing gaps, five times in all, while nothing in the run can go on without the answer.",
  appliesTo: "monitor",
  decide: (one: QuestionInPass): QuestionFacts | null => {
    if (!isToBeSent(one)) return null;
    const { question, pass: { run, now } } = one;
    return {
      run: run.run, question: maskPage(question.words), sent: sendsOf(question, run.notifications).length,
      minutes: minutesOf(secondsBetween(question.at, now)), holds: question.holds.map(maskPage),
    };
  },
});

const heldQuestionIsPressing = chooses({
  name: "held-question-is-pressing",
  decides: "A repeated question is sent with high priority once it has waited an hour, and as urgent after two.",
  appliesTo: "monitor",
  decide: ({ held, sent }: {
    /** The seconds since it was asked. */
    readonly held: number;
    readonly sent: number;
  }): Notification<AnyMessage>["priority"] => (sent === 0 || held < HOUR ? "normal" : held < 2 * HOUR ? "high" : "urgent"),
});

/** The permission questions of one call, as they stand at the prompt. */
interface PromptedCall {
  readonly questions: readonly string[];
}
const permissionPromptIsNotified = notifies({
  name: "permission-prompt-is-notified",
  decides: "The principal is notified of what bionic has Claude Code ask before an action runs, for until the prompt is answered nothing goes on.",
  appliesTo: "shell-command",
  decide: ({ questions }: PromptedCall): { readonly questions: readonly MaskedText[] } | null => {
    const asked = [...new Set(questions)].filter((one) => !isBlank(one)).map(maskPage);
    return asked.length === 0 ? null : { questions: asked };
  },
});

interface FinishedRun extends Pick<RunState, "run" | "notifications"> {
  /** Empty where the run released none. */
  readonly version: string;
}
const finishedRunIsNotified = notifies({
  name: "finished-run-is-notified",
  decides: "The principal is notified once that a run has finished, and of the version it delivered.",
  appliesTo: "tool",
  decide: ({ run, notifications, version }: FinishedRun) => (notifications.some(({ about }) => about === RUN_FINISHED) ? null : { run, version: maskPage(version) }),
});

// ---- what Claude is told of them

const FAILED_PASSES = 3;
export const failingMonitorIsTold = tells({
  name: "failing-monitor-is-told",
  decides: "Claude is told when three passes of the monitor have failed one after another, since nothing is then found or asked for.",
  appliesTo: "monitor",
  decide: ({ failures, last }: {
    /** How many passes have failed since one was made to its end. */
    readonly failures: number;
    readonly last: "too-long" | "fault";
  }) => (failures < FAILED_PASSES ? null : { passes: failures, why: last }),
});

interface Reachability extends Pick<Pass<AnyMessage>, "to" | "questions">, Pick<RunState, "notifications"> {
  /** The digest of the topic the named file holds. Null where it holds none that can be used. */
  readonly topic: Digest | null;
}
type Hindrance =
  | { readonly why: "not-set-up" | "not-confirmed" }
  | { readonly why: "no-topic"; readonly topicFile: string; readonly topicName: string }
  | { readonly why: "not-sent"; readonly failure: string };
/** Why the principal may not have got a notification. Null where they are known to read the topic and the last one went. */
function hindrance({ to, topic, notifications }: Reachability): Hindrance | null {
  if (to === null) return { why: "not-set-up" };
  if (topic === null) return { why: "no-topic", topicFile: to.topicFile, topicName: to.topicName };
  const failure = notifications.at(-1)?.failure ?? null;
  if (failure !== null) return { why: "not-sent", failure };
  return isReadByThePrincipal(to, topic) ? null : { why: "not-confirmed" };
}
/** `unanswered`: the questions that were sent as often as any is, which `sends` says. */
type UnheardFacts = (Hindrance | { readonly why: "no-answer" }) & { readonly unanswered: readonly string[]; readonly sends: number };
const unheardPrincipalIsTold = tells({
  name: "unheard-principal-is-told",
  decides: "Claude is told when a question may not have reached the principal: nothing is set up while one waits, the topic cannot be had or is not confirmed, the last notification did not go, or the last repeat was sent with no answer.",
  appliesTo: "monitor",
  decide: (one: Reachability): UnheardFacts | null => {
    const found = hindrance(one);
    const unanswered = one.questions.filter((each) => sendsOf(each, one.notifications).length >= SENDS_AT_MOST).map(({ question }) => question);
    const facts = { unanswered, sends: SENDS_AT_MOST };
    if (found?.why === "not-set-up" && one.questions.length === 0) return null;
    if (found !== null) return { ...found, ...facts };
    return unanswered.length === 0 ? null : { why: "no-answer", ...facts };
  },
});

export const turnAndNoticeRules = [
  pendingActionHasItsMoment, idleSessionIsGivenATurn,
  actionNotTakenIsNotified, actionStillDueIsNotified, waitingQuestionIsNotified, heldQuestionIsPressing, permissionPromptIsNotified, finishedRunIsNotified,
  failingMonitorIsTold, unheardPrincipalIsTold,
] as const;

// ---- what one pass asks for and sends

export const messageOf = <Name extends string, Facts extends FactsShape>({ rule, facts }: Said<Name, Spoken, Facts>): Message<Name, Facts> => ({ message: rule, facts });

/** Everything a pass can notify the principal of. */
export type PassNotice =
  | Message<typeof waitingQuestionIsNotified.name, QuestionFacts>
  | Message<typeof actionNotTakenIsNotified.name | typeof actionStillDueIsNotified.name, ActionFacts>;

/** What becomes of the turn request, and what is sent: a message for each question, then one for the actions of each reason. */
export function turnAndNotices(pass: Pass<AnyMessage>): Pick<PassDecision<PassNotice>, "turnRequest" | "notify"> {
  const turnRequest = idleSessionIsGivenATurn.decide(pass);
  const { to, now } = pass;
  if (to === null) return { turnRequest, notify: [] };
  const questions = pass.questions.flatMap((question): readonly Notification<PassNotice>[] => {
    const said = waitingQuestionIsNotified.consult({ question, pass });
    if (said === null) return [];
    return [{ message: messageOf(said), about: [entryOfQuestion(question)], to, priority: heldQuestionIsPressing.decide({ held: secondsBetween(question.at, now), sent: said.facts.sent }) }];
  });
  const actions = ([[actionNotTakenIsNotified, "not-told"], [actionStillDueIsNotified, "told"]] as const).flatMap(([rule, were]): readonly Notification<PassNotice>[] => {
    const said = rule.consult(pass);
    return said === null ? [] : [{ message: messageOf(said), about: overdue(pass, were).map(entryOfAction), to, priority: "normal" }];
  });
  return { turnRequest, notify: [...questions, ...actions] };
}

/** What is sent when bionic has Claude Code ask. The prompt itself is the record of it, so it leaves no entry. */
export function permissionPromptNotification(call: PromptedCall, to: Settings): Notification<Message<typeof permissionPromptIsNotified.name, { readonly questions: readonly MaskedText[] }>> | null {
  const said = permissionPromptIsNotified.consult(call);
  return said === null || to === null ? null : { message: messageOf(said), about: [], to, priority: "normal" };
}
/** What is sent when the run has finished. */
export function finishedRunNotification(run: FinishedRun, to: Settings): Notification<Message<typeof finishedRunIsNotified.name, { readonly run: RunName; readonly version: MaskedText }>> | null {
  const said = finishedRunIsNotified.consult(run);
  return said === null || to === null ? null : { message: messageOf(said), about: [RUN_FINISHED], to, priority: "normal" };
}
