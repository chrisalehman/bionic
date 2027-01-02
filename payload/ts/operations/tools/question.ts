// What the tools on the open questions of a run do. A question is closed by hand only where its cause is gone: an answer of the
// principal's is recorded by the tool that takes it, which closes the question with it.
import { consult } from "../../core/consult.ts";
import { secondsBetween, wholeMinutes } from "../../core/time.ts";
import type { Held, HeldQuestion } from "../../domain/report/types.ts";
import type { RunState } from "../../domain/run/types.ts";
import { decisionIsRuledAndNotClosed, onlyAnOpenQuestionIsClosed } from "../../domain/steps/question-rules.ts";
import { addAndRead } from "../added.ts";
import { type Called, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { questionsNow } from "../questions.ts";
import { openRunOf, runAskedAbout } from "../runs.ts";

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
const did = (...says: readonly Said[]): ToolAnswer => ({ did: true, says });

// ---- those of a run

/** A run that is closed waits for nobody. What a question of an open one holds back is said by its plan, so without that the run is none to go by. */
export async function list(onlyThoseThatBlock: boolean, called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const open = found.value.run.closed === null ? await openRunOf(called) : null;
  if (open?.ok === false) return open.error;
  const { run } = found.value;
  const all = open === null ? [] : await questionsNow(open.value.run, called.caller.session, called.store);
  const chosen = onlyThoseThatBlock ? all.filter(({ blocks }) => blocks) : all;
  if (chosen.length === 0) return did({ message: "no-questions", facts: { run: run.run, others: all.length } });
  return did(...chosen.map((one) => told(one, called)));
}
function told({ wait, holds }: HeldQuestion, { clock }: Called): Said {
  const { question: { question, words, at } } = wait;
  const waits = wait.waitsOn === "principal" ? { waitsOn: "principal", entry: "" } as const
    : { waitsOn: wait.waitsOn, entry: wait.waitsOn === "entry" ? wait.kind : wait.settledBy } as const;
  return { message: "question-of-run", facts: { question, words, minutes: wholeMinutes(Math.max(0, secondsBetween(at, clock.now()))), ...waits, ...heldBack(holds) } };
}
function heldBack(holds: Held): { readonly step: number; readonly change: string; readonly tasks: readonly string[]; readonly ends: readonly string[] } {
  const nothing = { step: 0, change: "", tasks: [], ends: [] };
  switch (holds.is) {
    case "nothing": return nothing;
    case "step": return { ...nothing, step: holds.step };
    case "change": return { ...nothing, change: holds.to };
    case "work": return { ...nothing, tasks: holds.tasks, ends: holds.ends };
  }
}

// ---- one is closed

const TO_CLOSE = [decisionIsRuledAndNotClosed, onlyAnOpenQuestionIsClosed] as const;
export async function close(given: string, why: string, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const named = ({ questions }: RunState): RunState["questions"][number] | undefined => questions.find(({ question }) => question === given);
  const refusedIn = (run: RunState): readonly Said[] => {
    const about = named(run)?.about;
    return consult(TO_CLOSE, { given, open: run.questions.map(({ question }) => question), decision: about?.is === "decision" ? about.decision : null }, openedIn(TO_CLOSE, called), "never");
  };
  const { run } = own.value;
  const [refused, question] = [refusedIn(run), named(run)];
  if (refused.length > 0 || question === undefined) return not(...refused);
  const added = await addAndRead(run, { kind: "open-question-closed", question: question.question, how: "cause-gone", reason: why, direction: called.direction }, called);
  if (!added.ok) return not({ message: "question-not-recorded-closed", facts: { question: given, fault: added.error } });
  // Another call may have closed it since the run was read, and then the rule refuses this one by the run as it stands now.
  return added.value.counts ? did({ message: "question-was-closed", facts: { question: given, why } }) : not(...refusedIn(added.value.run));
}
