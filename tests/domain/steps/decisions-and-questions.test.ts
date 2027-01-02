// A decision put to the principal and what they type to answer it, a second opinion, an open question, a yes before its time, an
// instruction to an agent, and a change to the approved plan. Every case is a value; nothing here reads a file of the system or a clock.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { readPlan } from "../../../payload/ts/domain/plan/reader.ts";
import type { GivenApproval, Instruction, OpenQuestion, PutDecision } from "../../../payload/ts/domain/run/types.ts";
import type { ChangedPlan, LimitsOfAChange, StatedLimits } from "../../../payload/ts/domain/steps/amendment.ts";
import * as amending from "../../../payload/ts/domain/steps/amendment-rules.ts";
import * as on from "../../../payload/ts/domain/steps/decision-rules.ts";
import type { DecisionToPut, Grant, Granted, NoFit, WaitingForAnAnswer } from "../../../payload/ts/domain/steps/decisions.ts";
import type { GivenOpinionOnAText, OpinionWanted } from "../../../payload/ts/domain/steps/opinions.ts";
import * as open from "../../../payload/ts/domain/steps/question-rules.ts";
import type { QuestionAbout } from "../../../payload/ts/domain/steps/questions.ts";
import type { PromptInRun, PutReply, SubmittedPrompt } from "../../../payload/ts/domain/steps/principal-directions.ts";
import { rules } from "../../../payload/ts/domain/steps/rules.ts";
import type { Approval, TypedReply } from "../../../payload/ts/domain/steps/types.ts";
import { FIRST_PRINCIPLES } from "../../../payload/ts/messages/phrases.ts";
import { wordings } from "../../../payload/ts/messages/rules/steps.ts";
import { documentOf } from "../../formats/documents/reading.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";

const { rule, tried } = ruleCases();

const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const D7 = idOf("decision", "D7");
const D8 = idOf("decision", "D8");
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const T3 = idOf("task", "T3");
const ADA = idOf("agent", "ada");
const HEAD = idOf("commit", "a".repeat(40));
const DOC = digestOf("the plan");
const LATER = digestOf("the plan, changed");
const passing = <Input>(...cases: readonly (readonly [string, Input])[]): readonly (readonly [string, Input])[] => cases;

// ---- whether the question stood in front of the principal

const SENTENCE = "### D7 · How is the pond dug?\n\n**1. By hand**\n- Cost: two days";
const REPLY_LINE = "Reply **1** or **2**";

describe("reply-is-shown", () => {
  tried.add("reply-is-shown");
  const shown = (lastMessage: string | null, text: Partial<{ readonly sentence: string; readonly replyLine: string }> = {}): boolean =>
    on.replyIsShown.decide({ lastMessage, sentence: SENTENCE, replyLine: REPLY_LINE, ...text });

  const SHOWN: readonly (readonly [string, string])[] = [
    ["both texts whole and in their order", `${SENTENCE}\n${REPLY_LINE}`],
    ["spaces at the end of a line", `${SENTENCE.replaceAll("\n", "  \n")} \n${REPLY_LINE}   `],
    ["the other form of the line break", `${SENTENCE}\n\n${REPLY_LINE}\n`.replaceAll("\n", "\r\n")],
    ["other lines before, between and after them", `The pond is next.\n\n${SENTENCE}\n\n**Recommended: option 1.**\n\n${REPLY_LINE}\n\nI wait.`],
    ["the reply line before the sentence too", `${REPLY_LINE}\n${SENTENCE}\n${REPLY_LINE}`],
    ["the beginning of the sentence once more before it", `### D7 · How is the pond dug?\n\nI mean this.\n${SENTENCE}\n${REPLY_LINE}`],
  ];
  for (const [what, message] of SHOWN) test(`it is shown with ${what}`, () => expect(shown(message)).toBe(true));

  const NOT_SHOWN: readonly (readonly [string, string | null])[] = [
    ["the question left out", REPLY_LINE], ["the reply line left out", SENTENCE],
    ["a word changed", `${SENTENCE.replace("dug", "filled")}\n${REPLY_LINE}`], ["a word left out", `${SENTENCE.replace("two ", "")}\n${REPLY_LINE}`],
    ["the case of a letter changed", `${SENTENCE.replace("By", "by")}\n${REPLY_LINE}`], ["the case of a letter changed in the reply line", `${SENTENCE}\n${REPLY_LINE.toLowerCase()}`],
    ["a quotation mark before each line", `${SENTENCE}\n${REPLY_LINE}`.replaceAll(/^/gm, "> ")], ["an indent before a line", `${SENTENCE.replace("- Cost", "  - Cost")}\n${REPLY_LINE}`],
    ["an indent before the reply line", `${SENTENCE}\n ${REPLY_LINE}`], ["a tab at the end of a line", `${SENTENCE}\t\n${REPLY_LINE}`],
    ["other text before the reply line on its line", `${SENTENCE}\nPlease ${REPLY_LINE}`], ["other text after the reply line on its line", `${SENTENCE}\n${REPLY_LINE}, or wait.`],
    ["a line put into the sentence", `${SENTENCE.replace("\n\n", "\n\nSo:\n")}\n${REPLY_LINE}`], ["a line of the sentence left out", `${SENTENCE.replace("\n\n", "\n")}\n${REPLY_LINE}`],
    ["the reply line before the sentence", `${REPLY_LINE}\n${SENTENCE}`], ["no message", null], ["an empty message", ""],
  ];
  for (const [what, message] of NOT_SHOWN) test(`it is not shown with ${what}`, () => expect(shown(message)).toBe(false));

  test("a text with nothing in it would stand in every message, so it is never shown", () => {
    expect(shown(`${SENTENCE}\n${REPLY_LINE}`, { sentence: " " })).toBe(false);
    expect(shown(`${SENTENCE}\n${REPLY_LINE}`, { replyLine: "" })).toBe(false);
  });
  test("whatever lines stand round the two, they are shown, and with any one letter of them gone they are not", () => {
    const all = some(71, 300, (pick, below) => {
      const extra = (): readonly string[] => Array.from({ length: below(4) }, () => pick(["", "Well.", "> so", REPLY_LINE.slice(1), "### D8 · Another?"]));
      const whole = [SENTENCE, REPLY_LINE].map((text) => { const letter = below(text.length); return { text, cut: text.slice(0, letter) + text.slice(letter + 1) }; });
      const message = (cutAt: number | null): string => [...extra(), ...whole.flatMap(({ text, cut }, index) => [index === cutAt ? cut : text, ...extra()])].join("\n");
      return { shown: shown(message(null)), cut: shown(message(below(2))) };
    });
    expect(all.filter((one) => !one.shown)).toEqual([]);
    expect(all.filter((one) => one.cut)).toEqual([]);
  });
});

// ---- what the principal types

const HERE = idOf("session", "here");
const R1 = idOf("reply", "r1");
const R2 = idOf("reply", "r2");
const waiting = (reply: typeof R1, replies: readonly string[], more: Partial<PutReply> = {}): PutReply => ({ reply, replies, turn: 4, shown: true, used: null, session: HERE, ...more });
const OPTIONS = waiting(R1, ["D7: 1", "D7: 2"]);
const USED: NonNullable<PutReply["used"]> = { at: at(9), core: { pid: 1, startedAt: at(0) }, session: HERE, call: idOf("tool-call", "toolu_2"), said: "1" };
const typed = (text: string, more: Partial<PromptInRun> = {}, prompt: Partial<SubmittedPrompt> = {}): PromptInRun => ({
  prompt: { text, session: HERE, agent: null, isAttended: true, turnRequestedAt: null, now: at(600), ...prompt },
  orchestrator: HERE, endedTurn: 4, waiting: [OPTIONS], questions: [], pages: ["/bionic:resume"], ...more,
});

describe(on.personSitsAtTheProcess.name, () => {
  tried.add(on.personSitsAtTheProcess.name);
  const sits = (startedAs: string | null, attended: string | null = null, isInsideAnother = false): boolean => on.personSitsAtTheProcess.decide({ startedAs, attended, isInsideAnother });
  test("a person sits at a process that an entry they use started, whether or not it says so itself", () => {
    expect([sits("cli"), sits("cli", "1"), sits("t3-code"), sits("claude-desktop", "1")]).toEqual([true, true, true, true]);
  });
  test("nobody does where a program started it, where it says so, and where nothing says how it was started", () => {
    expect([sits("sdk-cli"), sits("sdk-ts", "1"), sits("sdk-py"), sits("cli", "0"), sits(null), sits(null, "1")]).toEqual(Array(6).fill(false));
  });
  test("nobody does where it was started from inside another session, whose names it then has", () => expect(sits("t3-code", "1", true)).toBe(false));
});

