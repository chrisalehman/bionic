// Which agents an instruction of the run binds: each task of an instruction beside each task of an agent, with none for either, and an
// instruction for one agent beside that agent and another.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { binds } from "../../../payload/ts/domain/agents/instructions.ts";
import { idOf } from "../../formats/samples.ts";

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
