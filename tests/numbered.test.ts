// The number of a thing of a run, such as an instruction: no number ever means two, whoever gives the next one at the same moment.
import "./preload.ts";
import { expect, test } from "bun:test";
import { writeFileSync } from "node:fs";
import type { ToolCallId } from "../payload/ts/core/ids.ts";
import { numberAfter } from "../payload/ts/core/numbers.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import type { Called } from "../payload/ts/operations/caller.ts";
import { addNumbered, giveInstruction } from "../payload/ts/operations/numbered.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { clock } from "../payload/ts/system/clock.ts";
import type { Store } from "../payload/ts/system/store.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

const RUN = idOf("run", "payments");
type Entry = RunEntry["entry"];
const given = (number: string, words: string): Entry => ({ kind: "instruction-given", instruction: idOf("instruction", number), words, task: null, agent: null, direction: null, own: null });
const ended = (number: string): Entry => ({ kind: "instruction-ended", instruction: idOf("instruction", number), how: "withdrawn", home: null, direction: null });
const calledAs = (call: string, session: string, store: Store): Pick<Called, "clock" | "store" | "over" | "call" | "caller"> => ({
  clock, store, over: new AbortController().signal, call: idOf("tool-call", call) satisfies ToolCallId, caller: { session: idOf("session", session), agent: null, run: RUN },
});
function holding(...entries: readonly Entry[]): World {
  const where = world();
  keepRun(where, RUN, { at: at(0), entries: [directedBy("s-1"), ...entries] });
  return where;
}
const give = (words: string, by: ReturnType<typeof calledAs>) => giveInstruction({ words, task: null, agent: null, direction: null, own: null }, RUN, by);

test("an instruction has the number after the highest one the run ever gave, one taken back among them, and its entry holds the call that gave it", async () => {
  for (const [before, number] of [[[], "I1"], [[given("I1", "a"), given("I2", "b"), ended("I2")], "I3"], [[given("r1", "a ruling"), given("I9", "b"), given("I10", "c"), given("I2", "d")], "I11"]] as const) {
    const where = holding(...before);
    const store = await storeOf(where);
    expect(await give("keep it", calledAs("toolu_1", "s-1", store))).toEqual({ ok: true, value: idOf("instruction", number) });
    expect((await runOf(RUN, store))?.instructions.at(-1)).toMatchObject({ instruction: number, words: "keep it", direction: null });
  }
});

test("of two that are given at once each has a number of its own, and both bind in the words they were given in", async () => {
  const where = holding(given("I1", "the first"));
  const store = await storeOf(where);
  const many = Array.from({ length: 12 }, (_, i) => `do ${String(i)}`);
  const numbers = await Promise.all(many.map((words, i) => give(words, calledAs(`toolu_${String(i)}`, `s-${String(i % 2)}`, store))));
  const names = numbers.map((one) => (one.ok ? String(one.value) : one.error));
  expect(new Set(names).size).toBe(12);
  const run = await runOf(RUN, store);
  expect(new Map(run?.instructions.slice(1).map(({ instruction, words }) => [words, String(instruction)]))).toEqual(new Map(many.map((words, i) => [words, names[i] ?? ""])));
  // They met: a number was given twice and the second of the two went on to another. With none that met, this would show nothing.
  expect(run?.notCounted.length).toBeGreaterThan(0);
  expect(run?.notCounted.every(({ why }) => why === "stands-already")).toBe(true);
});

test("where the record cannot be read no number is given, for the highest one is not known, and nothing is added", async () => {
  const where = holding(given("I1", "a"));
  const record = keptAt(where, runRecord.place, { run: RUN });
  writeFileSync(record, "\n{}\n");
  const store = await storeOf(where);
  const none = await give("keep it", calledAs("toolu_1", "s-1", store));
  expect([none.ok, !none.ok && none.error.includes("is damaged at line")]).toEqual([false, true]);
  expect(await Bun.file(record).text()).toBe("\n{}\n");
});

test("a name that is given away outside the run's record is given to nothing else", async () => {
  const where = holding({ kind: "decision-put", decision: idOf("decision", "D2"), question: "Which?", options: ["a", "b"], recommended: null, whole: null });
  const store = await storeOf(where);
  const put = (elsewhere: readonly string[]) => addNumbered({
    kind: "decision", letter: "D", next: (used) => numberAfter("D", used), named: (entry) => (entry.kind === "decision-put" ? entry.decision : null), elsewhere: elsewhere.map((name) => idOf("decision", name)),
    entry: (decision) => ({ kind: "decision-put", decision, question: "And?", options: ["a", "b"], recommended: null, whole: null }),
  }, RUN, calledAs(`toolu_${String(elsewhere.length)}`, "s-1", store));
  expect([await put([]), await put(["D7"])]).toEqual([{ ok: true, value: idOf("decision", "D3") }, { ok: true, value: idOf("decision", "D8") }]);
});
