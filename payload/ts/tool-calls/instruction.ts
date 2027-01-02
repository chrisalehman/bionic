// The handlers of instruction's tools.
import { give, list, settle, withdraw } from "../operations/tools/instruction.ts";
import type { HandlersIn } from "./handler.ts";
import type { GivenTo } from "./table.ts";

/** Where an instruction lives on, as the arguments say it. */
function homeIn(given: GivenTo["instruction_settle"]): Parameters<typeof settle>[1] {
  switch (given.home) {
    case "task": return { is: given.home, task: given.ref };
    case "requirement": return { is: given.home, requirement: given.ref };
    case "carried": return { is: given.home, path: given.ref };
    case "file": return { is: given.home };
  }
}

export const instruction = {
  instruction_add: ({ given: { text }, ...called }) => give(text, called),
  instruction_withdraw: ({ given: { instruction: which }, ...called }) => withdraw(which, called),
  instruction_settle: ({ given, ...called }) => settle(given.instruction, homeIn(given), called),
  instruction_list: ({ given, ...called }) => list("all" in given ? "all" : "unsettled" in given ? "unsettled" : "standing", called),
} as const satisfies HandlersIn<"instruction">;
