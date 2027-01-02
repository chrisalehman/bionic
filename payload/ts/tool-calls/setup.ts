// The handlers of setup's tools.
import { dependency, doctor, listItems, runningVersion, runSetup, type Wanted } from "../operations/tools/setup.ts";
import { readEnvironment } from "../system/environment.ts";
import type { HandlersIn } from "./handler.ts";
import type { GivenTo } from "./table.ts";

/** What a call of setup asks for. Null where it asks for no item and the tool only lists. */
export const wantedOf = (given: GivenTo["setup_run"]): Wanted | null =>
  ("item" in given ? { item: given.item, word: given.word ?? null } : "all" in given ? { item: null, word: null } : null);

export const setup = {
  setup_run: ({ given, ...called }) => runSetup(wantedOf(given), { ...called, environment: readEnvironment() }),
  setup_list: (called) => listItems(readEnvironment(), called),
  setup_doctor: ({ given: { updates }, ...called }) => doctor(updates === true, { ...called, environment: readEnvironment() }),
  setup_dependency: ({ given: { name, install }, ...called }) => dependency({ name, install: install === true }, { ...called, environment: readEnvironment() }),
  setup_version: async () => {
    const found = runningVersion(readEnvironment());
    if (!found.ok) return { did: false, says: [{ message: "setup-version-no-folder", facts: { name: found.error.name } }] };
    return { did: true, says: [{ message: "setup-version", facts: found.value }] };
  },
} as const satisfies HandlersIn<"setup">;