describe("prompt-is-read-as-a-reply", () => {
  tried.add("prompt-is-read-as-a-reply");
  const decide = on.promptIsReadAsAReply.decide;
  const two = { waiting: [OPTIONS, waiting(R2, ["approve release"])] };
  const nothing = { fits: "nothing" } as const;
  const read = (reply: typeof R1, said: string, answer: string): TypedReply => ({ fits: "waiting-reply", reply, said, answer });

  test("the long form and the short one of a reply to a question that was shown are read", () => {
    expect(decide(typed("D7: 2"))).toEqual(read(R1, "D7: 2", "D7: 2"));
    expect(decide(typed("2"))).toEqual(read(R1, "2", "D7: 2"));
    expect(decide(typed("yes", { waiting: [waiting(R1, ["D7: yes", "D7: no"])] }))).toEqual(read(R1, "yes", "D7: yes"));
    expect(decide(typed("approve", { waiting: [waiting(R1, ["approve release"])] }))).toEqual(read(R1, "approve", "approve release"));
  });
  test("the same replies to a question that was not shown are not read, and say which reply it was", () => {
    const unseen = { waiting: [{ ...OPTIONS, shown: false }] };
    for (const text of ["D7: 2", "2"]) expect(decide(typed(text, unseen))).toEqual({ fits: "reply-not-shown", reply: R1, answer: "D7: 2" });
    expect(decide(typed("D7: 3", unseen))).toEqual(nothing);
  });
  test("the case of its letters and the one line break at its end do not count, and nothing else is let go", () => {
    expect(decide(typed("d7: YES\n", { waiting: [waiting(R1, ["D7: yes"])] }))).toEqual(read(R1, "d7: YES", "D7: yes"));
    expect(decide(typed("2\r\n"))).toMatchObject({ fits: "waiting-reply" });
    for (const text of ["D7: 2.", "D7: 2 please", " D7: 2", "D7: 2 ", "D7:2", "D7: 2\n\n", "So:\nD7: 2", "“D7: 2”", "I take D7: 2", "", "\n"]) expect([text, decide(typed(text))]).toEqual([text, nothing]);
  });
  test("the long form is read whenever its question waits, and the short one only for the last thing that was put", () => {
    const earlier = { waiting: [{ ...OPTIONS, turn: 3 }] };
    expect(decide(typed("D7: 1", earlier))).toMatchObject({ answer: "D7: 1" });
    expect(decide(typed("1", earlier))).toEqual(nothing);
    expect(decide(typed("1", { endedTurn: null }))).toEqual(nothing);
    expect(decide(typed("1", { waiting: [{ ...OPTIONS, session: idOf("session", "before") }] }))).toEqual(nothing);
  });
  test("where another question waits, the short form does not say which is meant", () => {
    expect(decide(typed("1", two))).toEqual(nothing);
    expect(decide(typed("approve", two))).toEqual(nothing);
    expect(decide(typed("approve release", two))).toMatchObject({ reply: R2 });
    const of = (decision: string) => ({ is: "decision", decision: idOf("decision", decision) }) as const;
    for (const other of [null, of("D8"), { is: "approval", approval: "release", changes: null }, { is: "held-merge" }] as const) {
      expect(decide(typed("1", { questions: [of("D7"), other] }))).toEqual(nothing);
      expect(decide(typed("D7: 1", { questions: [of("D7"), other] }))).toMatchObject({ reply: R1 });
    }
  });
  test("the open question that the reply answers is no other one", () => {
    expect(decide(typed("1", { questions: [{ is: "decision", decision: idOf("decision", "D7") }] }))).toMatchObject({ reply: R1 });
    expect(decide(typed("approve", { waiting: [waiting(R2, ["approve Release"])], questions: [{ is: "approval", approval: "Release", changes: null }] }))).toMatchObject({ reply: R2 });
  });
  test("a form that names no question counts only as the short one", () => {
    const bare = waiting(R1, ["yes", "no"]);
    expect(decide(typed("yes", { waiting: [bare] }))).toEqual(read(R1, "yes", "yes"));
    expect(decide(typed("yes", { waiting: [bare, waiting(R2, ["D8: yes"])] }))).toEqual(nothing);
  });
  test("a reply is used once", () => {
    for (const text of ["D7: 1", "1"]) expect(decide(typed(text, { waiting: [{ ...OPTIONS, used: USED }] }))).toEqual(nothing);
  });
  test("a question put again is answered in its last form alone, also once that was answered", () => {
    const again = waiting(R2, ["D7: 1"]);
    expect(decide(typed("D7: 1", { waiting: [OPTIONS, again] }))).toMatchObject({ reply: R2 });
    expect(decide(typed("1", { waiting: [OPTIONS, again] }))).toMatchObject({ reply: R2 });
    expect(decide(typed("D7: 2", { waiting: [OPTIONS, again] }))).toEqual(nothing);
    expect(decide(typed("D7: 1", { waiting: [OPTIONS, { ...again, used: USED }] }))).toEqual(nothing);
    expect(decide(typed("D7: 1", { waiting: [OPTIONS, waiting(R2, ["D7: yes", "D7: no"])] }))).toEqual(nothing);
    expect(decide(typed("D7: 1", { waiting: [OPTIONS, { ...again, shown: false }] }))).toEqual({ fits: "reply-not-shown", reply: R2, answer: "D7: 1" });
  });
  test("it is read only where the prompt may be the principal's own, in the session that directs the run", () => {
    expect(decide(typed("D7: 1", {}, { agent: ADA }))).toEqual(nothing);
    expect(decide(typed("D7: 1", {}, { isAttended: false }))).toEqual(nothing);
    expect(decide(typed("D7: 1", { orchestrator: idOf("session", "another") }))).toEqual(nothing);
    expect(decide(typed("D7: 1", { orchestrator: null }))).toEqual(nothing);
  });
  test("while bionic asked for a turn of its own, no prompt is the principal's, until the request is too old", () => {
    const since = (seconds: number) => decide(typed("D7: 1", {}, { turnRequestedAt: at(600 - seconds) })).fits;
    expect([0, 1, 120, 121, -1].map(since)).toEqual(["nothing", "nothing", "nothing", "waiting-reply", "waiting-reply"]);
  });
  test("the call of a page that resumes a run is read whole, in any session, and under the same conditions", () => {
    const text = "/bionic:resume pond\nas we said";
    const elsewhere = { orchestrator: null, waiting: [] };
    expect(decide(typed(`${text}\n`, elsewhere))).toEqual({ fits: "typed-command", said: text });
    expect(decide(typed("/bionic:resume", elsewhere))).toEqual({ fits: "typed-command", said: "/bionic:resume" });
    for (const other of ["/bionic:resumed", "/bionic:sitrep", "please /bionic:resume", "/Bionic:resume"]) expect(decide(typed(other, elsewhere))).toEqual(nothing);
    expect(decide(typed(text, elsewhere, { isAttended: false }))).toEqual(nothing);
    expect(decide(typed(text, elsewhere, { agent: ADA }))).toEqual(nothing);
    expect(decide(typed(text, elsewhere, { turnRequestedAt: at(590) }))).toEqual(nothing);
  });
  test("no reply is read that was not waited for, not shown, used, or typed by anyone else", () => {
    const all = some(72, 800, (pick, below) => {
      const one = (reply: typeof R1): PutReply => waiting(reply, pick([["D7: 1", "D7: 2"], ["D8: yes", "D8: no"], ["approve release"]]), { turn: pick([3, 4]), shown: below(3) > 0, used: pick([null, null, USED]) });
      const asked = typed(pick(["D7: 1", "1", "D8: yes", "yes", "approve release", "approve", "D7: 2 please"]), { waiting: [one(R1), ...(below(2) === 0 ? [one(R2)] : [])], questions: pick([[], [], [null]]) }, {
        agent: pick([null, null, null, ADA]), isAttended: below(4) > 0,
      });
      return { asked, is: decide(asked) };
    });
    for (const { asked, is } of all) {
      if (is.fits !== "waiting-reply") continue;
      const to = asked.waiting.find(({ reply }) => reply === is.reply);
      expect(to).toMatchObject({ shown: true, used: null });
      expect(to?.replies).toContain(is.answer);
      expect(is.answer.toLowerCase().endsWith(is.said.toLowerCase()) || is.said === "approve").toBe(true);
      expect(asked.prompt).toMatchObject({ agent: null, isAttended: true });
    }
    expect(new Set(all.map(({ is }) => is.fits))).toEqual(new Set(["waiting-reply", "reply-not-shown", "nothing"]));
  });
});

const unread = (text: string) => on.promptIsReadAsAReply.decide(typed(text, { waiting: [{ ...OPTIONS, shown: false }] }));
rule(on.replyToAQuestionNotShown, wordings["reply-to-a-question-not-shown"], [
  ["of a reply in its long form", unread("D7: 2"), { answer: "D7: 2" }, ["“D7: 2”", "did not reach the screen whole", "was not read", "approval prompt"]],
  ["of a reply in its short form, in the same words", unread("2"), { answer: "D7: 2" }, ["“D7: 2”", "did not reach the screen whole"]],
], passing(["a reply that was read", on.promptIsReadAsAReply.decide(typed("2"))], ["a prompt that is no reply", unread("go on")]));

// ---- putting a decision

const choosing: Extract<DecisionToPut, { readonly form: "options" }> = {
  form: "options", title: "How is the pond dug?", round: 1, undoing: "costly", undoingWhy: "the hole stays", principle: "the cause is mended", facts: ["the ground is rock"], why: "it is done once",
  changed: null, measures: ["Cost", "Time"], options: [{ text: "By hand", patch: false, values: ["low", "two days"] }, { text: "By machine", patch: false, values: ["high", "an hour"] }],
  recommends: 1, grants: [],
};
const asking: Extract<DecisionToPut, { readonly form: "yes-or-no" }> = {
  form: "yes-or-no", title: "Is the pond dug?", round: 1, undoing: "easy", undoingWhy: "it is filled again", principle: null, facts: ["none"], why: "the summer is dry", changed: null,
  yes: "digs it", no: "leaves the field", recommends: "yes", grants: [],
};
const of = (put: DecisionToPut) => ({ decision: D7, put });
const options = (more: Partial<typeof choosing>) => of({ ...choosing, ...more });
const grant = (one: Granted, answer: Grant["answer"] = 1): Grant => ({ ...one, answer });
const PLAN_CHANGE: Granted = { what: "plan" };
const OVER: Granted = { what: "release-over" };
const CAUSE: Granted = { what: "cause", cause: "review.md#2", resolution: "fix" };
const ROOM: Granted = { what: "allowance", allowance: "landing-size", to: 900 };
const SPEND: Granted = { what: "allowance", allowance: "live-spend", to: 40 };
const DEPLOY: Granted = { what: "approval", approval: "deploy", words: "once the tests pass" };
const granting = (...grants: readonly Grant[]) => ({ decision: D7, grants });

