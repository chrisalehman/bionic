// The rules on when the monitor asks for a turn and when the principal is notified: for each a case it speaks on and one it lets pass,
// what one pass asks for and sends, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { parseId, type RunName } from "../../../payload/ts/core/ids.ts";
import { type MaskedText, maskPage } from "../../../payload/ts/core/mask.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../../payload/ts/core/time.ts";
import {
  finishedRunNotification, notifies, type Pass, permissionPromptNotification, repeatGap, type SessionTurn, turnAndNoticeRules, turnAndNotices, type WaitingQuestion, type WeighedAction,
} from "../../../payload/ts/domain/monitor/turn-and-notice.ts";
import { rules } from "../../../payload/ts/domain/monitor/rules.ts";
import { wordings } from "../../../payload/ts/messages/rules/monitor.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";
import { valueOf } from "../../support/value-of.ts";

const [
  actionHasItsMoment, idleSessionIsGivenATurn,
  actionNotTaken, actionStillDue, waitingQuestion, heldQuestionIsPressing, permissionPrompt, finishedRun,
  failingMonitor, unheardPrincipal,
] = turnAndNoticeRules;
const { tried, rule } = ruleCases();

const RUN = valueOf(parseId("run", "wave-7"));
const NOW = at(0);
const MINUTE = 60;
const HOUR = 3600;
/** The moment so many seconds before now. */
const ago = (seconds: number): Timestamp => at(-seconds);

type Says = { readonly message: string; readonly facts: { readonly task: string } };
const says = (message: string): Says => ({ message, facts: { task: "T1" } });
/** An action that stands since so long, and for which a turn was due so long ago. */
const action = (since: number, { message = "worker-stopped", about = "T1", due = since - MINUTE, isHeld = false } = {}): WeighedAction<Says> =>
  ({ message: says(message), about, since: ago(since), due: ago(due), isHeld });
const told = (before: number, name = "worker-stopped", about = "T1"): Pass<Says>["run"]["pendingActionsTold"][number] => ({ at: ago(before), action: name, about });
const sent = (before: number, about = "worker-stopped T1", failure: string | null = null): Pass<Says>["run"]["notifications"][number] => ({ at: ago(before), about, failure });

const BETWEEN: SessionTurn = { turn: null, lastSign: ago(9 * HOUR), longestCall: null };
const inTurn = (lastSign: number | null, longestCall: number | null = null): SessionTurn => ({ turn: 4, lastSign: lastSign === null ? null : ago(lastSign), longestCall });

const WORDS = "Which of the two branches is merged first?";
const question = (held: number, { about = "D3", words = WORDS, holds = [] }: { readonly about?: string; readonly words?: string; readonly holds?: readonly string[] } = {}): WaitingQuestion =>
  ({ question: valueOf(parseId("open-question", about)), words, at: ago(held), holds });
const asked = (before: number, about = "D3", failure: string | null = null) => sent(before, `question ${about}`, failure);

const TOPIC = digestOf("a topic");
const SETTINGS: NonNullable<Pass<Says>["to"]> = { topicFile: "/h/.claude/cron.env", topicName: "TOPIC", titlePrefix: "bionic", reader: { is: "confirmed", topic: TOPIC } };
const pass = (more: Partial<Omit<Pass<Says>, "run">> & { readonly told?: Pass<Says>["run"]["pendingActionsTold"]; readonly sent?: Pass<Says>["run"]["notifications"] }): Pass<Says> => {
  const { told: pendingActionsTold = [], sent: notifications = [], ...rest } = more;
  return { now: NOW, session: BETWEEN, requestedAt: null, actions: [], questions: [], waitsOnlyOnThePrincipal: false, repeats: [], to: SETTINGS, run: { run: RUN, pendingActionsTold, notifications }, ...rest };
};

// ---- when a turn is asked for

describe("the gap before something is repeated", () => {
  test("doubles with each time it was done, and grows to its longest and no further", () => {
    expect([1, 2, 3, 4, 5, 6, 90].map((times) => repeatGap(300, HOUR, times))).toEqual([300, 600, 1200, 2400, HOUR, HOUR, HOUR]);
    expect(repeatGap(7200, HOUR, 1)).toBe(HOUR);
  });
});

