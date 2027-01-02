// What an open question waits on: the principal, something the run's record will hold, or nothing any more.
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { GivenApproval, OpenQuestion, PutDecision, TaskState } from "../run/types.ts";
import type { QuestionWait } from "./types.ts";

type Kind = RunEntry["entry"]["kind"];

/** What a question is about, with what the run's record holds of it. */
export type QuestionAbout =
  /** Something the run hands on, which the principal sees with the release. */
  | { readonly about: "carried-forward" }
  | { readonly about: "delivery" }
  /** `isWaitedFor`: an open task waits for the principal's own answer to it. */
  | { readonly about: "decision"; readonly ruled: PutDecision["ruled"]; readonly isWaitedFor: boolean }
  /** `given`: an early one only where it counts now. `tasks`: how each task stands that waits for the approval. */
  | { readonly about: "approval"; readonly given: GivenApproval | null; readonly tasks: readonly TaskState["is"][] }
  /** That a task needs more than a limit leaves it. */
  | { readonly about: "limit"; readonly task: TaskState["is"] }
  /** Whether every question of the reviews is inside its passes again, or waived. */
  | { readonly about: "review-passes"; readonly areInside: boolean }
  /** What settled the cause. Null where nothing did. */
  | { readonly about: "cause"; readonly settledBy: Extract<Kind, "cause-resolved" | "cause-linked" | "task-started" | "waiver-given"> | null; readonly isDeferred: boolean }
  /** What is under way that may make the waiver needless. Null where nothing is. */
  | { readonly about: "waiver"; readonly isDeclined: boolean; readonly underWay: Kind | null }
  /** The merge waits for each waiver that is open. */
  | { readonly about: "held-merge"; readonly waivers: readonly QuestionWait[] }
  | { readonly about: "anything-else" };

/** Whether nobody works on a task any more, nor will. */
export const isOver = (is: TaskState["is"]): is is "landed" | "dropped" => is === "landed" || is === "dropped";

/** What the question waits on. Anything nobody knows better of waits for the principal. */
export function whatItWaitsOn(question: OpenQuestion, on: QuestionAbout): QuestionWait {
  const principal: QuestionWait = { question, waitsOn: "principal" };
  const entry = (kind: Kind): QuestionWait => ({ question, waitsOn: "entry", kind });
  const settled = (settledBy: Kind): QuestionWait => ({ question, waitsOn: "nothing", settledBy });
  /** The tasks that asked are all over, so nobody waits for the answer. */
  const over = (tasks: readonly TaskState["is"][]): QuestionWait => {
    const last = tasks.every(isOver) ? tasks.at(-1) : undefined;
    return last === undefined ? principal : settled(last === "landed" ? "landed" : "task-dropped");
  };
  switch (on.about) {
    case "carried-forward": return entry("approval-given");
    case "delivery": return entry("run-closed");
    // A ruling of the orchestrator's own does not give what a task waits to have from the principal.
    case "decision": return on.ruled === null || (on.ruled.direction === null && on.isWaitedFor) ? principal : settled("decision-ruled");
    // An approval given before the question was asked answered an earlier one. An early one is a yes to what is asked after it too.
    case "approval": return on.given !== null && (on.given.early || on.given.at > question.at) ? settled("approval-given") : over(on.tasks);
    case "limit": return over([on.task]);
    case "review-passes": return on.areInside ? settled("review-recorded") : principal;
    case "cause": return on.isDeferred ? entry("approval-given") : on.settledBy === null ? principal : settled(on.settledBy);
    case "waiver": return on.isDeclined ? entry("review-recorded") : on.underWay === null ? principal : entry(on.underWay);
    case "held-merge": {
      const [first] = on.waivers;
      return first !== undefined && on.waivers.every(({ waitsOn }) => waitsOn === "entry") ? { ...first, question } : principal;
    }
    case "anything-else": return principal;
  }
}
