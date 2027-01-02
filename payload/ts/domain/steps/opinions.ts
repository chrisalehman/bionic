// A second opinion: which one stands on a text, and what a fresh agent is asked about next.
import type { RawText } from "../../core/calls.ts";
import type { Id } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { SecondOpinion } from "./types.ts";

// ---- what a fresh agent is asked, and what it answers

/** The code an agent may read before it answers, as a commit holds it. */
export interface CodeToRead {
  /** The main checkout. */
  readonly project: string;
  readonly commit: Id<"commit">;
}
/** What is asked about, in the texts themselves: whoever answers is handed them and looks for none. */
export type OpinionQuestion =
  /** What the orchestrator decides by itself. */
  | { readonly of: "call"; readonly decided: string; readonly cause: string; readonly belongs: string }
  | {
    readonly of: "design";
    readonly design: string;
    /** Null where the run has no page of its own for them, and then the design holds them. */
    readonly requirements: string | null;
    /** Null where all of it is asked about. */
    readonly change: {
      /** The lines in which it differs from the text the last answer was on. */
      readonly changed: string;
      /** The objection that answer left open. Null where it left none. */
      readonly open: string | null;
      /** The objections an earlier form was kept over, each with the reason. They are not to be raised again. */
      readonly kept: readonly { readonly objection: string; readonly because: string }[];
    } | null;
    /** The code as it stands. Null where git did not say at which commit that is. */
    readonly code: CodeToRead | null;
  }
  /** A finished change, before it lands: what its commits say and the lines it changes, and the code as it leaves it. */
  | { readonly of: "change"; readonly change: RawText; readonly code: CodeToRead };
export interface OpinionAnswer extends Pick<GivenOpinionOnAText, "result" | "reason" | "stands"> {}
/** Asks a fresh agent, and gives what it answered, or that it did not and why. */
export type AskForOpinion = (question: OpinionQuestion) => Promise<OpinionAnswer>;

// ---- what was given

/** An opinion that was asked for and came back, and what was done with it. */
export interface GivenOpinionOnAText extends Pick<SecondOpinion, "opinion" | "documents"> {
  readonly result: NonNullable<SecondOpinion["given"]>["result"];
  /** What the agent said, or why there is no answer. */
  readonly reason: string;
  /** Where the code is that it says does the same already, by file and line. Null where it names none, and for any answer but an objection. */
  readonly stands: string | null;
  /** Why the text was kept over the objection. Null where it was not. */
  readonly keptBecause: string | null;
}
export const isOpen = ({ result, keptBecause }: GivenOpinionOnAText): boolean => result === "objects" && keptBecause === null;
const isAnswer = ({ result }: GivenOpinionOnAText): boolean => result !== "no-answer";

const isOf = (documents: readonly Digest[]) => (one: GivenOpinionOnAText): boolean => one.documents.length === documents.length && documents.every((each) => one.documents.includes(each));
/**
 * What stands on the documents as they are now: the last answer, or, where nobody answered, the last failure to. A failure takes no
 * answer's place, so asking again never ends an objection.
 */
export function standingOpinion(given: readonly GivenOpinionOnAText[], documents: readonly Digest[]): GivenOpinionOnAText | null {
  const own = given.filter(isOf(documents));
  return own.findLast(isAnswer) ?? own.at(-1) ?? null;
}

export interface OpinionWanted {
  /** Every opinion given on the text and on its earlier forms, in their order. */
  readonly given: readonly GivenOpinionOnAText[];
  /** What the text is made of now. */
  readonly documents: readonly Digest[];
  /** Whether all of it is to be read anew. */
  readonly whole: boolean;
  /** Whether the text an opinion was given on can still be read, by that opinion. */
  readonly isKept: (one: GivenOpinionOnAText["opinion"]) => boolean;
}
export type OpinionToAsk =
  | { readonly ask: "nothing"; readonly stands: GivenOpinionOnAText }
  | { readonly ask: "whole" }
  /** Only what changed since an answer was given, with what that answer left open and every objection the text was kept over. */
  | { readonly ask: "change"; readonly since: GivenOpinionOnAText; readonly open: GivenOpinionOnAText | null; readonly kept: readonly GivenOpinionOnAText[] };

export function opinionToAsk({ given, documents, whole, isKept }: OpinionWanted): OpinionToAsk {
  const stands = standingOpinion(given, documents);
  // A reading of the whole ends no objection: the objection is answered first.
  if (whole && !(stands !== null && isOpen(stands))) return { ask: "whole" };
  if (stands !== null && isAnswer(stands)) return { ask: "nothing", stands };
  const since = given.findLast(isAnswer);
  if (since === undefined || !isKept(since.opinion)) return { ask: "whole" };
  return { ask: "change", since, open: isOpen(since) ? since : null, kept: given.filter(({ keptBecause }) => keptBecause !== null) };
}
