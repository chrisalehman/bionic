// What the tools on approvals do: one puts a document to the principal, and the others record what they answered, raise a limit on their
// word, and show how an approval stands.
import { consult } from "../../core/consult.ts";
import { changedLines } from "../../core/text/changed-lines.ts";
import { readPlan, soundOf } from "../../domain/plan/reader.ts";
import type { AllowanceName, PlanHeader } from "../../domain/plan/types.ts";
import type { RunState } from "../../domain/run/types.ts";
import {
  approvalIsAsked, approvalStandsAlready, approvalStandsToBeTakenBack, changedPlanIsApprovedAsAnAmendment, documentIsSoundBeforeItIsApproved, limitHasAValueToRaise, raiseGoesAboveTheLimit,
} from "../../domain/steps/approval-rules.ts";
import { approvalIn, APPROVED_AT, PLAN } from "../../domain/steps/approvals.ts";
import type { AskForOpinion, GivenOpinionOnAText } from "../../domain/steps/opinions.ts";
import { notKept } from "../../formats/change.ts";
import { approvalInAList, approvalReplyLine, inWords } from "../../messages/tell/approval.ts";
import { addAndRead } from "../added.ts";
import { approvedText, copyKept, type DocumentName, type DocumentToPut, documentToPut, isDocumentName, keepDocument, readWithADesign } from "../approved-documents.ts";
import { type BeforeAsking, type Called, type CallToCome, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { factsOf } from "../document-facts.ts";
import { secondOpinionOn } from "../opinions.ts";
import { changeOfPlan } from "../plan-change.ts";
import { documentOf } from "../plan-written.ts";
import { closeQuestions, type Direction, faultsAgainst, giveApproval, judgedApproval, putFor, type WhatCame } from "../principals-answers.ts";
import { putToPrincipal, questionOfApproval } from "../put-to-principal.ts";
import { approvalsOf, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { planUnderWay } from "../step-facts.ts";

// ---- one is asked for

/** What is asked beside the document itself: a whole reading of a design, why a design is kept over an objection, or why the plan is changed. */
export interface HowAsked {
  readonly whole: boolean;
  readonly keep: string | null;
  readonly amend: string | null;
}
const STANDS = [approvalStandsAlready] as const;
const AS_A_CHANGE = [changedPlanIsApprovedAsAnAmendment] as const;
const SOUND = [documentIsSoundBeforeItIsApproved] as const;
const ASKED = [approvalIsAsked] as const;
/** What a question for a change of each says it changes. */
const CHANGES = { step0: null, step1: "requirements", step2: "design", plan: "plan" } as const;
const STEP_OF: { readonly [Of in DocumentName]: number } = { step0: 0, step1: 1, step2: 2, plan: 3 };

export async function request(of: DocumentName, { whole, keep, amend }: HowAsked, ask: AskForOpinion, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { run } = own.value;
  const doc = await documentToPut(of, await runUnderWay(run, called.caller.session, called.store));
  if (doc.stands === null || doc.digest === null) return not({ message: "page-not-there", facts: { of, files: doc.files } });
  if (amend !== null) return asAChange(doc, amend, called);

  const stands = consult(STANDS, doc.approval, [], "never");
  if (stands.length > 0) return did(...stands);
  if (doc.approval.is === "absent" && run.step > STEP_OF[of]) return did({ message: "approval-not-asked", facts: { of, step: run.step } });
  const against = [...consult(AS_A_CHANGE, { approval: doc.approval, amends: false }, openedIn(AS_A_CHANGE, called), "never"), ...await faultsAgainst(doc, called)];
  if (against.length > 0) return not(...against);
  const { refused, stands: opinion, says } = of === APPROVED_AT[2] ? await opinionOnTheDesign(doc, { whole, keep }, ask, called) : { refused: false, stands: null, says: [] };
  return refused ? not(...says) : put(doc, { amends: doc.approval.is === "out-of-date", told: [...says, ...await shownOf(doc, opinion)] }, called);
}

/** What the principal reads of it: all of it the first time, and after they approved it what changed since. */
async function shownOf(doc: DocumentToPut, opinion: GivenOpinionOnAText | null = null): Promise<readonly Said[]> {
  const { of, approval } = doc;
  if (approval.is !== "out-of-date") return [await factsOf(doc, opinion)];
  const was = await approvedText(doc);
  return was === null ? [{ message: "no-approved-text-to-compare", facts: { of } }, await factsOf(doc, opinion)] : [{ message: "change-since-approval", facts: { of, lines: changedLines(was, textOf(doc)) } }];
}
const textOf = ({ stands }: DocumentToPut): string => new TextDecoder().decode(stands?.bytes);

async function put(doc: DocumentToPut, { amends, told }: { readonly amends: boolean; readonly told: readonly Said[] }, called: Called): Promise<ToolAnswer> {
  const { of, approval, digest, files, under: { run } } = doc;
  const [question] = consult(ASKED, { approval, documents: files }, [], "never");
  if (digest === null || question === undefined) throw new Error("what stands approved was put to the principal again");
  const asked = await putToPrincipal({
    question: questionOfApproval(of), about: { is: "approval", approval: of, changes: amends ? CHANGES[of] : null }, words: approvalInAList({ of, amends }), digest,
    replies: [`approve ${of}`], sentence: inWords(question), replyLine: approvalReplyLine({ of }),
  }, run.run, called);
  if (!asked.ok) return not({ message: "approval-not-put", facts: { of, fault: asked.error } });
  // A later document is made of the earlier ones, so its question stands for theirs.
  const isEarlier = (one: string): boolean => isDocumentName(one) && STEP_OF[one] < STEP_OF[of];
  const closed = amends ? [] : await closeQuestions((about) => about.is === "approval" && isEarlier(about.approval), run, null, { ...called, session: called.caller.session });
  return did(...told, ...closed, ...asked.value);
}

// ---- a change of the plan

async function asAChange(doc: DocumentToPut, why: string, called: Called): Promise<ToolAnswer> {
  const { approved, amendment, refusals, says } = await changeOfPlan(doc, openedIn(SOUND, called));
  if (refusals.length > 0) return not(...refusals);
  const { of, under: { run }, digest } = doc;
  const fault = digest === null ? null : notKept(await addToRun(run.run, called.caller.session, { kind: "plan-changed", digest, reason: why }, called, called.call));
  if (fault !== null) return not({ message: "approval-not-put", facts: { of, fault } });
  const shown: readonly Said[] = approved === null || amendment === null ? [{ message: "no-approved-text-to-compare", facts: { of } }, await factsOf(doc)] : [
    { message: "change-since-approval", facts: { of, lines: changedLines(approved, textOf(doc)) } }, { message: "tasks-of-change", facts: { added: amendment.added, changed: amendment.changed, dropped: amendment.removed } },
  ];
  return put(doc, { amends: true, told: [...says, ...shown, { message: "reason-of-change", facts: { why } }] }, called);
}

// ---- the second opinion on a design

interface OpinionHad {
  readonly refused: boolean;
  readonly stands: GivenOpinionOnAText | null;
  readonly says: readonly Said[];
}
async function opinionOnTheDesign(doc: DocumentToPut, { whole, keep }: Pick<HowAsked, "whole" | "keep">, ask: AskForOpinion, called: Called): Promise<OpinionHad> {
  const { under: { run } } = doc;
  const read = await readWithADesign(doc);
  const design = textOf(doc);
  // Each text an opinion was given on is kept as it was read, for the next question to be about what changed since.
  const before = new Map<string, string>();
  for (const { asked: { opinion, question, documents: [first] } } of run.opinions) {
    const copy = question !== "design" || first === undefined ? null : await copyKept(first, called.store);
    if (copy?.ok === true && copy.value !== null) before.set(opinion, new TextDecoder().decode(copy.value));
  }
  const given = await secondOpinionOn({
    of: "design", documents: read.map(({ digest }) => digest), whole, keep, isKept: (one) => before.has(one),
    question: (wanted) => Promise.resolve({
      of: "design", design, requirements: read.find(({ is }) => is === "requirements")?.text ?? null,
      change: wanted.ask === "whole" ? null : {
        changed: changedLines(before.get(wanted.since.opinion) ?? "", design), open: wanted.open?.reason ?? null,
        kept: wanted.kept.map(({ reason, keptBecause }) => ({ objection: reason, because: keptBecause ?? "" })),
      },
    }),
  }, run, called, ask);
  if (!given.ok) return { refused: true, stands: null, says: [{ message: "approval-not-put", facts: { of: doc.of, fault: given.error } }] };
  const { stands, says } = given.value;
  const unkept = doc.stands === null || stands === null || stands.result === "no-answer" ? null : await keepDocument(doc.stands, called);
  return { refused: says.some((one) => one.says === "refuse"), stands, says: unkept === null ? says : [...says, { message: "design-not-kept", facts: { fault: unkept } }] };
}

// ---- one is recorded, or taken back

const TO_TAKE_BACK = [approvalStandsToBeTakenBack] as const;
/** An approval given in advance is taken back with the other standing things, by its number. */
const notStanding = (of: string, { approvals }: Pick<RunState, "approvals">): BeforeAsking["refusals"] => consult(TO_TAKE_BACK, { of, given: approvals.filter(({ early }) => !early) }, [], "never");

export async function beforeRecord(of: string, undo: boolean, call: CallToCome): Promise<BeforeAsking["refusals"]> {
  const own = await openRunOf(call);
  if (!own.ok) return [];
  if (undo) return notStanding(of, own.value.run);
  const judged = await judgedApproval(of, own.value.run, { ...call, session: call.caller.session });
  return judged.is === "refused" ? judged.refusals : [];
}

export async function record(of: string, undo: boolean, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { run } = own.value;
  const direction = directionOf(called);
  if (!undo) return answerTo(of, "given", await giveApproval(of, run, { typed: null, direction }, { ...called, session: called.caller.session }));

  const refused = notStanding(of, run);
  if (refused.length > 0) return not(...refused);
  const added = await addAndRead(run, { kind: "approval-withdrawn", of, early: false, direction }, called);
  if (!added.ok) return not({ message: "approval-not-recorded", facts: { of, what: "taken-back", fault: added.error } });
  return added.value.counts ? did({ message: "approval-was-taken-back", facts: { of } }) : not(...notStanding(of, added.value.run));
}
/** The event before the call asked the principal, or the call would not be here. */
export function directionOf({ direction }: Pick<Called, "direction">): NonNullable<Called["direction"]> {
  if (direction === null) throw new Error("a call in the principal's name came without their yes");
  return direction;
}
export function answerTo(of: string, what: "given" | "raised", came: WhatCame): ToolAnswer {
  switch (came.is) {
    case "recorded": return did(...came.says);
    case "refused": return not(...came.says);
    case "used-already": return not({ message: "answer-used-already", facts: { of } });
    case "not-recorded": return not({ message: "approval-not-recorded", facts: { of, what, fault: came.fault } });
  }
}

// ---- a limit is raised

const TO_RAISE = [limitHasAValueToRaise, raiseGoesAboveTheLimit] as const;
export interface Raise {
  readonly allowance: AllowanceName;
  readonly to: number;
  /** The minutes it adds to the run. Null where the call names none. */
  readonly adds: number | null;
}
async function againstRaising({ allowance, to }: Raise, run: RunState, called: CallToCome): Promise<BeforeAsking["refusals"]> {
  const { allowances: approved } = await approvedHeader(await runUnderWay(run, called.caller.session, called.store));
  return consult(TO_RAISE, { allowance, to, approved, raised: run.allowances }, openedIn(TO_RAISE, called), "never");
}
/** The head of the plan as they approved it: a line somebody wrote since gives no limit. Where no copy was kept it is the plan as it stands. */
async function approvedHeader(under: RunUnderWay): Promise<PlanHeader> {
  const was = await approvedText(await documentToPut(PLAN, under));
  return was === null ? (await planUnderWay(under)).plan.header : soundOf(readPlan(documentOf(was))).header;
}
export async function beforeRaise(raise: Raise, call: CallToCome): Promise<BeforeAsking["refusals"]> {
  const own = await openRunOf(call);
  return own.ok ? againstRaising(raise, own.value.run, call) : [];
}
export async function raise(given: Raise, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { run } = own.value;
  const refused = await againstRaising(given, run, called);
  if (refused.length > 0) return not(...refused);
  return answerTo(given.allowance, "raised", await recordRaise(given, run, directionOf(called), { ...called, session: called.caller.session }));
}
/** Raises the limit and closes what was asked about it. A task held by another limit too is held again when it is next tried. */
export async function recordRaise({ allowance, to, adds }: Raise, run: RunState, direction: Direction, by: Parameters<typeof closeQuestions>[3]): Promise<WhatCame> {
  const fault = notKept(await addToRun(run.run, by.session, { kind: "allowance-raised", allowance, to, adds, direction }, by, by.call));
  if (fault !== null) return { is: "not-recorded", fault };
  const closed = await closeQuestions(({ is }) => (allowance === "review-passes" ? is === "review-passes" : allowance !== "live-spend" && is === "limit"), run, direction, by);
  return { is: "recorded", says: [{ message: "limit-was-raised", facts: { allowance, to, adds: adds ?? 0 } }, ...closed] };
}

// ---- one is shown

export async function show(of: string, called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const { run } = found.value;
  const under = await runUnderWay(run, called.caller.session, called.store);
  const doc = isDocumentName(of) ? await documentToPut(of, under) : null;
  const approval = doc?.approval ?? approvalIn(await approvalsOf(under, (await planUnderWay(under)).plan.header), of);
  const [at, commit] = approval.is === "absent" ? ["", ""] : [approval.given.at, approval.given.commit ?? ""];
  const state: Said = { message: "approval-state", facts: { of, is: approval.is, at, commit, early: run.approvals.some((one) => one.early && one.of === of), waits: putFor(of, run) !== null } };
  if (doc === null) return did(state);
  return doc.stands === null ? did(state, { message: "page-not-there", facts: { of: doc.of, files: doc.files } }) : did(state, ...await shownOf(doc));
}
