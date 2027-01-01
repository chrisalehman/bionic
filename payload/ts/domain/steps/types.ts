// What a step asks before it is taken, and what the principal has approved and ruled.
import type { Id, TaskId } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { PlanHeader, Step } from "../plan/types.ts";
import type { EntryOf, GivenApproval, OpenQuestion, PutDecision } from "../run/types.ts";

/** What a step needs. What could not be told is not met. */
export interface StepCondition {
  readonly name: string;
  readonly step: Step;
  /** What waits for it: that the run goes on to this step, or each commit made while it stands there. */
  readonly before: "next-step" | "commit";
  readonly state: "met" | "not-met" | "not-known";
}

// ---- what the principal says

declare const found: unique symbol;
/** Every way an entry of the run's record lets the principal say something. */
type AnyDirection = Extract<RunEntry["entry"], { readonly direction: object }>["direction"];
/** How the principal said something. Only the function that finds their words makes one, so nothing is written under their name without it. */
export type PrincipalsDirection = AnyDirection & { readonly [found]: true };

/** What the principal typed, held against the replies that were waited for and the commands that may be typed. */
export type TypedReply =
  /** `answer` is the reply in its long form, which names what it answers. */
  | { readonly fits: "waiting-reply"; readonly reply: Id<"reply">; readonly said: string; readonly answer: string }
  /** It answers a question that was put and never stood whole in front of the principal, so it is not read. */
  | { readonly fits: "reply-not-shown"; readonly reply: Id<"reply">; readonly answer: string }
  | { readonly fits: "typed-command"; readonly said: string }
  | { readonly fits: "nothing" };

/** Whether something is approved. An approval is of the documents as they stood, so a change to one ends it. */
export type Approval =
  | { readonly is: "absent"; readonly of: string }
  | { readonly is: "standing"; readonly of: string; readonly given: GivenApproval }
  | { readonly is: "out-of-date"; readonly of: string; readonly given: GivenApproval; readonly changed: readonly Digest[] };

// ---- decisions

export interface DecisionOption {
  /** What the principal types to choose it. */
  readonly number: number;
  readonly text: string;
  readonly recommended: boolean;
}

/** A question with its options, which the principal rules. The options are the entry's, each with its number and whether it is the one recommended. */
export interface Decision extends Omit<PutDecision, "options" | "recommended"> {
  readonly options: readonly DecisionOption[];
}

/** What a fresh reading of a document or of a plan to mend something came to, asked for before the principal is. */
export interface SecondOpinion extends EntryOf<RunEntry, "opinion-asked"> {
  /** Null while it is awaited. */
  readonly given: GivenOpinion | null;
}
export interface GivenOpinion extends EntryOf<RunEntry, "opinion-given"> {
  /** There is no answer where the reading failed or what came back could not be read. */
  readonly result: "agrees" | "objects" | "no-answer";
}

/** What an open question waits on. The run's record may settle it with no word of the principal's. */
export type QuestionWait =
  | { readonly question: OpenQuestion; readonly waitsOn: "principal" }
  | { readonly question: OpenQuestion; readonly waitsOn: "entry"; readonly kind: RunEntry["entry"]["kind"] }
  | { readonly question: OpenQuestion; readonly waitsOn: "nothing"; readonly settledBy: RunEntry["entry"]["kind"] };

/** How a plan differs from the one that was approved. */
export interface PlanAmendment {
  readonly approved: Digest;
  readonly found: Digest;
  readonly added: readonly TaskId[];
  readonly changed: readonly TaskId[];
  readonly removed: readonly TaskId[];
  readonly settings: readonly (keyof PlanHeader)[];
  /** It changes what the release holds, a limit or what a task is held back by, so the plan is to be approved again. */
  readonly asksApproval: boolean;
}