describe(actionHasItsMoment.name, () => {
  tried.add(actionHasItsMoment.name);
  const due = (since: number, tellings: readonly ReturnType<typeof told>[], interval = 300): Timestamp =>
    actionHasItsMoment.decide({ action: { message: says("worker-stopped"), about: "T1", since: ago(since) }, told: tellings, interval });
  test("lets what was found within a minute come with it, where no turn was told of it", () => {
    expect(due(HOUR, [])).toBe(ago(HOUR - MINUTE));
    expect(due(0, [])).toBe(at(MINUTE));
  });
  test("leaves a longer gap after each turn that was told of it", () => {
    expect(due(HOUR, [told(1000)])).toBe(ago(700));
    expect(due(HOUR, [told(1000), told(400)])).toBe(at(200));
    expect(due(9 * HOUR, [5000, 4000, 3000, 2000, 1000].map((before) => told(before)))).toBe(at(2600));
    expect(due(HOUR, [told(1000)], 30)).toBe(ago(970));
    expect(due(10, [told(5)], 30)).toBe(at(50));
  });
  test("counts no telling of another action, of another subject or from before it stood", () => {
    expect(due(HOUR, [told(100, "task-can-start"), told(100, "worker-stopped", "T2"), told(HOUR + 1)])).toBe(ago(HOUR - MINUTE));
    expect(due(HOUR, [told(HOUR)])).toBe(ago(HOUR - 300));
  });
});

describe(idleSessionIsGivenATurn.name, () => {
  tried.add(idleSessionIsGivenATurn.name);
  const asks = (more: Partial<Pass<Says>>): string => idleSessionIsGivenATurn.decide(pass(more));
  test("asks where something is due, no turn is under way and no request stands", () => {
    expect(asks({ actions: [action(MINUTE)] })).toBe("ask");
    expect(asks({ actions: [action(MINUTE, { due: 1, isHeld: true }), action(MINUTE)] })).toBe("ask");
  });
  test("leaves a request that stands, however old it is", () => {
    for (const before of [1, 121, 9 * HOUR]) expect(asks({ actions: [action(HOUR)], requestedAt: ago(before) })).toBe("leave");
  });
  test("asks a session whose last turn has just ended", () => {
    expect(asks({ actions: [action(MINUTE)], session: { ...BETWEEN, lastSign: ago(1) } })).toBe("ask");
  });
  test("leaves a session that is in a turn", () => {
    expect(asks({ actions: [action(HOUR)], session: inTurn(10) })).toBe("leave");
  });
  test("takes a request away where nothing is due any more, in a turn as between two", () => {
    for (const session of [BETWEEN, inTurn(10)]) {
      expect(asks({ requestedAt: ago(10), session })).toBe("take-away");
      expect(asks({ requestedAt: ago(10), session, actions: [action(MINUTE - 1)] })).toBe("take-away");
      expect(asks({ requestedAt: ago(10), session, actions: [action(HOUR, { isHeld: true })] })).toBe("take-away");
    }
  });
  test("asks for nothing where nothing is due", () => {
    expect(asks({})).toBe("leave");
    expect(asks({ actions: [action(MINUTE - 1)] })).toBe("leave");
    expect(asks({ actions: [action(HOUR, { isHeld: true })] })).toBe("leave");
  });
  test("takes a turn for over when it has shown nothing for longer than its longest call can last", () => {
    const answers = (session: SessionTurn): string => asks({ actions: [action(HOUR)], session });
    expect([inTurn(900), inTurn(901), inTurn(null), inTurn(2100, 1_800_000), inTurn(2101, 1_800_000), inTurn(301, 0)].map(answers)).toEqual(["leave", "ask", "ask", "leave", "ask", "ask"]);
  });
});

// ---- what goes to the principal's phone

