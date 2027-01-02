// What the next reading of a question is asked to read, and what the orchestrator decided alone that a review of the structure answers.
import type { Id } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { Timestamp } from "../../core/time.ts";
import type { ReadingLines } from "../../formats/documents/review-page.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import type { ReviewScope } from "./review-page.ts";
import { type QuestionAsRead, questionNow, type Reading, readingsIn } from "./reviews.ts";

export interface RangeToRead {
  readonly question: ReviewQuestion;
  /** The reading begins after this commit. Null where it is not known at which the run began. */
  readonly from: Id<"commit"> | null;
  readonly scope: ReviewScope;
  /** The reading that failed and whose fixes have all landed: the next one says whether they hold. */
  readonly confirms: Reading | null;
}
/**
 * A question is read from where its last reading ended, and where a failed one waits to be confirmed from where that one did, so that
 * every fix is in the range. Only what begins where the run did is a reading of the whole.
 */
export function rangeToRead(asked: QuestionAsRead): RangeToRead {
  const { question, links, branch: [began] } = asked;
  const state = questionNow(asked);
  const confirms = state.is === "failing" && state.waits === "confirming-reading" ? state.by : null;
  const from = (confirms ?? readingsIn(links).at(-1))?.commit ?? began?.commit ?? null;
  return { question, from, scope: from !== null && from === began?.commit ? "whole" : "piece", confirms };
}

/** The last reading on a page, as it stands. */
export interface PageNow extends Pick<ReadingLines, "range" | "head"> {
  readonly digest: Digest;
}
/** Whether a page holds the result of a question and no entry is of that reading. One that was put right since it was recorded is the same reading. */
export function waitsToBeRecorded({ digest, range, head }: PageNow, question: ReviewQuestion, recorded: readonly Pick<Reading, "digest" | "commit">[]): boolean {
  const said = (name: ReadingLines["head"][number]["name"]): string => head.find((one) => one.name === name)?.says ?? "";
  return said("question") === question && said("result") !== "" && !recorded.some((one) => one.digest === digest || (range !== null && one.commit.startsWith(range.to.toLowerCase())));
}

/** Something the orchestrator decided with nobody's word, by the id its review answers it under. */
export interface OwnCall {
  readonly id: string;
  readonly says: string;
}
/** Those since the plan was approved: before that the principal read what was decided in the plan itself. */
export function ownCallsSince({ decisions, instructions }: Pick<RunState, "decisions" | "instructions">, approvedAt: Timestamp | null): readonly OwnCall[] {
  if (approvedAt === null) return [];
  const ruled = [...decisions.values()].flatMap(({ decision, question, ruled: by }) => (by !== null && by.direction === null && by.at >= approvedAt ? [{ id: decision, says: `${question} ${by.ruling}` }] : []));
  return [...ruled, ...instructions.filter(({ direction, at }) => direction === null && at >= approvedAt).map(({ instruction, words }) => ({ id: instruction, says: words }))];
}
