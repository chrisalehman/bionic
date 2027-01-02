// What an open question holds back until it is answered: the next step, a change to a document, or tasks of the plan.
import type { DecisionId, TaskId } from "../../core/ids.ts";
import type { TaskStart } from "../admission/types.ts";
import type { Plan, RunDocument } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import { APPROVED_AT } from "../steps/approvals.ts";
import type { QuestionWait } from "../steps/types.ts";
import type { Held, HeldQuestion } from "./types.ts";
import { stateOfTask } from "./work.ts";

/** What a question asks for, as far as what it holds turns on it. */
export type AskedFor =
  /** `changes`: the document was approved before, and this is asked for a change to it. */
  | { readonly is: "approval"; readonly of: string; readonly changes: RunDocument | null }
  /** `ends`: the release asks it too, or the merge waits for it. */
  | { readonly is: "ruling"; readonly of: DecisionId; readonly ends: readonly ("release" | "merge")[] }
  /** A waiver, a call on a finding, a criterion or the held merge itself: each keeps the work from being brought together. */
  | { readonly is: "way-to-the-merge" }
  | { readonly is: "word-on-a-task"; readonly task: TaskId }
  | { readonly is: "anything-else" };
export interface AskedQuestion {
  readonly wait: QuestionWait;
  readonly asksFor: AskedFor;
}
/** The plan and the run, with the tasks that did not start and what each waits for. */
export interface WaitingWork {
  readonly plan: Plan;
  readonly run: Pick<RunState, "tasks">;
  readonly next: readonly TaskStart[];
}

/** Those that wait for the approval of this name, and those a decision of that name was put to hold. */
const waitsForApproval = (next: readonly TaskStart[], name: string): readonly TaskId[] => next
  .filter(({ waits }) => waits.some((wait) => (wait.for === "dependency" && wait.dependency.on === "approval" && wait.dependency.name === name) || (wait.for === "decision" && wait.decision === name)))
  .map(({ task }) => task);

function heldBy(asksFor: AskedFor, { plan, run, next }: WaitingWork): Held {
  const work = (tasks: readonly TaskId[], ends: readonly ("release" | "merge")[] = []): Held => (tasks.length + ends.length === 0 ? { is: "nothing" } : { is: "work", tasks, ends });
  switch (asksFor.is) {
    case "approval": {
      if (asksFor.changes !== null) return { is: "change", to: asksFor.changes };
      const step = Object.entries(APPROVED_AT).find(([, name]) => name === asksFor.of)?.[0];
      return step === undefined ? work(waitsForApproval(next, asksFor.of)) : { is: "step", step: Number(step) + 1 };
    }
    case "ruling": return work(waitsForApproval(next, asksFor.of), asksFor.ends);
    case "way-to-the-merge": return work([...plan.tasks.values()].filter(({ id, kind }) => kind === "integrate" && !["landed", "dropped"].includes(stateOfTask(run, id).is)).map(({ id }) => id));
    case "word-on-a-task": return work([asksFor.task]);
    case "anything-else": return { is: "nothing" };
  }
}

/** Each open question with what it holds. One that waits for an entry of the record blocks nobody: the run goes on and settles it. */
export const heldQuestions = (questions: readonly AskedQuestion[], at: WaitingWork): readonly HeldQuestion[] => questions.map(({ wait, asksFor }) => {
  const holds = heldBy(asksFor, at);
  return { wait, holds, blocks: holds.is !== "nothing" && wait.waitsOn === "principal" };
});
