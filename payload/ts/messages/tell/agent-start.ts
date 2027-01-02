// What an agent is told at its start, beside what a rule says: the parts of the three texts that go out then.
import type { Page } from "../../domain/agents/at-start.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "agent-start-page": { readonly page: Page; readonly text: string };
  readonly "agent-start-page-to-read": { readonly path: string };
  readonly "agent-start-scratch": { readonly folder: string };
  /** The three lists go side by side: the number of each instruction, the one task it is for or "" where it is for every agent, and its words. */
  readonly "agent-start-instructions": { readonly numbers: readonly string[]; readonly tasks: readonly string[]; readonly words: readonly string[] };
  readonly "agent-start-instructions-to-read": {};
};

/** The line each page begins with, so that an agent that is asked for one of them knows that it has it. The common page names itself. */
const TITLES: { readonly [One in Page]: string } = {
  "survival": "", "severity": "bionic severity scale\n",
  "checks-build": "bionic checks: build\n", "checks-evidence": "bionic checks: evidence\n",
  "checks-adversarial": "bionic checks: adversarial\n", "checks-structure": "bionic checks: structure\n",
};

export const wordings: Wordings<Facts> = {
  "agent-start-page": ({ page, text }) => `${TITLES[page]}${text.trimEnd()}`,
  "agent-start-page-to-read": ({ path }) => `Read this file before anything else: ${path}`,
  "agent-start-scratch": ({ folder }) => `Your scratch directory is ${folder}/ — nothing outside it is yours to write as scratch.`,
  // The agent knows its task where the harness's report does not say it, so the condition is the agent's to judge.
  "agent-start-instructions": ({ numbers, tasks, words }) => {
    const condition = (task = ""): string => (task === "" ? "" : `only if your task is ${task}: `);
    return ["Standing instructions of this run; each binds you until it is withdrawn:", ...numbers.map((number, i) => `instruction: ${number} — ${condition(tasks[i])}${words[i] ?? ""}`)].join("\n");
  },
  "agent-start-instructions-to-read": () => "Standing instructions of this run bind you, and they are not written here: read them before anything else, with bionic's tool instruction_list.",
};