const NOT_TAKEN = [maskPage("worker-stopped T1")];
rule(actionNotTaken, wordings["action-not-taken-is-notified"], [
  ["an action that stands ten minutes and that no turn was told of", pass({ actions: [action(600)] }), { run: RUN, actions: NOT_TAKEN, minutes: 10 }, ["wave-7", "worker-stopped T1", "10 min"]],
  ["one a turn was told of only before it stood anew", pass({ actions: [action(600)], told: [told(601)] }), { run: RUN, actions: NOT_TAKEN, minutes: 10 }, ["no turn"]],
  ["every such action in one message, each once", pass({ actions: [action(600), action(700, { about: "T2" }), action(650, { about: "T3" })], sent: [sent(10, "worker-stopped T3")] }),
    { run: RUN, actions: [...NOT_TAKEN, maskPage("worker-stopped T2")], minutes: 10 }, ["worker-stopped T1; worker-stopped T2"]],
  ["one that was notified only before it stood anew", pass({ actions: [action(600)], sent: [sent(601)] }), { run: RUN, actions: NOT_TAKEN, minutes: 10 }, []],
  ["one whose subject holds a secret, which is covered", pass({ actions: [action(600, { about: "someone@example.org" })] }), { run: RUN, actions: [maskPage("worker-stopped someone@example.org")], minutes: 10 }, ["[masked]"]],
], [
  ["one that stands for less", pass({ actions: [action(599)] })],
  ["one that a turn was told of", pass({ actions: [action(HOUR)], told: [told(HOUR)] })],
  ["one that was notified, whether or not it went", pass({ actions: [action(HOUR), action(HOUR, { about: "T2" })], sent: [sent(HOUR), sent(9, "worker-stopped T2", "no answer")] })],
  ["one that an open question holds", pass({ actions: [action(HOUR, { isHeld: true })] })],
  ["a session that is in a turn", pass({ actions: [action(HOUR)], session: inTurn(5) })],
  ["nothing that stands", pass({})],
]);

rule(actionStillDue, wordings["action-still-due-is-notified"], [
  ["an action that stands an hour though a turn was told of it", pass({ actions: [action(HOUR)], told: [told(HOUR)] }), { run: RUN, actions: NOT_TAKEN, minutes: 60 }, ["wave-7", "worker-stopped T1", "60 min"]],
], [
  ["one that stands for less", pass({ actions: [action(HOUR - 1)], told: [told(10)] })],
  ["one that no turn was told of", pass({ actions: [action(HOUR)] })],
  ["one that was notified", pass({ actions: [action(HOUR)], told: [told(10)], sent: [sent(20)] })],
  ["one that an open question holds", pass({ actions: [action(HOUR, { isHeld: true })], told: [told(10)] })],
  ["a session that is in a turn", pass({ actions: [action(HOUR)], told: [told(10)], session: inTurn(5) })],
]);