describe("decision-waits-for-a-typed-reply", () => {
  tried.add("decision-waits-for-a-typed-reply");
  test("it waits for one, unless an answer does what only the prompt of a call shows", () => {
    const decide = (...grants: readonly Grant[]) => on.decisionWaitsForATypedReply.decide({ grants });
    expect([decide(), decide(grant(PLAN_CHANGE), grant(ROOM), grant(DEPLOY))]).toEqual([true, true]);
    for (const one of [OVER, CAUSE, SPEND]) expect(decide(grant(DEPLOY), grant(one, 2))).toBe(false);
  });
});

rule(on.decisionHasANumber, wordings["decision-has-a-number"], ["D0", "D07", "7", "d7", "D7a", "decision-7"].map((given) => [`the name ${given}`, { given }, { given }, [`“${given}”`, "D7"]] as const), passing(["a number", { given: "D7" }], ["one of several digits", { given: "D120" }]));
describe("number-of-the-next-decision", () => {
  tried.add("number-of-the-next-decision");
  const next = (...used: readonly string[]) => on.numberOfTheNextDecision.decide({ used: used.map((one) => idOf("decision", one)) });
  test("it is one more than the highest, whatever their order, and 1 where there is none", () => {
    expect([next(), next("D2", "D10", "D9"), next("D0x", "D3")]).toEqual([1, 11, 4]);
  });
});

const fits = (put: DecisionToPut, more: Partial<{ readonly longest: number; readonly isAsItWas: boolean }> = {}) => ({ ...of(put), longest: 160, isAsItWas: false, ...more });
const long = (count: number): string => "é".repeat(count);
const misfit = (part: NoFit["part"], why: NoFit["why"], has: number, { at: index = 0, option = 0, atMost = 160 } = {}) => ({ decision: "D7", part, at: index, option, why, has, atMost });
const marked = (words: string) => [`the mark in “${words}”`, fits({ ...asking, why: words }), misfit("why", "mark", words.length), ["its place: why.", "D7", "a mark"]] as const;
rule(on.wordsOfADecisionFitItsFrame, wordings["words-of-a-decision-fit-its-frame"], [
  ["two lines", fits({ ...choosing, title: "How?\nAnd when?" }), misfit("title", "not-one-line", 14), ["the title", "one line"]],
  ["a sign that no line shows", fits({ ...choosing, undoingWhy: "a\u0007b" }), misfit("undoing", "not-one-line", 3), ["why undoing it"]],
  ["nothing at all", fits({ ...asking, no: " " }), misfit("no", "not-one-line", 1), ["what a no does", "empty"]],
  ...["*so*", "a `name`", "~so", "a\\b", "see [this](x)", "a <b>", "so <!-- x", "# So", "> so", "- so", "+ so", "---", "1. so", "12) so", " so", "_so", "so_ it is", "(_so"].map(marked),
  ["a fact that opens on a capital letter", fits({ ...choosing, facts: ["it rains", "Österreich is dry"] }), misfit("fact", "capital", 17, { at: 2 }), ["fact 2", "small letter"]],
  ["a measure named as the line of what a yes grants", fits({ ...choosing, measures: ["Cost", "A YES also grants"] }), misfit("measure", "name-taken", 17, { at: 2, atMost: 24 }), ["measure 2", "another name"]],
  ["a line longer than the frame, by its characters", fits({ ...choosing, principle: long(161) }), misfit("principle", "too-long", 161), ["the principle", "161", "160"]],
  ["a line too long by one, where a character takes two places of a text", fits({ ...choosing, principle: "\u{1F41F}".repeat(161) }), misfit("principle", "too-long", 161), ["161"]],
  ["a line longer than the project's setting allows", fits(choosing, { longest: 10 }), misfit("title", "too-long", 20, { atMost: 10 }), ["20", "10"]],
  ["a measure's name that is too long", fits({ ...choosing, measures: [long(25), "Time"] }), misfit("measure", "too-long", 25, { at: 1, atMost: 24 }), ["24"]],
  ["too long a word on what changed", fits({ ...choosing, round: 2, changed: long(61) }), misfit("changed", "too-long", 61, { atMost: 60 }), ["60"]],
  ["the text of an option", fits({ ...choosing, options: [{ text: "By hand", patch: false, values: [] }, { text: "*so*", patch: false, values: [] }] }), misfit("option", "mark", 4, { at: 2 }), ["its place: option 2."]],
  ["a value of an option", fits({ ...choosing, options: [{ text: "By hand", patch: false, values: ["low", "a\nb"] }] }), misfit("value", "not-one-line", 3, { at: 2, option: 1 }), ["value 2 of option 1"]],
], passing(
  ["plain words", fits(choosing)], ["a yes or no", fits(asking)], ["a line as long as the frame", fits({ ...choosing, principle: long(160), measures: [long(24), "Time"], round: 2, changed: long(60) })],
  ["signs inside a word", fits({ ...choosing, why: "the file pond_depth.ts, 2.5 < 3 (or [so]), by 1.2 and #7 | that" })], ["a fact on a capital letter that was put before", fits({ ...choosing, facts: ["It rains"] }, { isAsItWas: true })],
  ["the word that there is no fact", fits({ ...asking, facts: ["none"] })],
));

rule(on.decisionHasItsPrinciple, wordings["decision-has-its-principle"], [
  ["one that is costly to undo", options({ principle: null }), { decision: "D7" }, ["D7", "costly to undo", FIRST_PRINCIPLES]],
  ["one that cannot be undone", options({ undoing: "never", principle: null }), { decision: "D7" }, [FIRST_PRINCIPLES]],
], passing(["one that is easy to undo", of(asking)], ["one that says it", of(choosing)]));
rule(on.decisionHasTwoOptions, wordings["decision-has-two-options"], [
  ["one option", options({ options: choosing.options.slice(0, 1) }), { decision: "D7", options: 1 }, ["D7", "one option"]], ["none", options({ options: [] }), { decision: "D7", options: 0 }, ["no option"]],
], passing(["two", of(choosing)], ["a yes or no", of(asking)]));
rule(on.decisionHasTwoToFourMeasures, wordings["decision-has-two-to-four-measures"], [
  ["one measure", options({ measures: ["Cost"] }), { decision: "D7", measures: 1 }, ["1 measure.", "two to four"]], ["five", options({ measures: ["A", "B", "C", "D", "E"] }), { decision: "D7", measures: 5 }, ["5 measures"]],
  ["none", options({ measures: [] }), { decision: "D7", measures: 0 }, ["0 measures"]],
], passing(["two", of(choosing)], ["four", options({ measures: ["A", "B", "C", "D"] })], ["a yes or no", of(asking)]));
const valued = (...values: readonly (readonly string[])[]) => options({ options: values.map((each) => ({ text: "By hand", patch: false, values: each })) });
rule(on.optionAnswersEachMeasure, wordings["option-answers-each-measure"], [
  ["a value that is missing", valued(["low", "slow"], ["high"]), { decision: "D7", option: 2, values: 1, measures: ["Cost", "Time"] }, ["Option 2", "1 value,", "Cost, Time"]],
  ["a value too many", valued(["low", "slow", "deep"], ["high", "fast"]), { decision: "D7", option: 1, values: 3, measures: ["Cost", "Time"] }, ["Option 1", "3 values"]],
], passing(["one value for each", of(choosing)], ["a yes or no", of(asking)]));
rule(on.decisionSaysWhatChanged, wordings["decision-says-what-changed"], [
  ["a second time without a word on it", options({ round: 2 }), { decision: "D7", round: 2 }, ["D7", "was put before"]], ["a first time with one", options({ changed: "the price" }), { decision: "D7", round: 1 }, ["was not put before"]],
], passing(["a first time", of(choosing)], ["a second time that says it", options({ round: 2, changed: "the price" })]));
rule(on.decisionRestsOnThreeFactsAtMost, wordings["decision-rests-on-three-facts-at-most"], [
  ["four facts", options({ facts: ["a", "b", "c", "d"] }), { decision: "D7", facts: 4 }, ["4 facts", "one to three"]], ["none and no word of it", options({ facts: [] }), { decision: "D7", facts: 0 }, ["no fact", "“none”"]],
  ["“none” beside a fact", options({ facts: ["none", "b"] }), { decision: "D7", facts: 2 }, ["“none” alone"]],
], passing(["one", of(choosing)], ["three", options({ facts: ["a", "b", "c"] })], ["the word that there is none", options({ facts: ["none"] })]));
const patched = (...patches: readonly boolean[]) => options({ options: patches.map((patch) => ({ text: "By hand", patch, values: ["low", "slow"] })) });
rule(on.cleanDesignComesFirst, wordings["clean-design-comes-first"], [["a patch before a clean design", patched(true, false), { decision: "D7" }, ["D7", "only mends what shows"]], ["a patch first of three", patched(true, true, false), { decision: "D7" }, ["Put that one first"]]],
  passing(["a clean design first", patched(false, true)], ["nothing but patches", patched(true, true)], ["a yes or no", of(asking)]));
rule(on.recommendationIsOneOfTheAnswers, wordings["recommendation-is-one-of-the-answers"], [3, 0].map((recommends) => [`option ${recommends} of two`, options({ recommends }), { decision: "D7", recommends, options: 2 }, [`option ${recommends}`, "has 2"]] as const),
  passing(["the last", options({ recommends: 2 })], ["a yes or no", of(asking)]));
