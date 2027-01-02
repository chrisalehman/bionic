// What a reply the principal typed comes to. It is read here, by the forms a question of bionic's asks for, and what it answers records it.
import type { SessionId } from "../core/ids.ts";
import type { RunState } from "../domain/run/types.ts";
import type { TypedReply } from "../domain/steps/types.ts";
import type { Working } from "./apply.ts";
import { type AnswerBy, giveApproval, takenUp, type WhatCame } from "./approvals-given.ts";
import { giveEarly, judgedEarly } from "./early-approvals.ts";
import { runUnderWay } from "./run-read.ts";
import { planUnderWay } from "./step-facts.ts";

// ---- a yes before its time

/** Records a typed yes to names whose tasks wait for them. Where the record could be written no more half way, it says which were given. */
async function approveEarly(names: readonly string[], run: RunState, typed: Extract<TypedReply, { readonly fits: "waiting-reply" }>, by: AnswerBy): Promise<WhatCame> {
  const { document } = await planUnderWay(await runUnderWay(run, by.session, by.store));
  const judged = judgedEarly(names, typed.reply, { run, plan: document }, by);
  if (judged.is === "refused") return { is: "refused", says: judged.refusals };
  const used = await takenUp({ typed }, typed.reply, run, by);
  if (used.is !== "theirs") return used;
  const { direction } = used;
  if (direction.how !== "waiting-reply") throw new Error("a typed reply was taken up as a yes at a prompt");
  const { given, fault } = await giveEarly(judged.waited, direction, { run }, { ...by, caller: by });
  if (fault === null) return { is: "recorded", says: given };
  return given.length === 0 ? { is: "not-recorded", fault } : { is: "recorded", says: [...given, { message: "given-in-advance-not-recorded", facts: { what: "early-approval", fault } }] };
}

// ---- what was typed

export type CameOfAnAnswer = WhatCame & {
  /** What it is an answer to, by the name the principal knows it by: `step2`, `plan`, `release` or a decision's number. */
  readonly of: string;
};
const APPROVES = /^approve (?:(early) )?(.+)$/;
/**
 * Records a reply the principal typed to a question of the run that waits, and says what came of it. Whoever calls this read the prompt
 * and found that it is their reply, and that the question stood whole before them.
 */
export async function recordTypedAnswer(run: RunState, typed: Extract<TypedReply, { readonly fits: "waiting-reply" }>, by: Working & { readonly session: SessionId }): Promise<CameOfAnAnswer> {
  const answeredBy = { ...by, call: null, opened: [] };
  const [, early, of] = APPROVES.exec(typed.answer) ?? [];
  if (of !== undefined) return { ...await (early === undefined ? giveApproval(of, run, { typed }, answeredBy) : approveEarly(of.split(", "), run, typed, answeredBy)), of };
  return { is: "refused", of: typed.answer, says: [{ message: "answer-not-read", facts: { answer: typed.answer } }] };
}
