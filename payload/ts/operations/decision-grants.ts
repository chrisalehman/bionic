// What the answers to a decision grant beside the ruling, looked at as the run now is: what stands against each, and each with what the
// principal is shown of it. Whoever puts a decision and whoever records its answer look at the same things, and find them here.
import { consult } from "../core/consult.ts";
import type { DecisionId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { type Digest, digestOfValue } from "../core/text/digest.ts";
import type { Refusal } from "../domain/declared.ts";
import { causeName, type Reading, readingsIn, type StandingCause, standingCauses, toldAs } from "../domain/evidence/reviews.ts";
import { causeIsOfARecordedReview } from "../domain/evidence/rules.ts";
import { type ResultsOfAHead, resultsOfAHead } from "../domain/evidence/version-results.ts";
import type { AllowanceName } from "../domain/plan/types.ts";
import type { Putting, RunState } from "../domain/run/types.ts";
import { approvalsByName, PLAN } from "../domain/steps/approvals.ts";
import {
  causeIsCalledBeforeAReleaseOverIt, causeIsCalledOnceAndStands, type GrantedCause, grantedPlanChangeWasShown, grantIsOfWhatIsWaitedFor, releaseOverHasBadResultsToShow,
} from "../domain/steps/decision-rules.ts";
import type { Answer, Grant, GrantOf } from "../domain/steps/decisions.ts";
import type { KeptGrant } from "../domain/steps/recorded-decisions.ts";
import { type KnownOfGrants, resultInWords } from "../messages/tell/decision.ts";
import type { Commit } from "../system/git.ts";
import { type DocumentToPut, documentToPut } from "./approved-documents.ts";
import { type AnswerBy, putFor } from "./approvals-given.ts";
import { openedIn, type Said } from "./caller.ts";
import { evidenceFileAt } from "./evidence-files.ts";
import { type RunNow, runNow } from "./questions.ts";
import { againstRaising, limitsNow } from "./raises.ts";

/** Of a decision as it was put, how often included: an answer to it is to this and to nothing else. */
export const digestOfDecision = ({ decision, question, options, recommended, whole }: Pick<Putting, "decision" | "question" | "options" | "recommended" | "whole">, round: number): Digest =>
  digestOfValue({ decision, question, options, recommended, whole, round });

/** A run as the grants of a decision are looked at in it. */
export interface RunOfGrants {
  readonly run: RunState;
  readonly now: RunNow;
  /** The plan as it stands. */
  readonly planText: DocumentToPut;
  /** The head of the working branch. Null where it has none. */
  readonly head: Commit | null;
  /** What the head has to show before its release. Null where there is none. */
  readonly results: ResultsOfAHead | null;
  readonly limits: ReadonlyMap<AllowanceName, number>;
}
export async function runOfGrants(run: RunState, { session, store }: Pick<AnswerBy, "session" | "store">): Promise<RunOfGrants> {
  const now = await runNow(run, session, store);
  const { under, followed: { head, said }, reviewed } = now;
  return { run, now, planText: await documentToPut(PLAN, under), head, results: head === null ? null : resultsOfAHead({ head, said, questions: reviewed }), limits: await limitsNow(under) };
}

// ---- the plan's change and the release

/** The plan as it read when its change was put to the principal last. Null where no such question waits for them. */
export function shownChange({ run }: Pick<RunOfGrants, "run">): Digest | null {
  const put = putFor(PLAN, run);
  return put?.amends === true ? put.reply.digest : null;
}
/** The version and each bad result of it, as a decision keeps them. */
type OverResults = Omit<Extract<NonNullable<Putting["whole"]>["grants"][number], { readonly what: "release-over" }>, "what" | "answer">;
const overResults = ({ head, results }: Pick<RunOfGrants, "head" | "results">): OverResults | null =>
  (head === null || results === null ? null : { commit: head, bad: results.bad.map((one) => ({ of: one.of, says: resultInWords(one) })) });

// ---- the causes

interface NamedCause extends StandingCause {
  readonly name: string;
}
const causesOf = ({ now: { reviewed } }: Pick<RunOfGrants, "now">): readonly NamedCause[] =>
  reviewed.flatMap((one) => (one.isUnread ? [] : standingCauses(one).map((cause) => ({ ...cause, name: causeName(cause.reading, cause.cause) }))));
const NAMED = [causeIsOfARecordedReview] as const;
/**
 * A cause as a call names it, by its page and its number there, under the one name the record has it by. The page is named from the folder
 * of documents, or by its whole path.
 */
export async function causeNamed(finding: string, of: Pick<RunOfGrants, "now">): Promise<Result<string, Said>> {
  const cut = finding.lastIndexOf("#");
  const number = finding.slice(cut + 1);
  if (!/^[0-9]+$/.test(number)) return failed({ message: "grant-names-no-cause", facts: { finding } });
  const { now: { under: { begun }, reviewed } } = of;
  const { at } = await evidenceFileAt(finding.slice(0, cut), { main: begun.project });
  const isOfThePage = ({ file }: Pick<Reading, "file">): boolean => file === at;
  const held = causesOf(of).flatMap(({ reading, cause }) => (isOfThePage(reading) ? [cause.cause] : []));
  const recorded = reviewed.some(({ isUnread, links }) => !isUnread && readingsIn(links).some(isOfThePage));
  const [refused] = consult(NAMED, { file: at, named: Number(number), recorded, held, laterReading: false, refuted: [] }, [], "never");
  return refused === undefined ? succeeded(causeName({ file: at }, { cause: Number(number) })) : failed(refused);
}

// ---- what stands against them

const GRANTS = [grantIsOfWhatIsWaitedFor, grantedPlanChangeWasShown, releaseOverHasBadResultsToShow, causeIsCalledOnceAndStands, causeIsCalledBeforeAReleaseOverIt] as const;
export async function againstGranting(decision: DecisionId, grants: readonly Grant[], of: RunOfGrants, by: Pick<AnswerBy, "session" | "store" | "opened">): Promise<readonly Refusal[]> {
  const { run, now: { plan }, planText, head, results } = of;
  const causes = causesOf(of).map(({ name, state, cause: { asked } }): GrantedCause => ({ cause: name, state, asked }));
  const found: Refusal[] = [...consult(GRANTS, {
    decision, grants, causes, waitedFor: approvalsByName(plan), shown: shownChange(of), now: planText.digest, head,
    results: results === null ? null : { bad: results.bad.map((one) => one.of), missing: results.missing },
  }, openedIn(GRANTS, by), "never")];
  for (const grant of grants) if (grant.what === "allowance") found.push(...await againstRaising(grant, run, by));
  return found;
}

// ---- what is kept of them

/** Each grant with what the principal is shown of it, so that their yes does that and nothing else. Nothing may stand against it. */
export function grantsToKeep<A extends Answer>(grants: readonly GrantOf<A>[], of: RunOfGrants): readonly KeptGrant<A>[] {
  const gone = (): never => { throw new Error("a grant that was refused is kept all the same"); };
  return grants.map((grant): KeptGrant<A> => {
    switch (grant.what) {
      case "approval": case "allowance": return grant;
      case "plan": return { ...grant, shown: shownChange(of) ?? gone() };
      case "release-over": return { ...grant, ...overResults(of) ?? gone() };
      case "cause": {
        const { cause: { review, cause } } = causesOf(of).find(({ name }) => name === grant.cause) ?? gone();
        return { ...grant, review, number: cause };
      }
    }
  });
}
export const knownOfGrants = (of: RunOfGrants): KnownOfGrants => ({ limits: of.limits, causes: new Map(causesOf(of).map(({ name, cause }) => [name, toldAs(cause)])) });
