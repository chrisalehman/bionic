// The tools on decisions, each from end to end: a call that does its job with the entries it wrote read back, a call each of its rules
// refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub to the plugin
// as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync } from "node:fs";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { at } from "../support/rule-cases.ts";
import { keepInRun, planAt, put, RUN } from "../support/run-on-disk.ts";
import { configurationAt, digestAt, headOf, planText, runToApprove, SESSION } from "../support/run-to-approve.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { type Answer, answer, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, offered, ruled, testRunsThatCannotGoOn } from "../support/tool-answers.ts";
import { inSession, keepAgent, PAYMENTS, twoRuns } from "../support/two-runs.ts";

const LIMIT = 60_000;
type Entry = RunEntry["entry"];
type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
const inRun = <Kind extends Entry["kind"]>(where: World, ...kinds: readonly Kind[]): readonly Of<Kind>[] => entriesIn(where, RUN, ...kinds);
const session = (where: World): ClaudeCode => inSession(where, SESSION);
const D = (number: number) => idOf("decision", `D${String(number)}`);

/** A decision between options that every rule lets through, with other words where a test gives them. */
const between = (more: Arguments = {}): Arguments => ({
  decision: "next", title: "How is the pond lined", holds: ["T1"], undoing: "costly", undoingWhy: "the pond is emptied first", principle: "Water stays where it is put.",
  facts: ["the soil holds water by itself"], why: "Clay mends itself.", measures: ["Cost", "Life"],
  options: [{ text: "Line it with clay", patch: false, values: ["40 hours", "50 years"] }, { text: "Lay a foil", patch: true, values: ["4 hours", "10 years"] }], recommends: 1, ...more,
});
const without = (name: string): Arguments => Object.fromEntries(Object.entries(between()).filter(([one]) => one !== name));
const ofYesOrNo = (more: Arguments = {}): Arguments => ({
  decision: "next", title: "Is the pond fenced", holds: ["none"], undoing: "easy", undoingWhy: "a fence comes off in a day", facts: ["none"], why: "Children play there", yes: "A fence goes up", no: "It stays open", recommends: "yes", ...more,
});
const FRAME = [
  "### D2 · How is the pond lined", "", "**1. Line it with clay**", "- Cost: 40 hours", "- Life: 50 years", "", "**2. Lay a foil** (a patch)", "- Cost: 4 hours", "- Life: 10 years", "",
  "**Recommended: option 1.** Clay mends itself.", "", "Costly to undo: the pond is emptied first.", "Water stays where it is put.", "The answer changes if the soil holds water by itself.",
].join("\n");
type Moved = Parameters<typeof ruled<"what-an-answer-moves">>[1];
const moves = (decision: string, of: Partial<Moved>): string =>
  ruled("what-an-answer-moves", { decision, hasTasks: true, moves: "nothing", onTheChain: [], offTheChain: [], circle: [], working: [], ...of });
const putOf = async (claude: ClaudeCode, given: Arguments): Promise<Answer> => answer(claude, "decision_put", given);
/** Each call is refused with exactly these words, and nothing is recorded for it. */
async function expectRefused(where: World, calls: readonly (readonly [Arguments, string])[]): Promise<void> {
  const held = inRun(where, "decision-put").length;
  await using claude = session(where);
  for (const [given, words] of calls) expect(offered(await putOf(claude, given)).answer).toEqual(not(words));
  expect(inRun(where, "decision-put", "open-question-asked", "reply-awaited").filter(({ kind }) => kind === "decision-put")).toHaveLength(held);
}

// ---- one is put

