// Which agents an instruction of the run binds: each task of an instruction beside each task of an agent, with none for either.
import "../../preload.ts";
import { expect, test } from "bun:test";
import { bindsTask } from "../../../payload/ts/domain/agents/instructions.ts";
import { idOf } from "../../formats/samples.ts";

test("an instruction for no task binds every agent, one for a task that task's agent, and no agent that has no task or another", () => {
  const [one, two] = [idOf("task", "T1"), idOf("task", "T2")];
  const binds = (task: typeof one | null): readonly boolean[] => [one, two, null].map((of) => bindsTask({ task }, of));
  expect({ none: binds(null), one: binds(one), two: binds(two) }).toEqual({ none: [true, true, true], one: [true, false, false], two: [false, true, false] });
});
