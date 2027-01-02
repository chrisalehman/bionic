// Which agents an instruction of the run binds: each task of an instruction beside each task of an agent, with none for either, and an
// instruction for one agent beside that agent and another. Then which of them has to live on after the run, and which message to an agent is one.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { binds, boundBy, isAnInstruction, needsAHome, type MessageToWrite } from "../../../payload/ts/domain/agents/instructions.ts";
import { idOf } from "../../formats/samples.ts";
import { at } from "../../support/rule-cases.ts";

const [one, two] = [idOf("task", "T1"), idOf("task", "T2")];
const [ada, bob] = [idOf("agent", "a-ada"), idOf("agent", "a-bob")];

test("an instruction for no task binds every agent, one for a task that task's agent, and no agent that has no task or another", () => {
  const all = (task: typeof one | null): readonly boolean[] => [one, two, null].map((of) => binds({ task, agent: null }, { task: of, agent: ada }));
  expect({ none: all(null), one: all(one), two: all(two) }).toEqual({ none: [true, true, true], one: [true, false, false], two: [false, true, false] });
});
test("an instruction for one agent binds that one, whatever its task is, and no other, also none of the same task", () => {
  const all = (task: typeof one | null): readonly boolean[] => [{ agent: ada, task: null }, { agent: ada, task: one }, { agent: bob, task: null }, { agent: bob, task: one }].map((of) => binds({ task, agent: ada }, of));
  expect({ none: all(null), one: all(one) }).toEqual({ none: [true, true, false, false], one: [true, true, false, false] });
});

test("whom an instruction is for is said by the agent first, and then by the task", () => {
  const all = [[null, null], [one, null], [null, ada], [one, ada]] as const;
  expect(all.map(([task, agent]) => boundBy({ task, agent }))).toEqual([{ to: "every-agent", of: "" }, { to: "task", of: "T1" }, { to: "agent", of: "a-ada" }, { to: "agent", of: "a-ada" }]);
});

test("an instruction that stands for more than one agent needs a home until it is settled, and one for a single agent, as a message or a ruling is, needs none", () => {
  const settled = { at: at(1), instruction: idOf("instruction", "I1"), how: "settled", home: null, direction: null } as const;
  expect([needsAHome({ agent: null, settled: null }), needsAHome({ agent: null, settled })]).toEqual([true, false]);
  expect([needsAHome({ agent: ada, settled: null }), needsAHome({ agent: ada, settled })]).toEqual([false, false]);
});
test("a message of the orchestrator's to an agent that may write and is at its task is an instruction, once the plan is approved, and no other is", () => {
  const DIG: MessageToWrite = { from: null, isText: true, words: "Dig on.", role: "bionic:implementor", isOpen: true, hasLanded: false, isApproved: true };
  const others: readonly Partial<MessageToWrite>[] = [{ from: bob }, { isText: false }, { words: "" }, { words: " \n\t" }, { words: "\u00a0\u3000" }, { role: "bionic:critic" }, { role: "Explore" }, { isOpen: false }, { hasLanded: true }, { isApproved: false }];
  expect([isAnInstruction(DIG), ...["general-purpose", null].map((role) => isAnInstruction({ ...DIG, role }))]).toEqual([true, true, true]);
  expect(others.map((other) => isAnInstruction({ ...DIG, ...other }))).toEqual(others.map(() => false));
});