const rejected = [{ decision: D8, title: "How is the pond dug?" }];
rule(on.rejectedQuestionComesInNewWords, wordings["rejected-question-comes-in-new-words"], [
  ["the same words", { put: choosing, rejected }, { as: "D8" }, ["D8", "other words"]], ["the same but for blanks and case", { put: { ...choosing, title: "how is  the POND dug ?" }, rejected }, { as: "D8" }, ["D8"]],
], passing(["new words", { put: { ...choosing, title: "Who digs the pond?" }, rejected }], ["nothing sent back", { put: choosing, rejected: [] }]));

rule(on.decisionHoldsTasksOfThePlan, wordings["decision-holds-tasks-of-the-plan"], [
  ["a task the plan has not", { decision: D7, holds: ["T1", "T9", "x"], tasks: [T1] }, { decision: "D7", unknown: ["T9", "x"] }, ["T9, x", "D7"]], ["“none” beside a task", { decision: D7, holds: ["none", "T1"], tasks: [T1] }, { decision: "D7", unknown: ["none"] }, ["no task none"]],
], passing(["tasks of the plan", { decision: D7, holds: ["T1"], tasks: [T1, T2] }], ["the word that none waits", { decision: D7, holds: ["none"], tasks: [T1] }], ["nothing named", { decision: D7, holds: [], tasks: [] }]));
rule(on.decisionSaysWhichWorkItHolds, wordings["decision-says-which-work-it-holds"], [["work under way and no word of it", { decision: D7, holds: [], working: [T1, T2] }, { decision: "D7", working: ["T1", "T2"] }, ["T1, T2", "D7"]]],
  passing(["a task that is named", { decision: D7, holds: ["T3"], working: [T1] }], ["the word that none waits", { decision: D7, holds: ["none"], working: [T1] }], ["nobody at work", { decision: D7, holds: [], working: [] }]));

const moves = (more: Partial<WaitingForAnAnswer>): WaitingForAnAnswer => ({ decision: D7, hasTasks: true, waiting: [T1], ends: [], chain: { is: "chain", tasks: [T1, T3] }, working: [], ...more });
const told = (more: object) => ({ decision: "D7", hasTasks: true, moves: "end", onTheChain: [], offTheChain: [], circle: [], working: [], ...more }) as const;
describe("what-an-answer-moves", () => {
  tried.add("what-an-answer-moves");
  const CASES: readonly (readonly [string, WaitingForAnAnswer, object, string])[] = [
    ["a task that holds the run longest moves its end", moves({}), told({ onTheChain: ["T1"] }), "an hour later: T1 waits for it"],
    ["what else waits is told with it", moves({ waiting: [T1, T2] }), told({ onTheChain: ["T1"], offTheChain: ["T2"] }), "T2 waits for it too."],
    ["the release moves the end whatever the tasks do", moves({ waiting: [T2], ends: ["release", "merge"] }), told({ onTheChain: ["release", "merge"], offTheChain: ["T2"] }), "the release and the merge wait for it"],
    ["a task that holds nothing longer only starts later", moves({ waiting: [T2] }), told({ moves: "starts", offTheChain: ["T2"] }), "T2 starts an hour later"],
    ["where nothing waits nothing moves", moves({ waiting: [] }), told({ moves: "nothing" }), "nothing moves"],
    ["a plan with no task moves none", moves({ hasTasks: false, waiting: [], chain: { is: "not-read" } }), told({ hasTasks: false, moves: "not-known" }), "the plan has no task yet"],
    ["in a circle the end is not known", moves({ chain: { is: "circle", tasks: [T1, T2] } }), told({ moves: "not-known", offTheChain: ["T1"], circle: ["T1", "T2"] }), "in a circle: T1, T2"],
    ["a plan that could not be read is said to be none that was", moves({ chain: { is: "not-read" } }), told({ moves: "not-known", offTheChain: ["T1"] }), "could not be read"],
    ["an agent at work on what waits is named, and no other", moves({ working: [T1, T2] }), told({ onTheChain: ["T1"], working: ["T1"] }), "at work on what waits: T1."],
  ];
  for (const [what, input, facts, words] of CASES) {
    test(what, () => {
      const said = on.whatAnAnswerMovesIsTold.consult(input);
      expect<unknown>(said).toEqual({ rule: "what-an-answer-moves", says: "tell", facts });
      if (said !== null) expect(wordings["what-an-answer-moves"](said.facts)).toContain(words);
    });
  }
});

// ---- what its answers grant

const waited = (...grants: readonly Grant[]) => ({ ...granting(...grants), waitedFor: ["deploy"] });
const approving = (approval: string): Grant => grant({ what: "approval", approval, words: "so" });
rule(on.grantIsOfWhatIsWaitedFor, wordings["grant-is-of-what-is-waited-for"], [
  ...["plan", "release", "step0", "step2", "D8"].map((approval) => [`the approval ${approval}`, { ...waited(approving(approval)), waitedFor: [approval] }, { decision: "D7", approval, why: "by-itself" }, [`“${approval}”`, "by itself"]] as const),
  ["an approval nothing waits for", waited(approving("deploy"), approving("paint")), { decision: "D7", approval: "paint", why: "not-waited-for" }, ["“paint”", "no task of the plan waits"]],
], passing(["one a task waits for", waited(approving("deploy"))], ["nothing granted", waited()], ["what is no approval", waited(grant(PLAN_CHANGE), grant(ROOM))]));
rule(on.grantedPlanChangeWasShown, wordings["granted-plan-change-was-shown"], [
  ["no change was shown", { ...granting(grant(PLAN_CHANGE)), shown: null, now: DOC }, { decision: "D7" }, ["D7", "amendment first"]], ["the plan changed since", { ...granting(grant(PLAN_CHANGE)), shown: DOC, now: LATER }, { decision: "D7" }, ["D7"]],
  ["the plan cannot be read", { ...granting(grant(PLAN_CHANGE)), shown: null, now: null }, { decision: "D7" }, ["D7"]],
], passing(["the change that was shown", { ...granting(grant(PLAN_CHANGE)), shown: DOC, now: DOC }], ["a decision that adopts none", { ...granting(grant(ROOM)), shown: null, now: DOC }]));
const over = (results: { readonly bad: readonly string[]; readonly missing: readonly string[] } | null, head: typeof HEAD | null = HEAD, one: Granted = OVER) => ({ ...granting(grant(one)), head, results });
const SHORT = "a".repeat(12);
rule(on.releaseOverHasBadResultsToShow, wordings["release-over-has-bad-results-to-show"], [
  ["there is no version", over(null, null), { decision: "D7", why: "no-version", head: "", missing: [] }, ["no commit"]], ["the results cannot be read", over(null), { decision: "D7", why: "not-read", head: HEAD, missing: [] }, [SHORT, "could not be read"]],
  ["a result is missing beside a bad one", over({ bad: ["tests"], missing: ["evidence"] }), { decision: "D7", why: "missing", head: HEAD, missing: ["evidence"] }, ["evidence", "Have each made"]],
  ["none is bad", over({ bad: [], missing: [] }), { decision: "D7", why: "none-bad", head: HEAD, missing: [] }, ["no bad result"]],
], passing(["a bad result and none missing", over({ bad: ["tests"], missing: [] })], ["a decision that releases nothing", over(null, null, DEPLOY)]));
const cause = (grants: readonly Grant[], state: "undecided" | "fixed" | "asked" = "undecided", asked: typeof D7 | null = null) => ({ ...granting(...grants), causes: [{ cause: "review.md#2", state, asked }] });
const called = (why: "asked" | "fixed" | "twice", by: string) => ({ decision: "D7", cause: "review.md#2", why, by });
rule(on.causeIsCalledOnceAndStands, wordings["cause-is-called-once-and-stands"], [
  ["a cause another decision asks", cause([grant(CAUSE)], "asked", D8), called("asked", "D8"), ["review.md#2", "D8 asks"]], ["a cause that is fixed", cause([grant(CAUSE)], "fixed"), called("fixed", ""), ["it is fixed"]],
  ["one answer that decides it twice", cause([grant(CAUSE), grant({ what: "cause", cause: "review.md#2", resolution: "defer" })]), called("twice", "1"), ["the answer 1"]],
], passing(["a cause that stands", cause([grant(CAUSE)])], ["one this very decision asked before", cause([grant(CAUSE)], "asked", D7)], ["two answers that decide it in two ways", cause([grant(CAUSE), grant(CAUSE, 2)])], ["nothing decided", cause([grant(ROOM)], "fixed")]));
rule(on.causeIsCalledBeforeAReleaseOverIt, wordings["cause-is-called-before-a-release-over-it"], [["both in one decision, by two answers", granting(grant(OVER), grant(CAUSE, 2)), { decision: "D7" }, ["D7", "by itself first"]]],
  passing(["a cause alone", granting(grant(CAUSE))], ["a release alone", granting(grant(OVER))], ["nothing", granting()]));

describe("decision-put-again-is-as-it-was", () => {
  tried.add("decision-put-again-is-as-it-was");
  const grants = [grant(DEPLOY), grant(PLAN_CHANGE, 2)];
  const decide = on.decisionPutAgainIsAsItWas.decide;
  test("it keeps every grant while the change of the plan stands shown, and drops that one once it does not", () => {
    expect(decide({ grants, isOpen: true, planChangeIsShown: true })).toEqual({ grants, changed: "nothing" });
    expect(decide({ grants, isOpen: false, planChangeIsShown: false })).toEqual({ grants: [grant(DEPLOY)], changed: "ruling-undone" });
  });
});

// ---- ruling it

const TWO = { form: "options", options: 2 } as const;
const YES_NO = { form: "yes-or-no" } as const;
const answered = (answer: number | "yes" | "no") => ({ by: "principal", answer }) as const;
const SENT_BACK = { by: "principal", rejects: "ask about the field" } as const;
const OWN = { by: "orchestrator", rule: "the stop rule names it" } as const;

