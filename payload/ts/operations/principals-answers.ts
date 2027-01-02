// What becomes of the principal's answer: their yes at the prompt of a call, and a reply they typed to a question that waits. Both are
// recorded by the same rules here. What was put is looked at again first, then the reply is used up, and only then is the entry added: so
// a refusal uses nothing up, and nothing counts twice.
import { consult } from "../core/consult.ts";
import type { Id, SessionId, ToolCallId } from "../core/ids.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { criteriaOf, testTypeIn } from "../domain/plan/criteria.ts";
import type { RunQuestion, RunState, WaitingReply } from "../domain/run/types.ts";
import {
  approvalAnswersARequest, approvalIsGivenOnceAtACommit, approvalIsOfWhatWasPut, approvalIsWaitedFor, approvalStandsAlready, changedPlanIsApprovedAsAnAmendment, documentIsSoundBeforeItIsApproved,
  principalConfirmsWhatAPersonSees,
} from "../domain/steps/approval-rules.ts";
import { approvalIn, approvalsByName, APPROVED_AT, PLAN, RELEASE } from "../domain/steps/approvals.ts";
import { directionFoundIn, type Way } from "../domain/steps/direction.ts";
import { standingOpinion } from "../domain/steps/opinions.ts";
import { objectionIsAnsweredBeforeACall } from "../domain/steps/question-rules.ts";
import { opinionsOn } from "../domain/steps/recorded-decisions.ts";
import type { TypedReply } from "../domain/steps/types.ts";
import { claimName, notKept } from "../formats/change.ts";
import { replyUse } from "../formats/claims/reply-use.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Said } from "../messages/said.ts";
import { wordingToKeep } from "../messages/tell/before-shell-command.ts";
import type { Commit } from "../system/git.ts";
import type { Working } from "./apply.ts";
import { type DocumentName, type DocumentToPut, documentToPut, faultsOf, isDocumentName, keepDocument, readWithADesign } from "./approved-documents.ts";
import { byThisCore, openedIn } from "./caller.ts";
import { giveEarly, judgedEarly } from "./early-approvals.ts";
import { changeOfPlan } from "./plan-change.ts";
import { digestOfCommit } from "./put-to-principal.ts";
import { approvalsOf, branchOf, proseOf, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { addToRun } from "./runs.ts";
import { planUnderWay } from "./step-facts.ts";

export type WhatCame =
  | { readonly is: "recorded" | "refused"; readonly says: readonly Said[] }
  /** The reply counted before, for this or for another prompt. */
  | { readonly is: "used-already" }
  | { readonly is: "not-recorded"; readonly fault: string };
/** Who hands the answer over: a tool by its call, or the event of a prompt, which has none. */
export interface AnswerBy extends Working {
  readonly session: SessionId;
  readonly call: ToolCallId | null;
  /** Refusals of an earlier try that the principal let through. */
  readonly opened: readonly Refusal[];
}
/** An answer is a yes at a prompt or a reply, and never the typed call of a page. */
export type Direction = Way<"permission-prompt" | "waiting-reply">;
/** How the principal said it: at the prompt of a call, or by a reply that waits, which counts once. */
export type Answered = { readonly typed: null; readonly direction: Direction } | { readonly typed: Extract<TypedReply, { readonly fits: "waiting-reply" }> };

// ---- what was put

/** The open question for an approval, and the reply to it that waits. */
interface PutApproval {
  readonly reply: WaitingReply;
  /** Whether it is for a change of what they approved. */
  readonly amends: boolean;
}
/** Null where no question for it waits. */
export function putFor(of: string, { questions, replies }: Pick<RunState, "questions" | "replies">): PutApproval | null {
  const about = questions.map((one) => one.about).findLast((one) => one?.is === "approval" && one.approval === of);
  const reply = [...replies.values()].findLast((one) => one.replies.includes(`approve ${of}`));
  return about?.is !== "approval" || reply === undefined ? null : { reply, amends: about.changes !== null };
}

// ---- an approval

const WHAT_WAS_PUT = [approvalAnswersARequest, approvalIsOfWhatWasPut] as const;
const PLAN_AS_A_CHANGE = [changedPlanIsApprovedAsAnAmendment] as const;
const SOUND = [documentIsSoundBeforeItIsApproved] as const;
const ON_ITS_OPINION = [objectionIsAnsweredBeforeACall] as const;
const STANDS = [approvalStandsAlready] as const;

/** What an approval is given for, once nothing stands against it. */
interface ToGive extends Pick<Extract<RunEntry["entry"], { readonly kind: "approval-given" }>, "documents" | "commit"> {
  /** The document whose text is kept with it. */
  readonly keeps: DocumentToPut["stands"];
  readonly says: readonly AddedContext[];
}
type Judged = { readonly is: "give"; readonly give: ToGive } | { readonly is: "stands"; readonly says: readonly AddedContext[] } | { readonly is: "refused"; readonly refusals: readonly Refusal[] };
const unlessRefused = (refusals: readonly Refusal[], give: ToGive): Judged => (refusals.length > 0 ? { is: "refused", refusals } : { is: "give", give });

/** What stands against a yes to this approval as everything is now. */
export async function judgedApproval(of: string, run: RunState, by: Pick<AnswerBy, "session" | "store" | "opened">): Promise<Judged> {
  const under = await runUnderWay(run, by.session, by.store);
  return isDocumentName(of) ? ofADocument(of, under, by) : ofAName(of, under, by);
}

async function ofADocument(of: DocumentName, under: RunUnderWay, by: Pick<AnswerBy, "opened">): Promise<Judged> {
  const doc = await documentToPut(of, under);
  const stands = consult(STANDS, doc.approval, [], "never");
  if (stands.length > 0) return { is: "stands", says: stands };
  const put = putFor(of, under.run);
  const amends = of === PLAN && put?.amends === true;
  const asked = [
    ...consult(PLAN_AS_A_CHANGE, { approval: doc.approval, amends }, openedIn(PLAN_AS_A_CHANGE, by), "never"),
    ...consult(WHAT_WAS_PUT, { of, put: put?.reply.digest ?? null, now: doc.digest }, openedIn(WHAT_WAS_PUT, by), "never"),
  ];
  if (asked.length > 0) return { is: "refused", refusals: asked };
  const give: ToGive = { documents: doc.bound, commit: (await headOf(under)).head, keeps: doc.stands, says: [] };
  if (amends) {
    const { refusals, says } = await changeOfPlan(doc, openedIn(SOUND, by));
    return unlessRefused(refusals, { ...give, says });
  }
  return unlessRefused([...await faultsAgainst(doc, by), ...(of === APPROVED_AT[2] ? await objectionTo(doc) : [])], give);
}
/** What the checks of a document find, in the one refusal that lets it through with them. */
export const faultsAgainst = async (doc: DocumentToPut, by: Pick<AnswerBy, "opened">): Promise<readonly Refusal[]> =>
  consult(SOUND, { of: doc.of, faults: (await faultsOf(doc)).map((fault) => wordingToKeep(fault)) }, openedIn(SOUND, by), "never");
async function objectionTo(doc: DocumentToPut): Promise<readonly Refusal[]> {
  const read = (await readWithADesign(doc)).map(({ digest }) => digest);
  return consult(ON_ITS_OPINION, { of: "design", stands: standingOpinion(opinionsOn("design", doc.under.run), read) }, [], "never");
}

const WAITED_FOR = [approvalIsWaitedFor, approvalIsGivenOnceAtACommit] as const;
const OF_A_CRITERION = [principalConfirmsWhatAPersonSees] as const;
/** The approvals of no document: of the release, of a criterion a person is to see, and each a task of the plan waits for. */
async function ofAName(of: string, under: RunUnderWay, by: Pick<AnswerBy, "opened">): Promise<Judged> {
  const { head, commits } = await headOf(under);
  const give: ToGive = { documents: [], commit: head, keeps: null, says: [] };
  if (of === RELEASE) {
    // It is put for one commit, and the work may have gone on since.
    const put = putFor(of, under.run)?.reply.digest ?? null;
    const at = commits.find((commit) => digestOfCommit(commit) === put) ?? null;
    return unlessRefused(consult(WHAT_WAS_PUT, { of, put, now: at === null ? null : digestOfCommit(at) }, openedIn(WHAT_WAS_PUT, by), "never"), { ...give, commit: at });
  }
  const { design, plan: document } = await documentToPut(PLAN, under);
  const criterion = criteriaOf({ plan: document, design }).find(({ id }) => id === of);
  if (criterion !== undefined) return unlessRefused(consult(OF_A_CRITERION, { criterion: of, tier: testTypeIn(criterion.cell("test-type")) ?? "live" }, openedIn(OF_A_CRITERION, by), "never"), give);
  const { plan } = await planUnderWay(under);
  const approval = approvalIn(await approvalsOf(under, plan.header), of);
  return unlessRefused(consult(WAITED_FOR, { of, waitedFor: approvalsByName(plan), approval, at: approval.is === "absent" ? null : approval.given.commit, head }, openedIn(WAITED_FOR, by), "never"), give);
}

/** Where the working branch stands, and every commit of the run on it. */
async function headOf(under: RunUnderWay): Promise<{ readonly head: Commit | null; readonly commits: readonly Commit[] }> {
  const { begun: { project }, configuration } = under;
  const { plan: { header } } = await planUnderWay(under);
  const { base, head, sinceTheBase } = await branchOf(project, header.workingBranch, header.base, proseOf(project, configuration.values));
  const since = typeof sinceTheBase === "string" ? [] : sinceTheBase.map(({ commit }) => commit);
  return { head, commits: [...new Set([base, head, ...since])].filter((one) => one !== null) };
}

/** Records the approval the principal gave, where nothing stands against it. */
export async function giveApproval(of: string, run: RunState, answered: Answered, by: AnswerBy): Promise<WhatCame> {
  const judged = await judgedApproval(of, run, by);
  if (judged.is !== "give") return judged.is === "stands" ? { is: "recorded", says: judged.says } : { is: "refused", says: judged.refusals };
  const { documents, commit, keeps, says } = judged.give;
  // Whoever goes by the approval reads the text it is of from this copy, so it is there before the approval is.
  const unkept = keeps === null ? null : await keepDocument(keeps, by);
  if (unkept !== null) return { is: "not-recorded", fault: unkept };
  const put = putFor(of, run);
  const used = await takenUp(answered, put?.reply.reply ?? null, run, by);
  if (used.is !== "theirs") return used;
  const { direction } = used;
  const fault = notKept(await addToRun(run.run, by.session, { kind: "approval-given", of, documents, commit, early: false, number: null, direction }, by, by.call));
  if (fault !== null) return { is: "not-recorded", fault };
  const amends = put?.amends === true;
  const closed = await closeQuestions((about) => about.is === "approval" && isAnsweredWith(about.approval, of, amends), run, direction, by);
  return { is: "recorded", says: [...says, { message: "approval-was-given", facts: { of, commit: commit ?? "", amends } }, ...closed] };
}
/** A yes to the whole plan answers what was asked of the steps before it, which it is made of. */
function isAnsweredWith(asked: string, of: string, amends: boolean): boolean {
  return asked === of || (of === PLAN && !amends && isDocumentName(asked));
}

// ---- the answer itself

type Taken = { readonly is: "theirs"; readonly direction: Direction } | Extract<WhatCame, { readonly is: "used-already" | "not-recorded" }>;
/**
 * Uses the waiting reply up. What was typed counts by that use alone. A yes at the prompt counts by its call, and uses the reply up so
 * that the same answer typed later does not count again; where it was used before, that takes nothing from the prompt.
 */
export async function takenUp(answered: Answered, waiting: Id<"reply"> | null, { run }: Pick<RunState, "run">, by: AnswerBy): Promise<Taken> {
  const use = async (reply: Id<"reply">, said: string) => byThisCore(by, (core) => claimName(replyUse, { run, reply }, { ...core, session: by.session, call: by.call, said }));
  if (answered.typed === null) {
    const claimed = waiting === null ? null : await use(waiting, "yes");
    return claimed?.gave === "failed" ? { is: "not-recorded", fault: claimed.why } : { is: "theirs", direction: answered.direction };
  }
  const direction = directionFoundIn({ how: "waiting-reply", typed: answered.typed });
  if (direction === null) throw new Error("a reply that fits none that waits was handed on as the principal's");
  const claimed = await use(answered.typed.reply, answered.typed.said);
  if (claimed.gave === "done") return { is: "theirs", direction };
  return claimed.gave === "failed" ? { is: "not-recorded", fault: claimed.why } : { is: "used-already" };
}

/** Closes each open question the answer settles. One that could not be closed is told of: the answer is recorded all the same. */
export async function closeQuestions(isSettled: (about: NonNullable<RunQuestion["about"]>) => boolean, { run, questions }: Pick<RunState, "run" | "questions">, direction: Direction | null, by: Omit<AnswerBy, "opened">): Promise<readonly Said[]> {
  const says: Said[] = [];
  for (const { question, about } of questions) {
    if (about === null || !isSettled(about)) continue;
    const fault = notKept(await addToRun(run, by.session, { kind: "open-question-closed", question, how: "answered", reason: null, direction }, by, by.call));
    if (fault !== null) says.push({ message: "question-not-closed", facts: { question, fault } });
  }
  return says;
}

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
