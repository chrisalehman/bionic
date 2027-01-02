// What the tools on instructions say, beside what a rule says.
import type { Wordings } from "../wording.ts";

type Home = "task" | "requirement" | "carried" | "file";
export type Facts = {
  readonly "instruction-was-given": { readonly instruction: string; readonly byPrincipal: boolean };
  readonly "instruction-was-withdrawn": { readonly instruction: string };
  /** Where it lives on, and `at` which task, requirement or path. That is empty for the project's own file of instructions. */
  readonly "instruction-was-settled": { readonly instruction: string; readonly home: Home; readonly at: string };
  /** The instruction is empty where a new one was to be given. */
  readonly "instruction-not-recorded": { readonly what: "given" | "withdrawn" | "settled"; readonly instruction: string; readonly fault: string };

  readonly "no-instructions": { readonly run: string; readonly which: "standing" | "unsettled" | "all" };
  /** `to` which agents, and `of` which task or which agent. That is empty for every agent. `not-kept`: it is settled, and nobody kept where. */
  readonly "instruction-of-run": {
    readonly instruction: string; readonly words: string; readonly byPrincipal: boolean; readonly to: "every-agent" | "task" | "agent"; readonly of: string;
    readonly home: Home | "none" | "not-kept"; readonly at: string; readonly withdrawn: boolean;
  };
};

const LIVES_ON: { readonly [Is in Home]: (at: string) => string } = {
  "task": (at) => `the task ${at}`, "requirement": (at) => `the requirement ${at}`, "carried": (at) => `the file ${at}`, "file": () => "the project's own file of instructions",
};
const NONE: { readonly [Which in Facts["no-instructions"]["which"]]: string } = {
  "standing": "no instruction stands", "unsettled": "no instruction waits for a home", "all": "no instruction was given",
};
export const TO: { readonly [To in Facts["instruction-of-run"]["to"]]: (of: string) => string } = { "every-agent": () => "every agent", "task": (of) => `every agent of ${of}`, "agent": (of) => `the agent ${of}` };
function stands({ to, home, at, withdrawn }: Facts["instruction-of-run"]): string {
  if (withdrawn) return "It was withdrawn and binds nobody.";
  if (home === "none") return to === "agent" ? "It needs no home, for it ends with the work of that agent." : "It has no home yet.";
  return home === "not-kept" ? "It is settled. Where it lives on was not kept." : `It lives on in ${LIVES_ON[home](at)}.`;
}

export const wordings: Wordings<Facts> = {
  "instruction-was-given": ({ instruction, byPrincipal }) =>
    `bionic: ${instruction} is recorded as ${byPrincipal ? "the principal's" : "the orchestrator's"} instruction. An agent at work is told it with its next tool call, and every agent started from here on at its start. The run is not closed before the instruction has a home or is withdrawn.`,
  "instruction-was-withdrawn": ({ instruction }) => `bionic: ${instruction} is withdrawn, and no agent is told it from here on. Given again it is a new instruction, with a number of its own.`,
  "instruction-was-settled": ({ instruction, home, at }) => `bionic: ${instruction} is settled and lives on in ${LIVES_ON[home](at)}. It binds every agent of this run as before.`,
  "instruction-not-recorded": ({ what, instruction, fault }) => `bionic: it could not be made sure that ${instruction === "" ? "the instruction" : instruction} was ${what}: ${fault}. List the instructions before you try again.`,

  "no-instructions": ({ run, which }) => `bionic: on the run ${run} ${NONE[which]}.`,
  "instruction-of-run": (one) => `${one.instruction}, given by ${one.byPrincipal ? "the principal" : "the orchestrator"} to ${TO[one.to](one.of)}: ${one.words}\n${stands(one)}`,
};
