// The handler of the removal tool.
import { runRemoval, type WantedRemoval } from "../operations/tools/removal.ts";
import { readEnvironment } from "../system/environment.ts";
import type { HandlersIn } from "./handler.ts";
import type { GivenTo } from "./table.ts";

/** What a call of the removal asks for. */
export const removalWantedOf = (given: GivenTo["setup_remove"]): WantedRemoval => ("item" in given ? { is: "item", item: given.item } : { is: "all" in given ? "all" : "list" });

export const removal = {
  setup_remove: ({ given, ...called }) => runRemoval(removalWantedOf(given), { ...called, environment: readEnvironment() }),
} as const satisfies HandlersIn<"setup">;