rule(on.decisionWasPut, wordings["decision-was-put"], [["an answer to one that never was", { decision: D7, by: "principal", put: null }, { decision: "D7" }, ["D7", "never put"]]],
  passing(["one that was put", { decision: D7, by: "principal", put: TWO }], ["what the orchestrator takes by itself", { decision: D7, by: "orchestrator", put: null }]));
const answering = (ruling: Parameters<typeof on.answerIsOneOfTheDecisions.decide>[0]["ruling"], put: Parameters<typeof on.answerIsOneOfTheDecisions.decide>[0]["put"]) => ({ decision: D7, ruling, put });
rule(on.answerIsOneOfTheDecisions, wordings["answer-is-one-of-the-decisions"], [
  ["an option it has not", answering(answered(3), TWO), { decision: "D7", answer: "3", options: 2 }, ["“3”", "2 options"]], ["option 0", answering(answered(0), TWO), { decision: "D7", answer: "0", options: 2 }, ["“0”"]],
  ["a yes to options", answering(answered("yes"), TWO), { decision: "D7", answer: "yes", options: 2 }, ["“yes”"]], ["a number to a yes or no", answering(answered(1), YES_NO), { decision: "D7", answer: "1", options: 0 }, ["“1”", "yes or no"]],
], passing(["an option it has", answering(answered(2), TWO)], ["a no", answering(answered("no"), YES_NO)], ["a question sent back", answering(SENT_BACK, TWO)], ["the orchestrator's own", answering(OWN, TWO)], ["one never put, which another rule refuses", answering(answered(9), null)]));
const ruled = (direction: typeof yes | null): NonNullable<PutDecision["ruled"]> => ({ at: at(1), decision: D7, ruling: "2", settled: null, direction });
const again = (more: Partial<Parameters<typeof on.decisionIsRuledOnce.decide>[0]>) => ({ decision: D7, by: "principal", ruled: ruled(yes), rejected: false, isWaitedFor: false, ...more }) as const;
rule(on.rejectedDecisionTakesNoAnswer, wordings["rejected-decision-takes-no-answer"], [["an answer", again({ rejected: true }), { decision: "D7" }, ["D7", "new words"]], ["a ruling of the orchestrator's own", again({ rejected: true, by: "orchestrator" }), { decision: "D7" }, ["D7"]]],
  passing(["one that is open", again({ ruled: null })], ["one that was answered", again({})]));
rule(on.decisionIsRuledOnce, wordings["decision-is-ruled-once"], [
  ["a second answer", again({}), { decision: "D7", by: "principal" }, ["The principal ruled it already"]], ["the orchestrator over the principal", again({ by: "orchestrator", isWaitedFor: true }), { decision: "D7", by: "principal" }, ["D7"]],
  ["the orchestrator twice", again({ by: "orchestrator", ruled: ruled(null), isWaitedFor: true }), { decision: "D7", by: "orchestrator" }, ["The orchestrator ruled it already"]],
  ["the principal after the orchestrator, where nothing waits for their word", again({ ruled: ruled(null) }), { decision: "D7", by: "orchestrator" }, ["put it again"]],
], passing(["one that is open", again({ ruled: null })], ["the principal after the orchestrator, while a task waits for their word", again({ ruled: ruled(null), isWaitedFor: true })], ["one that was sent back, which another rule refuses", again({ rejected: true })]));
const shownWith = (put: typeof DOC | null, now: typeof DOC | null, one: Granted = OVER) => ({ ...granting(grant(one)), put, now });
rule(on.releaseOverIsOfTheResultsShown, wordings["release-over-is-of-the-results-shown"], [
  ["other results", shownWith(DOC, LATER), { decision: "D7" }, ["D7", "Put it again"]], ["results that can no longer be read", shownWith(DOC, null), { decision: "D7" }, ["D7"]], ["none shown", shownWith(null, null), { decision: "D7" }, ["D7"]],
], passing(["the same results", shownWith(DOC, DOC)], ["an answer that releases nothing", shownWith(null, LATER, DEPLOY)]));
const given = (how: "permission-prompt" | "waiting-reply", ...grants: readonly Grant[]) => ({ ...granting(...grants), how });
rule(on.grantIsShownAtThePrompt, wordings["grant-is-shown-at-the-prompt"], [
  ["a release over bad results by a typed reply", given("waiting-reply", grant(OVER)), { decision: "D7", grants: ["release-over"] }, ["releases over bad results", "approval prompt"]],
  ["two causes and the spending", given("waiting-reply", grant(CAUSE), grant(CAUSE), grant(SPEND), grant(DEPLOY)), { decision: "D7", grants: ["cause", "allowance"] }, ["decides a cause and raises what the run may spend"]],
], passing(["the same at the prompt", given("permission-prompt", grant(OVER), grant(CAUSE), grant(SPEND))], ["what a reply may give", given("waiting-reply", grant(DEPLOY), grant(ROOM), grant(PLAN_CHANGE))]));

describe("what-a-ruling-does", () => {
  tried.add("what-a-ruling-does");
  const grants = [grant(DEPLOY, 1), grant(ROOM, 2), grant(CAUSE, "yes")];
  const does = (ruling: Parameters<typeof on.whatARulingDoesIsChosen.decide>[0]["ruling"]) => on.whatARulingDoesIsChosen.decide({ decision: D7, ruling, grants });
  test("an answer of the principal's approves what waits for it and gives what that answer grants, and nothing of another's", () => {
    expect(does(answered(2))).toEqual({ approves: D7, declines: false, grants: [grant(ROOM, 2)] });
    expect(does(answered("yes"))).toEqual({ approves: D7, declines: false, grants: [grant(CAUSE, "yes")] });
  });
  test("a no and a question sent back decline it, and give nothing", () => {
    for (const ruling of [answered("no"), SENT_BACK]) expect(does(ruling)).toEqual({ approves: null, declines: true, grants: [] });
  });
  test("the orchestrator's own ruling and a question that was put again give nothing and decline nothing", () => {
    for (const ruling of [OWN, null]) expect(does(ruling)).toEqual({ approves: null, declines: false, grants: [] });
  });
});

rule(on.everyOpenDecisionIsAnswered, wordings["every-open-decision-is-answered"], [
  ["one left out", { open: [{ decision: D7, round: 1 }, { decision: D8, round: 2 }], answered: [{ decision: D8, round: 2 }] }, { open: ["D7.1", "D8.2"], answered: ["D8.2"] }, ["D7.1, D8.2", "answered: D8.2"]],
  ["an answer to an earlier round", { open: [{ decision: D7, round: 2 }], answered: [{ decision: D7, round: 1 }] }, { open: ["D7.2"], answered: ["D7.1"] }, ["D7.2"]],
  ["one answered twice", { open: [{ decision: D7, round: 1 }], answered: [{ decision: D7, round: 1 }, { decision: D7, round: 1 }] }, { open: ["D7.1"], answered: ["D7.1", "D7.1"] }, ["once"]],
  ["an answer where none is open", { open: [], answered: [{ decision: D7, round: 1 }] }, { open: [], answered: ["D7.1"] }, ["No decision is open"]],
  ["nothing answered", { open: [{ decision: D7, round: 1 }], answered: [] }, { open: ["D7.1"], answered: [] }, ["none was answered"]],
], passing(["all of them, in any order", { open: [{ decision: D7, round: 1 }, { decision: D8, round: 2 }], answered: [{ decision: D8, round: 2 }, { decision: D7, round: 1 }] }]));
rule(on.oneAnswerAloneGrantsIt, wordings["one-answer-alone-grants-it"], [
  ["two that adopt the plan's change", { answers: [[grant(PLAN_CHANGE)], [grant(DEPLOY), grant(PLAN_CHANGE)]] }, { grant: "plan" }, ["adopt the change to the plan"]],
  ["two that release over bad results", { answers: [[grant(OVER)], [grant(OVER)]] }, { grant: "release-over" }, ["release over bad results"]], ["two that say how far a landing may grow", { answers: [[grant(ROOM)], [grant(ROOM)]] }, { grant: "landing-size" }, ["how far a landing may grow"]],
], passing(["one of each", { answers: [[grant(PLAN_CHANGE)], [grant(OVER)], [grant(ROOM)]] }], ["what two may give", { answers: [[grant(DEPLOY), grant(SPEND), grant(CAUSE)], [grant(DEPLOY), grant(SPEND), grant(CAUSE)]] }], ["no answer", { answers: [] }]));

// ---- a second opinion

const OPINION = idOf("opinion", "o1");
const opinion = (name: string, result: GivenOpinionOnAText["result"], documents = [DOC], keptBecause: string | null = null): GivenOpinionOnAText =>
  ({ opinion: idOf("opinion", name), documents, result, reason: `${name} says so.`, stands: null, keptBecause });
const AGREES = opinion("o1", "agrees");
const OBJECTS = opinion("o2", "objects");
const KEPT = opinion("o3", "objects", [DOC], "it is not ours");
const SILENT = opinion("o4", "no-answer");