const held = (one: WaitingQuestion, more: Parameters<typeof pass>[0] = {}) => ({ pass: pass({ waitsOnlyOnThePrincipal: true, ...more }), question: one });
const HELD = ["the merge", "T5"];
rule(waitingQuestion, wordings["waiting-question-is-notified"], [
  ["a question nobody was notified of", held(question(5), { waitsOnlyOnThePrincipal: false }), { run: RUN, question: maskPage(WORDS), sent: 0, minutes: 0, holds: [] }, ["wave-7", WORDS]],
  ["one whose notification did not go", held(question(HOUR), { sent: [asked(10, "D3", "no answer")] }), { run: RUN, question: maskPage(WORDS), sent: 0, minutes: 60, holds: [] }, [WORDS]],
  ["one that was notified only before it was asked anew", held(question(60), { sent: [asked(61)] }), { run: RUN, question: maskPage(WORDS), sent: 0, minutes: 1, holds: [] }, []],
  ["one that holds something, half an hour after it was sent", held(question(2000, { holds: HELD }), { sent: [asked(1800)] }),
    { run: RUN, question: maskPage(WORDS), sent: 1, minutes: 33, holds: HELD.map(maskPage) }, ["33 min", "the merge, T5"]],
  ["one again, after twice that", held(question(5 * HOUR, { holds: HELD }), { sent: [asked(4 * HOUR), asked(HOUR)] }),
    { run: RUN, question: maskPage(WORDS), sent: 2, minutes: 300, holds: HELD.map(maskPage) }, ["5 h"]],
  ["one again, where a try that did not go counts once another went", held(question(5 * HOUR, { holds: HELD }), { sent: [asked(2 * HOUR, "D3", "no answer"), asked(HOUR), asked(60, "D3", "no answer")] }),
    { run: RUN, question: maskPage(WORDS), sent: 2, minutes: 300, holds: HELD.map(maskPage) }, []],
  ["one again after the gap the project set", held(question(HOUR, { holds: HELD }), { sent: [asked(1200), asked(300)], repeats: [120, 240] }),
    { run: RUN, question: maskPage(WORDS), sent: 2, minutes: 60, holds: HELD.map(maskPage) }, []],
  ["one again after the longest gap the project set, wherever it stands", held(question(HOUR, { holds: HELD }), { sent: [asked(900), asked(600), asked(120)], repeats: [120, 60] }),
    { run: RUN, question: maskPage(WORDS), sent: 3, minutes: 60, holds: HELD.map(maskPage) }, []],
  ["one whose words hold an address, which is covered", held(question(5, { words: "May someone@example.org read it?" })),
    { run: RUN, question: maskPage("May someone@example.org read it?"), sent: 0, minutes: 0, holds: [] }, ["[masked]"]],
], [
  ["one again before its gap is over", held(question(2000, { holds: HELD }), { sent: [asked(1799)] })],
  ["one again before twice the gap, after one try that did not go and one that did", held(question(5 * HOUR, { holds: HELD }), { sent: [asked(2 * HOUR, "D3", "no answer"), asked(HOUR - 1)] })],
  ["a second repeat before twice the gap", held(question(5 * HOUR, { holds: HELD }), { sent: [asked(4 * HOUR), asked(HOUR - 1)] })],
  ["one again while the run has other work", held(question(5 * HOUR, { holds: HELD }), { sent: [asked(4 * HOUR)], waitsOnlyOnThePrincipal: false })],
  ["one again that holds nothing", held(question(5 * HOUR), { sent: [asked(4 * HOUR)] })],
  ["one that was sent five times", held(question(90 * HOUR, { holds: HELD }), { sent: [80, 70, 60, 50, 40].map((before) => asked(before * HOUR)) })],
]);

describe(heldQuestionIsPressing.name, () => {
  tried.add(heldQuestionIsPressing.name);
  test("presses a repeat after an hour, and more after two, and never what is sent for the first time", () => {
    const seen = [[HOUR - 1, 1], [HOUR, 1], [2 * HOUR - 1, 2], [2 * HOUR, 2], [9 * HOUR, 0]] as const;
    expect(seen.map(([before, times]) => heldQuestionIsPressing.decide({ held: before, sent: times }))).toEqual(["normal", "high", "high", "urgent", "normal"]);
  });
});

rule(permissionPrompt, wordings["permission-prompt-is-notified"], [
  ["what Claude Code asks before an action runs, each question once", { questions: ["May it push?", "May it push?", "", "May someone@example.org be told?"] },
    { questions: [maskPage("May it push?"), maskPage("May someone@example.org be told?")] }, ["May it push?", "[masked]"]],
], [["a call that asks nothing", { questions: [] }], ["one whose question has no words", { questions: ["", " "] }]]);

rule(finishedRun, wordings["finished-run-is-notified"], [
  ["the version a finished run delivered", { run: RUN, notifications: [asked(5)], version: "3.0.0" }, { run: RUN, version: maskPage("3.0.0") }, ["wave-7", "3.0.0"]],
  ["a run that released no version", { run: RUN, notifications: [], version: "" }, { run: RUN, version: maskPage("") }, ["wave-7"]],
], [["a run that was notified of, whether or not it went", { run: RUN, notifications: [sent(5, "run-finished", "no answer")], version: "3.0.0" }]]);

// ---- what Claude is told of them

rule(failingMonitor, wordings["failing-monitor-is-told"], [
  ["three passes that failed one after another", { failures: 3, last: "fault" }, { passes: 3, why: "fault" }, ["3"]],
  ["one more that ran out of time", { failures: 4, last: "too-long" }, { passes: 4, why: "too-long" }, ["4", "time"]],
], [["two", { failures: 2, last: "fault" }], ["none", { failures: 0, last: "fault" }]]);

const heard = (more: { readonly to?: Pass<Says>["to"]; readonly topic?: typeof TOPIC | null; readonly notifications?: Pass<Says>["run"]["notifications"]; readonly questions?: readonly WaitingQuestion[] }) =>
  ({ to: SETTINGS, topic: TOPIC, notifications: [], questions: [], ...more });
