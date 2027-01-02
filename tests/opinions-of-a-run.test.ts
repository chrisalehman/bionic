// A second opinion on a text of a run: asked once about a text, kept in the run's record with what it came to, and gone by from there.
import "./preload.ts";
import { expect, test } from "bun:test";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import type { AskForOpinion, OpinionQuestion } from "../payload/ts/domain/steps/opinions.ts";
import { noAsker, secondOpinionOn, type TextToAskAbout } from "../payload/ts/operations/opinions.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { runEntriesOf } from "./support/run-on-disk.ts";

const RUN = "wave-1";
const [FIRST, SECOND] = [digestOf("dig here"), digestOf("dig there")];
const DECIDED = { of: "call", decided: "dig here", cause: "the rock", belongs: "the plan" } as const;

function begun(): World {
  const one = world();
  keepRun(one, RUN, { at: at(0), entries: [directedBy(SESSION)] });
  return one;
}
/** An asker that answers so, and what it was asked. */
function asker(result: "agrees" | "objects" | "no-answer", reason: string): { readonly ask: AskForOpinion; readonly asked: OpinionQuestion[] } {
  const asked: OpinionQuestion[] = [];
  return { asked, ask: (question) => { asked.push(question); return Promise.resolve({ result, reason, stands: null }); } };
}
/** What comes of a text, each time from what the run's record holds at that moment. */
async function on(one: World, call: string, ask: AskForOpinion, more: Partial<TextToAskAbout> = {}) {
  const [store, run] = [await storeOf(one), idOf("run", RUN)];
  const state = await runOf(run, store);
  if (state === null) throw new Error("no run was begun");
  const called = { store, clock, over: new AbortController().signal, call: idOf("tool-call", call), caller: { session: idOf("session", SESSION), agent: null, run } };
  return secondOpinionOn({ of: "call", documents: [FIRST], whole: false, keep: null, isKept: () => false, question: () => Promise.resolve(DECIDED), ...more }, state, called, ask);
}
const opinionsIn = (one: World) => runEntriesOf(one).filter(({ kind }) => kind.startsWith("opinion-"));

test("a text is asked about once, and what came of it is kept and gone by", async () => {
  const one = begun();
  const { ask, asked } = asker("agrees", "the ground is soft");
  const first = await on(one, "toolu_1", ask);
  const stands = { opinion: "toolu_1", documents: [FIRST], result: "agrees", reason: "the ground is soft", stands: null, keptBecause: null };
  expect<unknown>(first).toEqual({ ok: true, value: { stands, says: [] } });
  expect(asked).toEqual([DECIDED]);
  expect<unknown>(opinionsIn(one)).toEqual([
    { kind: "opinion-asked", opinion: "toolu_1", question: "call", documents: [FIRST] },
    { kind: "opinion-given", opinion: "toolu_1", result: "agrees", reason: "the ground is soft", stands: null, file: null },
  ]);
  expect<unknown>(await on(one, "toolu_2", ask)).toEqual(first);
  expect([asked.length, opinionsIn(one).length]).toEqual([1, 2]);
  await on(one, "toolu_3", ask, { documents: [SECOND] });
  expect(asked.length).toBe(2);
});

test("an objection holds the text up at each call until it is kept over with a reason, and nobody is asked again meanwhile", async () => {
  const one = begun();
  const { ask, asked } = asker("objects", "dig by the brook");
  const held = { rule: "objection-is-answered-before-a-call", says: "refuse", facts: { of: "call", reason: "dig by the brook" } };
  for (const call of ["toolu_1", "toolu_2"]) expect<unknown>(await on(one, call, ask)).toMatchObject({ ok: true, value: { says: [held] } });
  const kept = await on(one, "toolu_3", ask, { keep: "the brook floods" });
  expect<unknown>(kept).toMatchObject({ ok: true, value: { stands: { result: "objects", keptBecause: "the brook floods" }, says: [] } });
  expect<unknown>(opinionsIn(one).at(-1)).toEqual({ kind: "opinion-kept", opinion: "toolu_1", reason: "the brook floods" });
  expect<unknown>(await on(one, "toolu_4", ask)).toEqual(kept);
  expect(asked.length).toBe(1);
});

test("a reason to keep a text is taken only over an objection to that text, and nobody is asked for it", async () => {
  const one = begun();
  const { ask, asked } = asker("agrees", "soft");
  const refused = { ok: true, value: { says: [{ rule: "only-an-objection-is-kept-over", says: "refuse", facts: { of: "call" } }] } };
  expect<unknown>(await on(one, "toolu_1", ask, { keep: "it is mine" })).toMatchObject(refused);
  expect([asked.length, opinionsIn(one)]).toEqual([0, []]);
  await on(one, "toolu_2", ask);
  expect<unknown>(await on(one, "toolu_3", ask, { keep: "it is mine" })).toMatchObject(refused);
  expect(opinionsIn(one).map(({ kind }) => kind)).toEqual(["opinion-asked", "opinion-given"]);
});

test("where nobody is there to ask, the work goes on, the agent is told why, and the next call asks again", async () => {
  const one = begun();
  const told = await on(one, "toolu_1", noAsker);
  expect<unknown>(told).toMatchObject({ ok: true, value: { stands: { result: "no-answer" }, says: [{ rule: "no-opinion-was-given", says: "tell", facts: { of: "call" } }] } });
  const { ask, asked } = asker("agrees", "soft");
  expect<unknown>(await on(one, "toolu_2", ask)).toMatchObject({ ok: true, value: { stands: { opinion: "toolu_2", result: "agrees" }, says: [] } });
  expect(asked.length).toBe(1);
});

test("an opinion that could not be kept is a fault and no answer, and nobody is asked where the asking could not be", async () => {
  const one = begun();
  const { ask, asked } = asker("agrees", "soft");
  const store = await storeOf(one);
  const run = await runOf(idOf("run", RUN), store);
  if (run === null) throw new Error("no run was begun");
  const text = { of: "call", documents: [FIRST], whole: false, keep: null, isKept: () => false, question: () => Promise.resolve(DECIDED) } as const;
  const over = AbortSignal.abort();
  const called = { store, clock, over, call: idOf("tool-call", "toolu_1"), caller: { session: idOf("session", SESSION), agent: null, run: run.run } };
  expect<unknown>(await secondOpinionOn(text, run, called, ask)).toEqual({ ok: false, error: "no longer wanted" });
  expect(asked).toEqual([]);
});