describe("opinion-to-ask-for", () => {
  tried.add("opinion-to-ask-for");
  const ask = (given_: readonly GivenOpinionOnAText[], more: Partial<OpinionWanted> = {}) => open.opinionToAskFor.decide({ given: given_, documents: [DOC], whole: false, isKept: () => true, ...more });
  test("the first time the whole is asked about, and a text with an answer not at all", () => {
    expect(ask([])).toEqual({ ask: "whole" });
    for (const one of [AGREES, OBJECTS, KEPT]) expect(ask([one])).toEqual({ ask: "nothing", stands: one });
  });
  test("where nobody answered it is asked again, and a failure never takes an answer's place", () => {
    expect(ask([SILENT])).toEqual({ ask: "whole" });
    expect(ask([OBJECTS, SILENT])).toEqual({ ask: "nothing", stands: OBJECTS });
    expect(ask([OBJECTS, AGREES])).toEqual({ ask: "nothing", stands: AGREES });
  });
  test("after a change only the change is asked about, with what the last answer left open and every objection kept over", () => {
    const now = { documents: [LATER] };
    expect(ask([KEPT, SILENT, AGREES], now)).toEqual({ ask: "change", since: AGREES, open: null, kept: [KEPT] });
    expect(ask([KEPT, OBJECTS], now)).toEqual({ ask: "change", since: OBJECTS, open: OBJECTS, kept: [KEPT] });
    expect(ask([OBJECTS, KEPT], now)).toEqual({ ask: "change", since: KEPT, open: null, kept: [KEPT] });
    expect(ask([AGREES, opinion("o5", "no-answer", [LATER])], now)).toMatchObject({ ask: "change", since: AGREES });
  });
  test("an opinion on more documents, or on fewer, is none on these", () => {
    const onBoth = opinion("o6", "agrees", [DOC, LATER]);
    expect(ask([onBoth])).toMatchObject({ ask: "change", since: onBoth });
    expect(ask([AGREES], { documents: [DOC, LATER] })).toMatchObject({ ask: "change", since: AGREES });
    expect(ask([onBoth], { documents: [LATER, DOC] })).toEqual({ ask: "nothing", stands: onBoth });
  });
  test("a text that cannot be read any more cannot be compared, so the whole is asked about", () => {
    expect(ask([AGREES], { documents: [LATER], isKept: (one) => one !== OPINION })).toEqual({ ask: "whole" });
    expect(ask([AGREES], { documents: [DOC, LATER], isKept: () => false })).toEqual({ ask: "whole" });
  });
  test("the whole may be asked about anew, but not to be rid of an objection", () => {
    for (const one of [AGREES, KEPT, SILENT]) expect(ask([one], { whole: true })).toEqual({ ask: "whole" });
    expect(ask([OBJECTS], { whole: true })).toEqual({ ask: "nothing", stands: OBJECTS });
  });
});
rule(open.objectionIsAnsweredBeforeACall, wordings["objection-is-answered-before-a-call"], [
  ["a decision it objects to", { of: "call", stands: OBJECTS }, { of: "call", reason: "o2 says so." }, ["the decision", "o2 says so."]], ["a design it objects to", { of: "design", stands: OBJECTS }, { of: "design", reason: "o2 says so." }, ["the design"]],
], passing(["one it agrees to", { of: "call", stands: AGREES }], ["one that was kept over it", { of: "call", stands: KEPT }], ["no answer", { of: "call", stands: SILENT }], ["none asked for", { of: "design", stands: null }]));
rule(open.onlyAnObjectionIsKeptOver, wordings["only-an-objection-is-kept-over"], [
  ["a text it agrees to", { of: "design", stands: AGREES }, { of: "design" }, ["the design"]], ["a text it said nothing of", { of: "call", stands: SILENT }, { of: "call" }, ["the decision"]], ["a text nobody was asked about", { of: "call", stands: null }, { of: "call" }, ["nothing to keep it over"]],
], passing(["a text it objects to", { of: "design", stands: OBJECTS }], ["one that was kept already, for another reason", { of: "design", stands: KEPT }]));
rule(open.noOpinionWasGiven, wordings["no-opinion-was-given"], [["that none came", { of: "call", stands: SILENT }, { of: "call", reason: "o4 says so." }, ["o4 says so.", "the decision", "goes on"]]],
  passing(["an answer", { of: "call", stands: AGREES }], ["an objection", { of: "call", stands: OBJECTS }], ["none asked for", { of: "call", stands: null }]));

// ---- an open question

const QUESTION: OpenQuestion = { at: at(10), question: idOf("open-question", "q1"), words: "Is it dug?" };
describe("what-an-open-question-waits-on", () => {
  tried.add("what-an-open-question-waits-on");
  const decide = (about: QuestionAbout) => { const { question, ...rest } = open.whatAnOpenQuestionWaitsOn.decide({ question: QUESTION, on: about }); expect(question).toBe(QUESTION); return rest; };
  const principal = { waitsOn: "principal" } as const;
  const approved = (seconds: number): GivenApproval => ({ at: at(seconds), of: "deploy", documents: [], commit: null, early: false, number: null, direction: yes });
  const approval = (more: Partial<Extract<QuestionAbout, { readonly about: "approval" }>>) => decide({ about: "approval", given: null, tasks: [], ...more });

  test("what is handed on waits for the approval of the release, and a delivery for the close", () => {
    expect(decide({ about: "carried-forward" })).toEqual({ waitsOn: "entry", kind: "approval-given" });
    expect(decide({ about: "delivery" })).toEqual({ waitsOn: "entry", kind: "run-closed" });
  });
  test("a ruling settles a decision, but not the orchestrator's own while a task waits for the principal's", () => {
    expect(decide({ about: "decision", ruled: null, isWaitedFor: false })).toEqual(principal);
    expect(decide({ about: "decision", ruled: ruled(yes), isWaitedFor: true })).toEqual({ waitsOn: "nothing", settledBy: "decision-ruled" });
    expect(decide({ about: "decision", ruled: ruled(null), isWaitedFor: false })).toEqual({ waitsOn: "nothing", settledBy: "decision-ruled" });
    expect(decide({ about: "decision", ruled: ruled(null), isWaitedFor: true })).toEqual(principal);
  });
  test("an approval given after the question settles it, one from before does not, and neither does a task still waiting", () => {
    expect(approval({ given: approved(11) })).toEqual({ waitsOn: "nothing", settledBy: "approval-given" });
    expect(approval({ given: approved(10) })).toEqual(principal);
    // One given in advance is a yes to what comes after it.
    expect(approval({ given: { ...approved(9), early: true } })).toEqual({ waitsOn: "nothing", settledBy: "approval-given" });
    expect(approval({ tasks: ["landed", "pending"] })).toEqual(principal);
    expect(approval({})).toEqual(principal);
  });
  test("once every task that asked is over, nobody waits for the answer", () => {
    expect(approval({ tasks: ["dropped", "landed"] })).toEqual({ waitsOn: "nothing", settledBy: "landed" });
    expect(decide({ about: "limit", task: "dropped" })).toEqual({ waitsOn: "nothing", settledBy: "task-dropped" });
    expect(decide({ about: "limit", task: "working" })).toEqual(principal);
  });
  test("the passes of the reviews and a cause are settled by what was recorded, and a cause put off waits for the release", () => {
    expect(decide({ about: "review-passes", areInside: false })).toEqual(principal);
    expect(decide({ about: "review-passes", areInside: true })).toEqual({ waitsOn: "nothing", settledBy: "review-recorded" });
    expect(decide({ about: "cause", settledBy: null, isDeferred: false })).toEqual(principal);
    for (const settledBy of ["task-started", "cause-linked"] as const) expect(decide({ about: "cause", settledBy, isDeferred: false })).toEqual({ waitsOn: "nothing", settledBy });
    expect(decide({ about: "cause", settledBy: "cause-resolved", isDeferred: true })).toEqual({ waitsOn: "entry", kind: "approval-given" });
  });
  test("a waiver the principal declined waits for the next review, and one that work may make needless for that work", () => {
    expect(decide({ about: "waiver", isDeclined: true, underWay: null })).toEqual({ waitsOn: "entry", kind: "review-recorded" });
    expect(decide({ about: "waiver", isDeclined: false, underWay: "landed" })).toEqual({ waitsOn: "entry", kind: "landed" });
    expect(decide({ about: "waiver", isDeclined: false, underWay: null })).toEqual(principal);
  });
  test("a held merge waits for its waivers, and for the principal as soon as one of them does or none is open", () => {
    const other: OpenQuestion = { ...QUESTION, question: idOf("open-question", "q2") };
    const work = { question: other, waitsOn: "entry", kind: "landed" } as const;
    expect(decide({ about: "held-merge", waivers: [work, work] })).toEqual({ waitsOn: "entry", kind: "landed" });
    expect(decide({ about: "held-merge", waivers: [work, { question: other, waitsOn: "principal" }] })).toEqual(principal);
    expect(decide({ about: "held-merge", waivers: [] })).toEqual(principal);
  });
  test("anything else waits for the principal", () => expect(decide({ about: "anything-else" })).toEqual(principal));
});
rule(open.decisionIsRuledAndNotClosed, wordings["decision-is-ruled-and-not-closed"], [["the question of a decision", { decision: D7 }, { decision: "D7" }, ["D7", "Nothing was closed"]]], passing(["any other", { decision: null }]));
const Q2 = idOf("open-question", "q2");
rule(open.onlyAnOpenQuestionIsClosed, wordings["only-an-open-question-is-closed"], [
  ["one that is not open", { given: "q9", open: [QUESTION.question, Q2] }, { given: "q9", open: ["q1", "q2"] }, ["“q9”", "q1, q2"]], ["any where none is", { given: "q1", open: [] }, { given: "q1", open: [] }, ["None is."]],
], passing(["one that is open", { given: "q2", open: [QUESTION.question, Q2] }]));

rule(open.earlyApprovalLeavesOutWhatIsAskedEachTime, wordings["early-approval-leaves-out-what-is-asked-each-time"],
  ["merge", "push", "rewrite", "tag", "release", "judge", "check-from", "plan", "amend", "step0", "step3", "D7"].map((name) => [`a yes to ${name}`, { of: name }, { of: name }, [`“${name}”`, "each time"]] as const),
  passing(["an approval of the plan's own", { of: "deploy" }], ["one that only begins like a decision", { of: "D7a" }], ["one that only begins like a push", { of: "push-notes" }]));
