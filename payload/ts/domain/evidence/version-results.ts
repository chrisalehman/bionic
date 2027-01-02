// What a version has to show before its release: the results that came out bad, which the principal may release over once they have seen
// them, and those that are still missing, which nobody can release over because nobody knows them.
import type { Id } from "../../core/ids.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import { type QuestionAsRead, questionNow, questionState, standingCauses } from "./reviews.ts";
import { headPassesItsFullTestRun, type ReleasedQuestion, releaseFollowsNoFailedReview, releaseHoldsNothingUnread, releaseLeavesNoCauseOpen } from "./rules.ts";
import { headState, type SaidOfHead } from "./test-runs.ts";

interface FailedTestRun {
  readonly of: "full-test-run";
  /** The commit it was made at. */
  readonly ran: string;
}
interface BadReview {
  readonly of: ReviewQuestion;
  /** What is to be fixed, as a person would meet it. */
  readonly found: readonly string[];
}
/** One bad result, by the name its waiver has. */
export type BadResult = FailedTestRun | BadReview;
export interface ResultsOfAHead {
  readonly bad: readonly BadResult[];
  /** The full test run, a question of the reviews or a cause they found, by its name. */
  readonly missing: readonly string[];
}
interface SaidOfAVersion {
  readonly head: Id<"commit">;
  readonly said: readonly SaidOfHead[];
  readonly questions: readonly QuestionAsRead[];
}
export function resultsOfAHead({ head, said, questions }: SaidOfAVersion): ResultsOfAHead {
  const tests = headPassesItsFullTestRun.decide({ head, state: headState(said) });
  const [bad, missing]: [BadResult[], string[]] = [[], []];
  if (tests?.why === "failed") bad.push({ of: "full-test-run", ran: tests.ran });
  else if (tests !== null) missing.push("full-test-run");
  for (const one of questions) {
    const { question } = one;
    if (questionNow(one).is === "not-known") {
      missing.push(question);
      continue;
    }
    const released: ReleasedQuestion = { question, head, state: questionState(one), causes: standingCauses(one) };
    const failed = releaseFollowsNoFailedReview.decide(released);
    if (failed?.waits === "fix") bad.push({ of: question, found: failed.found });
    else if (failed !== null || releaseHoldsNothingUnread.decide(released) !== null) missing.push(question);
    const open = releaseLeavesNoCauseOpen.decide(released);
    if (open !== null) missing.push(...open.undecided, ...open.asked, ...open.toFix);
  }
  return { bad, missing: [...new Set(missing)] };
}
