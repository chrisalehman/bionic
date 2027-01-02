// What the tools on open questions say, beside what a rule says.
import { counted } from "../../core/text/count.ts";
import { together } from "../../core/text/lists.ts";
import type { Held, HeldQuestion } from "../../domain/report/types.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  /** `others`: how many are open that hold nothing back, where only those that do were asked for. */
  readonly "no-questions": { readonly run: string; readonly others: number };
  /**
   * `minutes` since it was asked. `entry`: the kind of the entry it waits for or was settled by, and empty where it waits for the
   * principal. What it holds: the `step` that is not taken, or nought, the document whose `change` waits, or none, the `tasks` that do
   * not start and the `ends` of the run that wait.
   */
  readonly "question-of-run": {
    readonly question: string; readonly words: string; readonly minutes: number; readonly waitsOn: "principal" | "entry" | "nothing"; readonly entry: string;
    readonly step: number; readonly change: string; readonly tasks: readonly string[]; readonly ends: readonly string[];
  };
  /** The plan or the configuration, which say what a question waits for, could not be read. */
  readonly "questions-not-known": { readonly run: string; readonly fault: string };
  readonly "question-was-closed": { readonly question: string; readonly why: string };
  readonly "question-not-recorded-closed": { readonly question: string; readonly fault: string };
};

/** What a question waits for, and what it holds back. */
type Stand = Pick<Facts["question-of-run"], "waitsOn" | "entry" | "step" | "change" | "tasks" | "ends">;
export const standOf = ({ wait, holds }: Pick<HeldQuestion, "wait" | "holds">): Stand =>
  ({ waitsOn: wait.waitsOn, entry: wait.waitsOn === "principal" ? "" : wait.waitsOn === "entry" ? wait.kind : wait.settledBy, ...heldBack(holds) });
function heldBack(held: Held): Pick<Stand, "step" | "change" | "tasks" | "ends"> {
  const nothing = { step: 0, change: "", tasks: [], ends: [] };
  switch (held.is) {
    case "nothing": return nothing;
    case "step": return { ...nothing, step: held.step };
    case "change": return { ...nothing, change: held.to };
    case "work": return { ...nothing, tasks: held.tasks, ends: held.ends };
  }
}

/** What an entry of the run's record tells, for those a question can wait for or be settled by. Any other is told by its kind. */
const TELLS: ReadonlyMap<string, string> = new Map([
  ["approval-given", "an approval"], ["run-closed", "the close of the run"], ["decision-ruled", "the ruling on its decision"], ["landed", "the landing of its task"], ["task-dropped", "the drop of its task"],
  ["review-recorded", "a reading of the review"], ["cause-resolved", "the decision on its cause"], ["cause-linked", "a task that mends its cause"], ["waiver-given", "a waiver"],
  ["diagnosis-recorded", "the diagnosis of its review"], ["plan-changed", "a task in the plan that mends it"],
]);
function waits({ waitsOn, entry }: Stand): string {
  // What a question waits to have approved is always the release: it goes on to there, and the principal sees it then.
  const tells = waitsOn === "entry" && entry === "approval-given" ? "the approval of the release" : TELLS.get(entry) ?? `an entry of the kind ${entry}`;
  switch (waitsOn) {
    case "principal": return "It waits for the principal.";
    case "entry": return `It waits for ${tells}, and for no word of the principal's until then.`;
    case "nothing": return `It waits for nobody any more: ${tells} settled it.`;
  }
}
function holds({ step, change, tasks, ends }: Stand): string {
  if (step > 0) return `It holds back step ${String(step)}.`;
  if (change !== "") return `It holds back the change to the ${change}.`;
  const held = [...tasks, ...ends.map((end) => `the ${end}`)];
  return held.length === 0 ? "It holds nothing back." : `It holds back ${together(held)}.`;
}
/** In the same words wherever a question is told of. */
export const standSaid = (one: Stand): string => `${waits(one)} ${holds(one)}`;

export const wordings: Wordings<Facts> = {
  "no-questions": ({ run, others }) => (others === 0 ? `bionic: no question is open on the run ${run}.`
    : `bionic: no open question keeps the run ${run} from going on. ${counted(others, "question is", "questions are")} open all the same.`),
  "question-of-run": (one) => `${one.question}, asked ${counted(one.minutes, "minute")} ago: ${one.words}\n${standSaid(one)}`,
  "questions-not-known": ({ run, fault }) => `bionic: which questions of the run ${run} wait, and for whom, is not known: ${fault}. Mend that, then list them again.`,
  "question-was-closed": ({ question, why }) => `bionic: ${question} is closed without an answer. It is open again as soon as it is asked again. The reason kept with it: ${why}`,
  "question-not-recorded-closed": ({ question, fault }) => `bionic: it could not be made sure that ${question} was closed: ${fault}. List the questions before you try again.`,
};