rule(open.earlyApprovalIsOfWhatATaskWaitsFor, wordings["early-approval-is-of-what-a-task-waits-for"],
  [
    ["a name no task has", { of: "deploy", waitedFor: ["deploy-db", "plan"] }, { of: "deploy", waitedFor: ["deploy-db", "plan"] }, ["“deploy”", "deploy-db, plan"]], ["a pattern", { of: "deploy-*", waitedFor: ["deploy-db"] }, { of: "deploy-*", waitedFor: ["deploy-db"] }, ["“deploy-*”"]],
    ["any where no task waits", { of: "deploy", waitedFor: [] }, { of: "deploy", waitedFor: [] }, ["No task waits for an approval"]],
  ],
  passing(["one a task waits for", { of: "deploy-db", waitedFor: ["plan", "deploy-db"] }]));

// ---- an instruction to an agent

const instruction = (name: string, more: Partial<Instruction> = {}): Instruction =>
  ({ at: at(1), instruction: idOf("instruction", name), words: `Do ${name}.`, task: null, agent: null, own: null, direction: null, shownTo: new Set(), settled: null, ...more });
const INSTRUCTIONS = [
  instruction("i1"), instruction("i2", { task: T1 }), instruction("i3", { task: T2 }), instruction("i4", { shownTo: new Set([ADA]) }),
  instruction("i5", { task: T1, settled: { at: at(2), instruction: idOf("instruction", "i5"), how: "settled", home: null, direction: null } }),
];
const bound = { task: T1, agent: ADA, instructions: INSTRUCTIONS };
const UNREAD = { instructions: ["i1: Do i1.", "i2: Do i2.", "i5: Do i5."] };
const free = passing(["an agent that was shown each", { ...bound, instructions: INSTRUCTIONS.slice(3, 4) }], ["an instruction to another task", { ...bound, instructions: INSTRUCTIONS.slice(2, 3) }], ["none at all", { ...bound, instructions: [] }]);
const TO_ALL = ["one to every agent, where the agent has no task", { ...bound, task: null }, { instructions: ["i1: Do i1."] }, ["i1: Do i1."]] as const;
rule(open.instructionIsToldToItsAgent, wordings["instruction-is-told-to-its-agent"], [["those that bind it and were not shown, in their order", bound, UNREAD, ["binds you", "i1: Do i1.\ni2: Do i2."]], TO_ALL], free);
rule(open.noCommitUnderUnreadInstructions, wordings["no-commit-under-unread-instructions"], [["a commit under those it did not read", bound, UNREAD, ["No commit was made", "i2: Do i2.", "commit again"]], TO_ALL], free);

// ---- the amending of a plan

const planText = (head: readonly string[], ...tasks: readonly (readonly [id: string, task: string, size: string, files: string, serves?: string, deps?: string, step?: string])[]): string =>
  ["---", "base-sha: 0a1b2c3", ...head, "---", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files | artifact | status |", `|${" --- |".repeat(10)}`,
    ...tasks.map(([id, task, size, files, serves = "REQ-1", deps = "—", step = "4"]) => `| ${id} | ${step} | build | ${task} | ${deps} | ${size} | ${serves} | ${files} | — | pending |`), ""].join("\n");
const readOf = (text: string) => ({ digest: digestOf(text), reading: readPlan(documentOf(text)) });
const DIG = ["T1", "Dig the pond", "30", "src/pond.ts"] as const;
const FILL = ["T2", "Fill the pond", "20", "src/water.ts"] as const;
const WAS = planText([], DIG, FILL);
const changed = (now: string, was = WAS): ChangedPlan => ({ approved: readOf(was), found: readOf(now), isTest: (path) => path.startsWith("tests/") });

describe("amendment-of-a-plan", () => {
  tried.add("amendment-of-a-plan");
  const amendment = (now: string, was = WAS) => amending.amendmentOfAPlan.decide(changed(now, was));
  const none = { added: [], changed: [], removed: [], settings: [], asksApproval: false };

  test("the plans the cases are made of are sound", () => expect([readOf(WAS).reading.valid, readOf(planText(["release: 1.0.0"], DIG)).reading.valid]).toEqual([true, true]));
  test("the same plan has nothing to ask, and neither has one with other words beside its head and its tasks", () => {
    expect(amendment(WAS)).toEqual({ ...none, approved: digestOf(WAS), found: digestOf(WAS) });
    expect(amendment(`${WAS}\n## Notes\n\nIt rained.\n`)).toMatchObject(none);
  });
  test("a fix inside the files the plan names is the orchestrator's, with a test of its own and its record", () => {
    expect(amendment(planText([], DIG, FILL, ["T3", "Mend the edge", "10", "src/pond.ts, tests/edge.test.ts, record/pond.md"]))).toMatchObject({ ...none, added: ["T3"] });
  });
  test("a task that writes another file changes what is released, a folder round a named file too", () => {
    for (const files of ["src/edge.ts", "src/", "src/pond.ts, docs/edge.md"]) expect(amendment(planText([], DIG, FILL, ["T3", "Mend the edge", "10", files]))).toMatchObject({ added: ["T3"], asksApproval: true });
    expect(amendment(planText([], ["T1", "Dig the pond", "30", "src/pond.ts, src/edge.ts"], FILL))).toMatchObject({ changed: ["T1"], asksApproval: true });
  });
  test("how long a task takes is the orchestrator's, and what it is to do is not", () => {
    expect(amendment(planText([], ["T1", "Dig the pond", "45", "src/pond.ts"], FILL))).toMatchObject({ ...none, changed: ["T1"] });
    expect(amendment(planText([], ["T1", "Dig a well", "30", "src/pond.ts"], FILL))).toMatchObject({ changed: ["T1"], asksApproval: true });
    expect(amendment(planText([], [...DIG, "REQ-2"], FILL))).toMatchObject({ changed: ["T1"], asksApproval: true });
  });
  test("a task that writes one file fewer was changed, and the order of its files counts", () => {
    const both = (files: string): string => planText([], ["T1", "Dig the pond", "30", files], FILL);
    expect(amendment(both("src/pond.ts"), both("src/pond.ts, src/edge.ts"))).toMatchObject({ ...none, changed: ["T1"] });
    expect(amendment(both("src/edge.ts, src/pond.ts"), both("src/pond.ts, src/edge.ts"))).toMatchObject({ ...none, changed: ["T1"] });
  });
  /** The pond is dug, then filled. Each waits for what is named. */
  const waiting = (dig: string, fill: string, ...more: readonly (readonly [string, string, string, string, string, string])[]): string => planText([], [...DIG, "REQ-1", dig], [...FILL, "REQ-1", fill], ...more);
  test("a task that no longer waits for an approval or for something outside the run is the principal's to let go on", () => {
    const approved = waiting("approval:deploy, ext:the-permit", "T1");
    expect(readOf(approved).reading.valid).toBe(true);
    expect(amendment(approved, approved)).toMatchObject(none);
    for (const left of ["ext:the-permit", "approval:deploy", "—", "approval:test, ext:the-permit", "ext:deploy, approval:deploy"]) {
      expect(amendment(waiting(left, "T1"), approved)).toMatchObject({ changed: ["T1"], removed: [], settings: [], asksApproval: true });
    }
  });
  test("neither is it let go on by taking out the task it waited through", () => {
    expect(amendment(waiting("approval:deploy", "—"), waiting("approval:deploy", "T1"))).toMatchObject({ changed: ["T2"], asksApproval: true });
    const through = (fill: string, mend: string): string => waiting("approval:deploy", fill, ["T3", "Mend the edge", "10", "src/edge.ts", "REQ-1", mend]);
    expect(amendment(through("T1", "—"), through("T1", "T2"))).toMatchObject({ changed: ["T3"], asksApproval: true });
    expect(amendment(through("—", "T2"), through("T1", "T2"))).toMatchObject({ changed: ["T2"], asksApproval: true });
  });
  test("a wait that is added, put in another order or had through another task takes nothing away, and neither does one for a task that waits for nothing of the kind", () => {
    expect(amendment(waiting("ext:the-permit, approval:deploy", "—"), waiting("approval:deploy, ext:the-permit", "—"))).toMatchObject({ ...none, changed: ["T1"] });
    expect(amendment(waiting("approval:deploy", "approval:deploy, ext:the-permit"), waiting("approval:deploy", "—"))).toMatchObject({ ...none, changed: ["T2"] });
    expect(amendment(waiting("approval:deploy", "T1"), waiting("approval:deploy", "approval:deploy"))).toMatchObject({ ...none, changed: ["T2"] });
    expect(amendment(waiting("—", "—"), waiting("—", "T1"))).toMatchObject({ ...none, changed: ["T2"] });
  });
  test("what a task waits for by its step and its kind is kept too, though another task is the one that changed", () => {
    const ends = (step: string, kind: string): string => planText([], DIG, [...FILL, "REQ-1", "—", step]).replace("| build | Fill", `| ${kind} | Fill`)
      .concat("| T4 | 8 | integrate | Merge the release | — | 10 | REQ-1 | — | — | pending |\n");
    // The document of the release is made at a late step, and the merge waits for the principal's yes to that release.
    expect(readOf(ends("7", "doc")).reading.valid).toBe(true);
    expect(amendment(ends("7", "doc"), ends("7", "doc"))).toMatchObject(none);
    expect(amendment(ends("4", "doc"), ends("7", "doc"))).toMatchObject({ changed: ["T2"], asksApproval: true });
    // A test after the reviews waits for them, and one before them does not.
    expect(amendment(ends("5", "test"), ends("7", "test"))).toMatchObject({ changed: ["T2"], asksApproval: true });
  });
  test("a task that is gone and a setting that is another one are the principal's", () => {
    expect(amendment(planText([], DIG))).toMatchObject({ removed: ["T2"], asksApproval: true });
    expect(amendment(planText(["release: 2.0.0", "live-spend: 5"], DIG, FILL))).toMatchObject({ settings: ["release", "allowances"], added: [], changed: [], asksApproval: true });
  });
  test("a task that came to have a fault was changed and is not gone, and one whose fault is the old one is as it was", () => {
    const unread = (head: readonly string[]): string => planText(head, DIG, FILL).replace("| build | Fill", "| bild | Fill");
    expect(readOf(unread([])).reading.valid).toBe(false);
    expect(amendment(unread([]))).toMatchObject({ changed: ["T2"], removed: [], asksApproval: true });
    // What a task waited for that could not be read is not known, so neither is whether it still does.
    const both = planText([], ["T1", "Dig the pond", "30", "src/pond.ts, src/water.ts"], FILL);
    expect(amendment(both, both.replace("| build | Fill", "| bild | Fill"))).toMatchObject({ changed: ["T2"], added: [], asksApproval: true });
    expect(amendment(planText([], DIG), unread([]))).toMatchObject({ changed: [], added: [], asksApproval: true });
    expect(amendment(unread(["walk: required"]), unread([]))).toMatchObject({ changed: [], removed: [], added: [] });
  });
});

