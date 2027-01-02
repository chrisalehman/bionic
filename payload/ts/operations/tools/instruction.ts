// What the tools on the instructions of a run do. An instruction is given to every agent, and stands until it is withdrawn or until it is
// said where it lives on after the run.
import { consult } from "../../core/consult.ts";
import { numberAfter } from "../../core/numbers.ts";
import { secondsBetween } from "../../core/time.ts";
import { directionHasWords, type EndingInstruction, instructionStands } from "../../domain/run/rules.ts";
import type { Instruction, InstructionTakenBack, RunState } from "../../domain/run/types.ts";
import { addAndRead } from "../added.ts";
import { type Called, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { giveInstruction } from "../numbered.ts";
import { openRunOf, runAskedAbout } from "../runs.ts";

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
const did = (...says: readonly Said[]): ToolAnswer => ({ did: true, says });

// ---- one is given

const TO_GIVE = [directionHasWords] as const;
/** It binds every agent of the run. It is the orchestrator's own where the principal was not asked. */
export async function give(text: string, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const refused = consult(TO_GIVE, { given: "instruction", words: text }, openedIn(TO_GIVE, called), "never");
  if (refused.length > 0) return not(...refused);
  const { direction } = called;
  const given = await giveInstruction({ words: text, task: null, agent: null, direction, own: null }, own.value.run.run, called);
  if (!given.ok) return not({ message: "instruction-not-recorded", facts: { what: "given", instruction: "", fault: given.error } });
  return did({ message: "instruction-was-given", facts: { instruction: given.value, byPrincipal: direction !== null } });
}

// ---- one is ended

const TO_END = [instructionStands] as const;
type Home = NonNullable<NonNullable<Instruction["settled"]>["home"]>;
type Ending = Pick<EndingInstruction, "instruction"> & ({ readonly how: "withdrawn"; readonly home: null } | { readonly how: "settled"; readonly home: Home });
/** A home as it is told: what it is, and which. */
function placeOf(home: Home): { readonly home: Home["is"]; readonly at: string } {
  return { home: home.is, at: home.is === "task" ? home.task : home.is === "requirement" ? home.requirement : home.is === "carried" ? home.path : "" };
}

async function end({ instruction, how, home }: Ending, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const refusedIn = ({ instructions: standing }: RunState): readonly Said[] => consult(TO_END, { instruction, how, standing }, openedIn(TO_END, called), "never");
  const refused = refusedIn(own.value.run);
  if (refused.length > 0) return not(...refused);
  const { direction } = called;
  const added = await addAndRead(own.value.run, { kind: "instruction-ended", instruction, how, home, direction }, called);
  if (!added.ok) return not({ message: "instruction-not-recorded", facts: { what: how, instruction, fault: added.error } });
  // Another call may have ended it since the run was read, and then the rule refuses this one by the run as it stands now.
  if (!added.value.counts) return not(...refusedIn(added.value.run));
  return did(how === "withdrawn" ? { message: "instruction-was-withdrawn", facts: { instruction } } : { message: "instruction-was-settled", facts: { instruction, ...placeOf(home) } });
}
export const withdraw = (instruction: Instruction["instruction"], called: Called): Promise<ToolAnswer> => end({ instruction, how: "withdrawn", home: null }, called);
export const settle = (instruction: Instruction["instruction"], home: Home, called: Called): Promise<ToolAnswer> => end({ instruction, how: "settled", home }, called);

// ---- those of a run

/** Which of them are asked for: those that stand, of those the ones with no home yet, or every one the run was ever given. */
export type Which = "standing" | "unsettled" | "all";
const isTakenBack = (one: Instruction | InstructionTakenBack): one is InstructionTakenBack => "withdrawn" in one;
/** In the order they were given in. Of those given in one second the number says it. */
function inOrder(a: Instruction, b: Instruction): number {
  const apart = secondsBetween(b.at, a.at);
  return apart === 0 ? numberAfter("I", [a.instruction]) - numberAfter("I", [b.instruction]) : apart;
}
function chosen({ instructions, instructionsTakenBack }: RunState, which: Which): readonly (Instruction | InstructionTakenBack)[] {
  if (which === "unsettled") return instructions.filter(({ settled }) => settled === null);
  return which === "standing" ? instructions : [...instructions, ...instructionsTakenBack].toSorted(inOrder);
}
export async function list(which: Which, called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const { run } = found.value;
  const all = chosen(run, which);
  if (all.length === 0) return did({ message: "no-instructions", facts: { run: run.run, which } });
  return did(...all.map(told));
}
function told(one: Instruction | InstructionTakenBack): Said {
  const { instruction, words, task, agent, direction, settled } = one;
  const to = task !== null ? { to: "task", of: task } as const : agent !== null ? { to: "agent", of: agent } as const : { to: "every-agent", of: "" } as const;
  const place = settled === null ? { home: "none", at: "" } as const : settled.home === null ? { home: "not-kept", at: "" } as const : placeOf(settled.home);
  return { message: "instruction-of-run", facts: { instruction, words, byPrincipal: direction !== null, ...to, ...place, withdrawn: isTakenBack(one) } };
}