const FIVE = [5, 4, 3, 2, 1].map((before) => asked(before));
const UNCONFIRMED = { ...SETTINGS, reader: { is: "asked", topicAndWord: TOPIC } } as const;
rule(unheardPrincipal, wordings["unheard-principal-is-told"], [
  ["a question that waits where nothing is set up", heard({ to: null, questions: [question(5)] }), { why: "not-set-up", unanswered: [], sends: 5 }, ["/bionic:setup"]],
  ["a topic that cannot be had, though nothing waits", heard({ topic: null }), { why: "no-topic", topicFile: SETTINGS.topicFile, topicName: "TOPIC", unanswered: [], sends: 5 }, [SETTINGS.topicFile, "TOPIC"]],
  ["a last notification that did not go", heard({ notifications: [asked(9), asked(5, "D3", "curl ended with 6")] }), { why: "not-sent", failure: "curl ended with 6", unanswered: [], sends: 5 }, ["curl ended with 6"]],
  ["a topic nobody confirmed", heard({ to: UNCONFIRMED }), { why: "not-confirmed", unanswered: [], sends: 5 }, ["/bionic:setup"]],
  ["a topic other than the confirmed one", heard({ topic: digestOf("another") }), { why: "not-confirmed", unanswered: [], sends: 5 }, []],
  ["a question with no answer after its last repeat", heard({ notifications: FIVE, questions: [question(10), question(10, { about: "D4" })] }), { why: "no-answer", unanswered: ["D3"], sends: 5 }, ["D3", "5"]],
  ["such a question beside another reason", heard({ to: UNCONFIRMED, notifications: FIVE, questions: [question(10)] }), { why: "not-confirmed", unanswered: ["D3"], sends: 5 }, ["D3", "/bionic:setup"]],
], [
  ["a principal who is known to read the topic", heard({ notifications: [asked(9, "D3", "no answer"), asked(5)], questions: [question(10)] })],
  ["a machine with nothing set up while nothing waits", heard({ to: null })],
  ["a question that is to be sent once more", heard({ notifications: FIVE.slice(1), questions: [question(10)] })],
  ["notifications that went before the question was asked anew", heard({ notifications: FIVE, questions: [question(3)] })],
]);

test("each reason is told in words of its own", () => {
  const words = wordings["unheard-principal-is-told"];
  const all = [
    words({ why: "not-set-up", unanswered: [], sends: 5 }), words({ why: "not-sent", failure: "x", unanswered: [], sends: 5 }), words({ why: "not-confirmed", unanswered: [], sends: 5 }),
    words({ why: "no-topic", topicFile: "/f", topicName: "T", unanswered: [], sends: 5 }), words({ why: "no-answer", unanswered: ["D3"], sends: 5 }),
  ];
  expect(new Set(all).size).toBe(all.length);
});

// ---- one pass

describe("one pass", () => {
  test("says what becomes of the request and what is sent: a message for each question, then one for the actions of each reason", () => {
    const { turnRequest, notify } = turnAndNotices(pass({
      actions: [action(600, { about: "T1" }), action(HOUR, { about: "T2" }), action(700, { about: "T3" })], told: [told(10, "worker-stopped", "T2")],
      questions: [question(3 * HOUR, { holds: HELD }), question(5, { about: "D4" })], sent: [asked(2 * HOUR)], waitsOnlyOnThePrincipal: true,
    }));
    expect(turnRequest).toBe("ask");
    expect(notify.map(({ message, about, priority }) => [message.message, about, priority])).toEqual([
      ["waiting-question-is-notified", ["question D3"], "urgent"],
      ["waiting-question-is-notified", ["question D4"], "normal"],
      ["action-not-taken-is-notified", ["worker-stopped T1", "worker-stopped T3"], "normal"],
      ["action-still-due-is-notified", ["worker-stopped T2"], "normal"],
    ]);
    for (const { to } of notify) expect(to).toEqual(SETTINGS);
  });

  test("sends nothing where nothing is set up, and asks for its turn all the same", () => {
    const one = { actions: [action(HOUR)], questions: [question(5)] };
    expect(turnAndNotices(pass(one)).notify).toHaveLength(2);
    expect(turnAndNotices(pass({ ...one, to: null }))).toEqual({ turnRequest: "ask", notify: [] });
  });

  test("sends nothing a second time once its entries are in the record", () => {
    const drawn = some(5401, 400, (pick, below) => ({
      actions: Array.from({ length: below(4) }, (_, number) => action(pick([10, 599, 600, 4000]), { about: `T${number}`, isHeld: below(4) === 0 })),
      told: Array.from({ length: below(4) }, (_, number) => told(pick([5, 900, 5000]), "worker-stopped", `T${number}`)),
      questions: Array.from({ length: below(3) }, (_, number) => question(pick([5, 4000]), { about: `D${number}`, holds: pick([[], HELD]) })),
      waitsOnlyOnThePrincipal: below(2) === 0,
    }));
    let count = 0;
    for (const one of drawn) {
      const { notify } = turnAndNotices(pass(one));
      count += notify.length;
      const after = notify.flatMap(({ about }) => about.map((each) => sent(0, each)));
      expect(new Set(after.map(({ about }) => about)).size).toBe(after.length);
      expect(turnAndNotices(pass({ ...one, sent: after })).notify).toEqual([]);
    }
    expect(count).toBeGreaterThan(400);
  });
});