const standing: Approval = { is: "standing", of: "plan", given: { at: at(0), of: "plan", documents: [DOC], commit: null, early: false, number: null, direction: yes } };
const outOfDate: Approval = { ...standing, is: "out-of-date", changed: [DOC, LATER] };
const absent: Approval = { is: "absent", of: "plan" };
rule(amending.onlyAnApprovedPlanIsAmended, wordings["only-an-approved-plan-is-amended"], [["a plan nobody approved", { approval: absent }, { of: "plan" }, ["not approved", "whole plan"]]], passing(["an approved plan that changed", { approval: outOfDate }], ["an approved plan as it was", { approval: standing }]));
rule(amending.amendmentChangesThePlan, wordings["amendment-changes-the-plan"], [["a plan as it was approved", { approval: standing }, { of: "plan" }, ["as the principal approved it"]]], passing(["a plan that changed", { approval: outOfDate }], ["a plan nobody approved, which another rule refuses", { approval: absent }]));

const limits = (allowances: Partial<StatedLimits["allowances"]>, starts: readonly (readonly [string, number])[] = []): StatedLimits => ({
  allowances: { code: null, comment: null, tests: null, tools: null, "review-passes": null, "live-spend": null, ...allowances }, startsOfAKind: new Map(starts),
});
const limited = (approved: StatedLimits, found: StatedLimits, raised: LimitsOfAChange["raised"] = []): LimitsOfAChange => ({ approved, found, raised });
const RAISED: LimitsOfAChange["raised"] = [{ at: at(5), allowance: "live-spend", to: 20, adds: null, direction: yes }];
rule(amending.amendmentMovesNoLimit, wordings["amendment-moves-no-limit"], [
  ["a limit that goes up", limited(limits({ "live-spend": 5 }), limits({ "live-spend": 9 })), { raisable: ["live-spend"], fixed: [] }, ["live-spend", "raise it instead"]], ["a limit that goes down", limited(limits({ code: 50 }), limits({ code: 10 })), { raisable: ["code"], fixed: [] }, ["approved: code."]],
  ["a limit that is taken out", limited(limits({ tests: 50 }), limits({})), { raisable: ["tests"], fixed: [] }, ["approved: tests."]],
  ["passes of a review where the plan granted none", limited(limits({}), limits({ "review-passes": 2 })), { raisable: ["review-passes"], fixed: [] }, ["review-passes"]],
  ["a limit that was raised and not stated", limited(limits({}), limits({ "live-spend": 20 }), RAISED), { raisable: ["live-spend"], fixed: [] }, ["live-spend"]],
  ["a ceiling of the starts that moves, and one that goes", limited(limits({ "live-spend": 5 }, [["build", 20], ["review", 9], ["walk", 2]]), limits({ "live-spend": 6 }, [["build", 30], ["walk", 2]])), { raisable: ["live-spend"], fixed: ["build", "review"] }, ["live-spend", "ceiling of the starts for build, review"]],
], passing(
  ["limits as they were", limited(limits({ "live-spend": 5 }, [["build", 20]]), limits({ "live-spend": 5 }, [["build", 20]]))], ["a limit the plan did not state", limited(limits({}), limits({ "live-spend": 5 }, [["build", 20]]))],
  ["a raise the plan does not repeat", limited(limits({ "live-spend": 5 }), limits({ "live-spend": 5 }), RAISED)],
));

const fault = (task: string | null, says: string) => ({ task, says });
const faulty = (found: readonly ReturnType<typeof fault>[], approved: readonly ReturnType<typeof fault>[]) => ({ found, approved, amendment: { added: [T3], changed: [T1] } });
const OLD = fault("T2", "its size is no number");
rule(amending.faultWasApprovedAlready, wordings["fault-was-approved-already"], [
  ["an old fault of a task that was not touched, and one of no task", faulty([OLD, fault(null, "no walk is planned")], [OLD, fault(null, "no walk is planned")]), { faults: ["T2: its size is no number", "no walk is planned"] }, ["T2: its size is no number\nno walk is planned", "do not hold it back"]],
], passing(["a new fault", faulty([OLD], [])], ["the same fault of another task", faulty([OLD], [fault("T9", OLD.says)])], ["an old fault of a task that was touched", faulty([fault("T1", "so")], [fault("T1", "so")])], ["no fault", faulty([], [OLD])]));
describe("the faults a change answers for", () => {
  test("they are those the checks count before the change is put: every one that is new or of a task that was touched", async () => {
    const { faultsOfAChange } = await import("../../../payload/ts/domain/steps/amendment.ts");
    expect(faultsOfAChange(faulty([OLD, fault("T1", "so"), fault("T2", "another")], [OLD, fault("T1", "so")]))).toEqual({ own: [fault("T1", "so"), fault("T2", "another")], approvedWith: [OLD] });
  });
});

// ---- the module

describe("the rules of this part", () => {
  const mine = [...on.decisionRules, ...open.questionRules, ...amending.amendmentRules];
  test("the module holds them, and each has cases here", () => {
    const names = new Set<string>(rules.map(({ name }) => name));
    expect(mine.map(({ name }) => name).filter((name) => !names.has(name) || !tried.has(name))).toEqual([]);
    expect(tried.size).toBe(mine.length);
  });

  /** What no yes of the principal to a single call can stand in for: each keeps what their words mean, or what they were shown. */
  const NEVER = [
    "decision-has-a-number", "granted-plan-change-was-shown", "release-over-has-bad-results-to-show", "cause-is-called-before-a-release-over-it", "decision-was-put", "answer-is-one-of-the-decisions",
    "rejected-decision-takes-no-answer", "decision-is-ruled-once", "release-over-is-of-the-results-shown", "grant-is-shown-at-the-prompt", "every-open-decision-is-answered",
    "objection-is-answered-before-a-call", "only-an-objection-is-kept-over", "decision-is-ruled-and-not-closed", "only-an-open-question-is-closed", "early-approval-leaves-out-what-is-asked-each-time",
    "early-approval-is-of-what-a-task-waits-for", "no-commit-under-unread-instructions", "only-an-approved-plan-is-amended", "amendment-changes-the-plan", "amendment-moves-no-limit",
  ];
  test("the principal may go over every refusal but those that guard what their words mean", () => {
    expect(mine.flatMap((one): readonly string[] => ("override" in one && one.override === "never" ? [one.name] : []))).toEqual(NEVER);
  });

  /** The adding of a task is of the plan: its places wait for a row of that module. */
  const OF_THE_PLAN: readonly (readonly [file: string, from: number, to: number, places: number])[] = [["hooks/poker/plan.sh", 747, 1169, 55], ["hooks/session-poker.sh", 360, 419, 16]];
  const isOfThePlan = ({ file, line, carriedBy }: Place): boolean => carriedBy === "" && OF_THE_PLAN.some(([name, from, to]) => name === file && line >= from && line <= to);
  const all = placesOf("steps");
  const ofTheSteps = all.filter((place) => !isOfThePlan(place));

  test("no place is without what carries it, but those of the adding of a task", () => {
    expect(ofTheSteps.length).toBeGreaterThan(400);
    expect(faultsIn(ofTheSteps, allRules)).toEqual([]);
    for (const [name, , , places] of OF_THE_PLAN) expect([name, all.filter((place) => place.file === name && isOfThePlan(place)).length]).toEqual([name, places]);
  });
  test("a place that says nothing, or names no rule, is seen", () => {
    const first = ofTheSteps.find(({ file }) => file === "hooks/poker/sitrep.sh");
    if (first === undefined) throw new Error("the list has no place of a decision");
    for (const wrong of WRONG_CARRIERS) expect(faultsIn([{ ...first, carriedBy: wrong }], allRules)).toEqual([`hooks/poker/sitrep.sh ${first.line}: ${wrong === "" ? "nothing carries it" : wrong}`]);
  });
  test("each rule is named by a place, but those the shell has no place for", () => {
    // The shell asks for an early approval where it records a permission, so its places are in that list.
    const carried = new Set([...all, ...placesOf("permissions")].map(({ carriedBy }) => carriedBy));
    expect(mine.map(({ name }) => name).filter((name) => !carried.has(name))).toEqual(["reply-is-shown", "person-sits-at-the-process", "prompt-is-read-as-a-reply", "reply-to-a-question-not-shown", "decision-waits-for-a-typed-reply"]);
  });
});
