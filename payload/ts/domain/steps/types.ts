// What a step asks before it is taken, and what the principal has approved and ruled.
import type { DecisionId, Id, TaskId } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { PlanHeader, Step } from "../plan/types.ts";
import type { EntryOf, GivenApproval, OpenQuestion, PutDecision } from "../run/types.ts";

/** What a step needs. What could not be told is not met. */
export interface StepCondition {
  readonly name: string;
  readonly step: Step;
  /** What waits for it: the next step, or each commit made in this one. */
  readonly before: "next-step" | "commit";
  readonly state: "met" | "not-met" | "not-known";
}

// ---- what the principal says

declare const found: unique symbol;
/** How the principal said something. Only the function that finds their words makes one, so nothing is written under their name without it. */
export type PrincipalsDirection = EntryOf<RunEntry, "halt-ended">["direction"] & { readonly [found]: true };

/** What the principal typed, held against the replies that were waited for and the commands that may be typed. */
export type TypedReply =
  | { readonly fits: "waiting-reply"; readonly reply: Id<"reply">; readonly said: string }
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

/** A question with its options, which the principal rules. */
export interface Decision extends Omit<PutDecision, "options" | "recommended"> {
  readonly options: readonly DecisionOption[];
}

/** A ruling recorded for the run before its question is put, and the decision it rules once it is. */
export interface StandingRuling {
  readonly question: string;
  readonly ruling: string;
  readonly direction: PrincipalsDirection;
  readonly decision: DecisionId | null;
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
  /** It changes what the release holds or a limit, so the plan is to be approved again. */
  readonly asksApproval: boolean;
}