test("the two other notifications go where the principal set them up, and a permission prompt leaves no entry", () => {
  const prompt = { questions: ["May it push?"] };
  const finished = { run: RUN, notifications: [], version: "3.0.0" };
  expect(permissionPromptNotification(prompt, SETTINGS)).toEqual({ message: { message: "permission-prompt-is-notified", facts: { questions: [maskPage("May it push?")] } }, about: [], to: SETTINGS, priority: "normal" });
  expect(finishedRunNotification(finished, SETTINGS)).toEqual({ message: { message: "finished-run-is-notified", facts: { run: RUN, version: maskPage("3.0.0") } }, about: ["run-finished"], to: SETTINGS, priority: "normal" });
  expect([permissionPromptNotification(prompt, null), finishedRunNotification(finished, null), permissionPromptNotification({ questions: [] }, SETTINGS)]).toEqual([null, null, null]);
});

/** Whether the first may stand wherever the second is asked. */
type Fits<A, B> = [A] extends [B] ? true : false;
/** What a rule of a notification may give as its facts. */
type NoticeFacts = NonNullable<ReturnType<Parameters<typeof notifies>[0]["decide"]>>;
test("a text that nothing was covered in cannot be a fact of a notification, alone or in a list", () => {
  const open: Fits<{ readonly text: string }, NoticeFacts> = false;
  const openInAList: Fits<{ readonly texts: readonly string[] }, NoticeFacts> = false;
  const covered: Fits<{ readonly text: MaskedText; readonly texts: readonly MaskedText[]; readonly run: RunName; readonly count: number }, NoticeFacts> = true;
  expect([open, openInAList, covered]).toEqual([false, false, true]);
});

// ---- the places of the shell

describe("the places of the shell", () => {
  const TAKEN: readonly (readonly [file: string, lines: readonly number[]])[] = [
    ["hooks/watch-witness.sh", [24]], ["hooks/watch.sh", [75, 126, 128]], ["payload/scripts/lib/notify.sh", [76, 78, 79, 80, 82, 91]],
    ["payload/scripts/lib/patrol.sh", [762, 764, 803, 804, 805, 806, 807]],
  ];
  const mine = placesOf("monitor").filter(({ file, line }) => TAKEN.some(([of, lines]) => of === file && lines.includes(line)));
  test("that fall in this part are each carried by a rule, a reason or a difference", () => {
    expect(mine).toHaveLength(TAKEN.flatMap(([, lines]) => lines).length);
    expect(faultsIn(mine, rules)).toEqual([]);
  });
  test("are told of when nothing carries one", () => {
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn(mine.slice(0, 1).map((place) => ({ ...place, carriedBy })), rules)).toHaveLength(1);
  });
});

test("every rule of this part has its cases, and is among the module's", () => {
  expect([...tried].toSorted()).toEqual(turnAndNoticeRules.map(({ name }) => name).toSorted());
  const names = new Set<string>(rules.map(({ name }) => name));
  expect(turnAndNoticeRules.filter(({ name }) => !names.has(name))).toEqual([]);
});