describe("decision put", () => {
  test("one between options is recorded with every word under the number after the design's own, and the reply that waits holds its two texts as they were printed", async () => {
    const where = runToApprove();
    await using claude = session(where);
    const replyLine = "Reply **1** or **2**";
    expect(await putOf(claude, between())).toEqual(done(
      message("decision-is-put", { decision: "D2", round: 1, title: "How is the pond lined" }), moves("D2", { moves: "end", onTheChain: ["T1"] }), message("question-to-show", {}), FRAME, replyLine,
    ));
    expect(inRun(where, "decision-put")).toEqual([{
      kind: "decision-put", decision: D(2), question: "How is the pond lined", options: ["Line it with clay", "Lay a foil"], recommended: "1",
      whole: {
        form: "options", holds: ["T1"], undoing: "costly", undoingWhy: "the pond is emptied first", principle: "Water stays where it is put.", facts: ["the soil holds water by itself"], why: "Clay mends itself.", changed: null,
        measures: ["Cost", "Life"], options: [{ text: "Line it with clay", patch: false, values: ["40 hours", "50 years"] }, { text: "Lay a foil", patch: true, values: ["4 hours", "10 years"] }], recommends: 1, grants: [],
      },
    }]);
    expect(inRun(where, "open-question-asked")).toEqual([{ kind: "open-question-asked", question: idOf("open-question", "decision-D2"), words: "D2 · How is the pond lined", about: { is: "decision", decision: D(2) } }]);
    expect(inRun(where, "reply-awaited")).toMatchObject([{ replies: ["D2: 1", "D2: 2"], sentence: FRAME, replyLine }]);
  }, LIMIT);
  test("one that asks yes or no says what each does, and while another is open its answers name it", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await putOf(claude, between());
    const frame = "### D3 · Is the pond fenced\n\n- **Yes:** A fence goes up.\n- **No:** It stays open.\n- A yes also grants: the approval “deploy-window”.\n\n**Recommended: yes.** Children play there.\n\nEasy to undo: a fence comes off in a day.";
    const given = ofYesOrNo({ grants: [{ what: "approval", answer: "yes", approval: "deploy-window", words: "the window of the fence" }] });
    expect(await putOf(claude, given)).toEqual(done(
      message("decision-is-put", { decision: "D3", round: 1, title: "Is the pond fenced" }), moves("D3", {}), message("question-to-show", {}), frame, "Reply **D3: yes** or **D3: no**",
    ));
    expect(inRun(where, "decision-put")[1]).toMatchObject({ options: [], recommended: "yes", whole: { holds: [], facts: ["none"], grants: [{ what: "approval", answer: "yes", approval: "deploy-window", words: "the window of the fence" }] } });
    expect(inRun(where, "reply-awaited")[1]?.replies).toEqual(["D3: yes", "D3: no"]);
  }, LIMIT);
  test("one whose answer only the prompt of a call can show whole leaves no reply that waits, and the agent is told to make that call", async () => {
    const where = runToApprove([], { head: ["live-spend: 10"] });
    await using claude = session(where);
    const [words, failed] = await putOf(claude, ofYesOrNo({ grants: [{ what: "allowance", answer: "yes", allowance: "live-spend", to: 25 }] }));
    const frame = "- A yes also grants: the limit “live-spend” from $10 to $25.";
    expect([failed, words.split("\n").includes(frame), words.includes(message("decision-to-show-for-a-call", { decision: "D2" })), words.includes(message("question-to-show", {}))]).toEqual([false, true, true, false]);
    expect([inRun(where, "decision-put").length, inRun(where, "open-question-asked").length, inRun(where, "reply-awaited")]).toEqual([1, 1, []]);
  }, LIMIT);

  test("put again to a core that was started again it has every word it had, one round on, and its frame says that nothing changed", async () => {
    const where = runToApprove();
    const once = async (given: Arguments): Promise<Answer> => { await using claude = session(where); return await putOf(claude, given); };
    await once(between());
    const [second, third] = [await once({ decision: "D2", again: true }), await once({ decision: "D2", again: true })];
    const said = (round: number): Answer => done(
      message("decision-is-put", { decision: "D2", round, title: "How is the pond lined" }), moves("D2", { moves: "end", onTheChain: ["T1"] }), message("question-to-show", {}),
      `${FRAME}\n\nRound ${String(round)}: nothing: it is put again as it was.`, "Reply **1** or **2**",
    );
    expect([second, third]).toEqual([said(2), said(3)]);
    const [first, ...later] = inRun(where, "decision-put");
    expect(later).toHaveLength(2);
    for (const one of later) expect<unknown>({ ...one, whole: { ...one.whole, changed: null } }).toEqual({ ...first, whole: { ...first?.whole, changed: null } });
    // The reply that waited for it is not to what stands now.
    expect(new Set(inRun(where, "reply-awaited").map(({ digest }) => digest)).size).toBe(3);
  }, LIMIT);
  test("one that was ruled is open again once it is put again, and what its answer approved is approved no more", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await putOf(claude, between({ holds: ["none"] }));
    const direction = { how: "permission-prompt", call: idOf("tool-call", "c9") } as const;
    keepInRun(where, at(3), [{ kind: "decision-ruled", decision: D(2), ruling: "1", settled: { how: "option", option: 1 }, direction }]);
    const [words] = await putOf(claude, { decision: "D2", again: true });
    expect(words).toContain("Round 2: its ruling is undone.");
  }, LIMIT);
  test("one that holds no work is put again as one that holds none, also while an agent is at work", async () => {
    const where = runToApprove();
    keepAgent(where, SESSION, { name: "digger", type: "bionic:implementor", run: RUN, task: "T1" });
    await using claude = session(where);
    expect([(await putOf(claude, ofYesOrNo()))[1], (await putOf(claude, { decision: "D2", again: true }))[1]]).toEqual([false, false]);
    expect(inRun(where, "decision-put").map((one) => one.whole?.holds)).toEqual([[], []]);
  }, LIMIT);
  test("one that was never put, or whose words the record does not hold, is not put again", async () => {
    const where = runToApprove([{ kind: "decision-put", decision: D(4), question: "Old", options: ["a", "b"], recommended: null, whole: null }]);
    await using claude = session(where);
    expect(await putOf(claude, { decision: "D9", again: true })).toEqual(not(ruled("decision-was-put", { decision: "D9" })));
    expect(await putOf(claude, { decision: "D4", again: true })).toEqual(not(message("decision-cannot-be-put-again", { decision: "D4" })));
  }, LIMIT);

  test("words the frame cannot hold are refused, each with what is wrong, and nothing is recorded", () => expectRefused(runToApprove(), [
    [between({ title: "How *is* it lined" }), ruled("words-of-a-decision-fit-its-frame", { decision: "D2", part: "title", at: 0, option: 0, why: "mark", has: 17, atMost: 160 })],
    [without("principle"), ruled("decision-has-its-principle", { decision: "D2" })],
    [between({ options: [{ text: "Line it", patch: false, values: ["1", "2"] }] }), ruled("decision-has-two-options", { decision: "D2", options: 1 })],
    [between({ measures: ["Cost"], options: [{ text: "a", patch: false, values: ["1"] }, { text: "b", patch: false, values: ["2"] }] }), ruled("decision-has-two-to-four-measures", { decision: "D2", measures: 1 })],
    [between({ options: [{ text: "a", patch: false, values: ["1", "2"] }, { text: "b", patch: false, values: ["2"] }] }), ruled("option-answers-each-measure", { decision: "D2", option: 2, values: 1, measures: ["Cost", "Life"] })],
    [between({ changed: "the price rose" }), ruled("decision-says-what-changed", { decision: "D2", round: 1 })],
    [between({ facts: ["a", "b", "c", "d"] }), ruled("decision-rests-on-three-facts-at-most", { decision: "D2", facts: 4 })],
    [between({ options: [{ text: "a", patch: true, values: ["1", "2"] }, { text: "b", patch: false, values: ["2", "3"] }] }), ruled("clean-design-comes-first", { decision: "D2" })],
    [between({ recommends: 3 }), ruled("recommendation-is-one-of-the-answers", { decision: "D2", recommends: 3, options: 2 })],
    [between({ holds: ["T1", "T7"] }), ruled("decision-holds-tasks-of-the-plan", { decision: "D2", unknown: ["T7"] })],
    [between({ decision: "D07" }), ruled("decision-has-a-number", { given: "D07" })],
  ]), LIMIT);
  test("the project says how long a line of the frame may be, and a configuration nobody can read is not taken for an empty one", async () => {
    const where = runToApprove();
    put(configurationAt(where), "decision-line: 20\n");
    await expectRefused(where, [[between({ facts: ["none"] }), ruled("words-of-a-decision-fit-its-frame", { decision: "D2", part: "title", at: 0, option: 0, why: "too-long", has: 21, atMost: 20 })]]);
    chmodSync(configurationAt(where), 0o000);
    await expectRefused(where, [[between(), message("configuration-not-read", { file: ".bionic/config.yaml" })]]);
  }, LIMIT);
  test("while an agent is at work on what waits for a decision, that is told with it", async () => {
    const where = runToApprove();
    keepAgent(where, SESSION, { name: "digger", type: "bionic:implementor", run: RUN, task: "T1" });
    await using claude = session(where);
    expect((await putOf(claude, between()))[0]).toContain("An agent is at work on what waits: T1.");
  }, LIMIT);
  test("a question the principal sent back is not put again in the same words, under whatever number", async () => {
    const where = runToApprove();
    { await using claude = session(where); await putOf(claude, between()); }
    const direction = { how: "permission-prompt", call: idOf("tool-call", "c9") } as const;
    keepInRun(where, at(3), [{ kind: "decision-ruled", decision: D(2), ruling: "ask it otherwise", settled: { how: "rejected", words: "ask it otherwise" }, direction }]);
    await expectRefused(where, [[between({ title: "how is the  pond lined" }), ruled("rejected-question-comes-in-new-words", { as: "D2" })]]);
  }, LIMIT);

  test("an answer grants only what may be granted, and what the principal was shown of it", async () => {
    const where = runToApprove([], { head: ["live-spend: 10"] });
    const granting = (...grants: readonly Arguments[]): Arguments => between({ grants: grants.map((one) => ({ answer: 1, ...one })) });
    await expectRefused(where, [
      [granting({ what: "approval", approval: "plan", words: "it" }), ruled("grant-is-of-what-is-waited-for", { decision: "D2", approval: "plan", why: "by-itself" })],
      [granting({ what: "approval", approval: "party", words: "it" }), ruled("grant-is-of-what-is-waited-for", { decision: "D2", approval: "party", why: "not-waited-for" })],
      [granting({ what: "plan" }), ruled("granted-plan-change-was-shown", { decision: "D2" })],
      [granting({ what: "release-over-finding" }), ruled("release-over-has-bad-results-to-show", { decision: "D2", why: "missing", head: headOf(where), missing: ["full-test-run", "evidence", "adversarial", "structure"] })],
      [granting({ what: "allowance", allowance: "code", to: 40 }), ruled("raise-goes-above-the-limit", { allowance: "code", now: 50, to: 40 })],
      [granting({ what: "finding", finding: "record/r.md#AC-1.1", resolution: "defer" }), message("grant-names-no-cause", { finding: "record/r.md#AC-1.1" })],
    ]);
  }, LIMIT);
  test("an answer adopts the change to the plan that was put as an amendment, and the record keeps which", async () => {
    const where = runToApprove();
    await using claude = session(where);
    const given = between({ grants: [{ what: "plan", answer: 1 }] });
    await answer(claude, "approval_request", { name: "plan" });
    // The plan itself was put, which is no change of it.
    expect(offered(await putOf(claude, given)).answer).toEqual(not(ruled("granted-plan-change-was-shown", { decision: "D2" })));
    await call(claude, "approval_record", { name: "plan" });
    put(planAt(where), planText(headOf(where)).replace("| 30 |", "| 45 |"));
    expect((await answer(claude, "approval_request", { name: "plan", amend: true, why: "it is deeper" }))[1]).toBe(false);
    const [words, failed] = await putOf(claude, given);
    expect([failed, words.includes("- A yes also grants: the change to the plan\n"), words.includes("- A yes also grants: nothing\n")]).toEqual([false, true, true]);
    expect(inRun(where, "decision-put")[0]?.whole?.grants).toEqual([{ what: "plan", answer: 1, shown: digestAt(planAt(where)) }]);
    put(planAt(where), planText(headOf(where)).replace("| 30 |", "| 60 |"));
    expect(await putOf(claude, given)).toEqual(not(ruled("granted-plan-change-was-shown", { decision: "D3" })));
    // Put again it has every other word, and no grant of a change the principal was not shown.
    const [again] = await putOf(claude, { decision: "D2", again: true });
    expect([again.includes("Round 2: "), again.includes("A yes also grants")]).toEqual([true, false]);
    expect(inRun(where, "decision-put").map((one) => one.whole?.grants.length)).toEqual([1, 0]);
  }, LIMIT);

  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "decision_put", ofYesOrNo()), LIMIT);
  testRunsThatCannotGoOn({
    tool: "decision_put", given: ofYesOrNo(), standing: [], added: (where) => entriesIn(where, PAYMENTS, "decision-put"), isSaid: (fault) => message("decision-not-put", { decision: "D1", fault }),
  });
});
