// A limit of the plan that the principal raises: what stands against it as the plan they approved and the run now say, and its recording.
import { consult } from "../core/consult.ts";
import type { Refusal } from "../domain/declared.ts";
import { readPlan, soundOf } from "../domain/plan/reader.ts";
import type { AllowanceName, PlanHeader } from "../domain/plan/types.ts";
import type { RunState } from "../domain/run/types.ts";
import { limitHasAValueToRaise, raiseGoesAboveTheLimit } from "../domain/steps/approval-rules.ts";
import { limitNow, PLAN } from "../domain/steps/approvals.ts";
import { notKept } from "../formats/change.ts";
import { ALLOWANCES } from "../formats/documents/head.ts";
import { approvedText, documentToPut } from "./approved-documents.ts";
import { type AnswerBy, closeQuestions, type Direction, type WhatCame } from "./approvals-given.ts";
import { openedIn } from "./caller.ts";
import { documentOf } from "./plan-written.ts";
import { type RunUnderWay, runUnderWay } from "./run-read.ts";
import { addToRun } from "./runs.ts";
import { planUnderWay } from "./step-facts.ts";

const TO_RAISE = [limitHasAValueToRaise, raiseGoesAboveTheLimit] as const;
export interface Raise {
  readonly allowance: AllowanceName;
  readonly to: number;
  /** The minutes it adds to the run. Null where the call names none. */
  readonly adds: number | null;
}
/** What stands against a raise, or against asking the principal for one. */
export async function againstRaising({ allowance, to }: Omit<Raise, "adds">, run: RunState, by: Pick<AnswerBy, "session" | "store" | "opened">): Promise<readonly Refusal[]> {
  const { allowances: approved } = await approvedHeader(await runUnderWay(run, by.session, by.store));
  return consult(TO_RAISE, { allowance, to, approved, raised: run.allowances }, openedIn(TO_RAISE, by), "never");
}
/** What each limit of the run stands at. One that stands at nothing known is not in it. */
export async function limitsNow(under: RunUnderWay): Promise<ReadonlyMap<AllowanceName, number>> {
  const { allowances: approved } = await approvedHeader(under);
  return new Map(ALLOWANCES.flatMap((allowance) => {
    const now = limitNow({ allowance, approved, raised: under.run.allowances });
    return now === null ? [] : [[allowance, now] as const];
  }));
}
/** The head of the plan as they approved it: a line somebody wrote since gives no limit. Where no copy was kept it is the plan as it stands. */
async function approvedHeader(under: RunUnderWay): Promise<PlanHeader> {
  const was = await approvedText(await documentToPut(PLAN, under));
  return was === null ? (await planUnderWay(under)).plan.header : soundOf(readPlan(documentOf(was))).header;
}
/** Raises the limit and closes what was asked about it. A task held by another limit too is held again when it is next tried. */
export async function recordRaise({ allowance, to, adds }: Raise, run: RunState, direction: Direction, by: Parameters<typeof closeQuestions>[3]): Promise<WhatCame> {
  const fault = notKept(await addToRun(run.run, by.session, { kind: "allowance-raised", allowance, to, adds, direction }, by, by.call));
  if (fault !== null) return { is: "not-recorded", fault };
  const closed = await closeQuestions(({ is }) => (allowance === "review-passes" ? is === "review-passes" : allowance !== "live-spend" && is === "limit"), run, direction, by);
  return { is: "recorded", says: [{ message: "limit-was-raised", facts: { allowance, to, adds: adds ?? 0 } }, ...closed] };
}
