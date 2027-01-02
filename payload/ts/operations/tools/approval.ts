// What the tools on approvals do: one puts a document to the principal, and the others record what they answered, raise a limit on their
// word, and show how an approval stands.
import { consult } from "../../core/consult.ts";
import { changedLines } from "../../core/text/changed-lines.ts";
import type { RunState } from "../../domain/run/types.ts";
import {
  approvalIsAsked, approvalStandsAlready, approvalStandsToBeTakenBack, changedPlanIsApprovedAsAnAmendment, documentIsSoundBeforeItIsApproved,
} from "../../domain/steps/approval-rules.ts";
import { approvalIn, APPROVED_AT, stepThatEndsWith } from "../../domain/steps/approvals.ts";
import type { CodeToRead, GivenOpinionOnAText } from "../../domain/steps/opinions.ts";
import { replyThatApproves } from "../../domain/steps/principal-directions.ts";
import { notKept } from "../../formats/change.ts";
import { localMoment } from "../../system/clock.ts";
import { textIn } from "../../system/files.ts";
import { COMMANDS } from "../../system/git.ts";
import { approvalInAList, inWords, replyLineOf } from "../../messages/tell/approval.ts";
import { addAndRead } from "../added.ts";
import { approvedText, copyKept, type DocumentName, type DocumentToPut, documentToPut, isDocumentName, keepDocument, type ReadText, readWithADesign } from "../approved-documents.ts";
import { type BeforeAsking, type Called, type CallToCome, did, directed, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { factsOf } from "../document-facts.ts";
import { ask } from "../git-answers.ts";
import { secondOpinionOn } from "../opinions.ts";
import { commitOfOverrides as headOfTheRun } from "../overrides.ts";
import { changeOfPlan } from "../plan-change.ts";
import { closeQuestions, faultsAgainst, giveApproval, judgedApproval, putFor, unlessRead, type WhatCame } from "../approvals-given.ts";
import { putToPrincipal, questionOfApproval } from "../put-to-principal.ts";
import { againstRaising, type Raise, recordRaise } from "../raises.ts";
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
/** What no step ends with comes after every one that does. */
const stepOf = (of: string): number => stepThatEndsWith(of) ?? Infinity;
/** What a question for a change of each says it changes. */
const CHANGES = { step0: null, step1: "requirements", step2: "design", plan: "plan" } as const;

export async function request(of: DocumentName, { whole, keep, amend }: HowAsked, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { run } = own.value;
  const under = await runUnderWay(run, called.caller.session, called.store);
  const unread = unlessRead(under);
  if (unread !== null) return unread;
  const doc = await documentToPut(of, under);
  if (doc.stands === null || doc.digest === null) return not({ message: "page-not-there", facts: { of, files: doc.files } });
  if (amend !== null) return asAChange(doc, amend, called);

  const stands = consult(STANDS, doc.approval, [], "never");
  if (stands.length > 0) return did(...stands);
  if (doc.approval.is === "absent" && run.step > stepOf(of)) return did({ message: "approval-not-asked", facts: { of, step: run.step } });
  const against = [...consult(AS_A_CHANGE, { approval: doc.approval, amends: false }, openedIn(AS_A_CHANGE, called), "never"), ...await faultsAgainst(doc, called)];
  if (against.length > 0) return not(...against);
  const { refused, stands: opinion, says } = of === APPROVED_AT[2] ? await opinionOnTheDesign(doc, { whole, keep }, called) : { refused: false, stands: null, says: [] };
  return refused ? not(...says) : put(doc, { amends: doc.approval.is === "out-of-date", told: [...says, ...await shownOf(doc, opinion)] }, called);
}

/** What the principal reads of it: all of it the first time, and after they approved it what changed since. */
async function shownOf(doc: DocumentToPut, opinion: GivenOpinionOnAText | null = null): Promise<readonly Said[]> {
  const { of, approval } = doc;
  if (approval.is !== "out-of-date") return [await factsOf(doc, opinion)];
  const was = await approvedText(doc);
  return was === null ? [{ message: "no-approved-text-to-compare", facts: { of } }, await factsOf(doc, opinion)] : [{ message: "change-since-approval", facts: { of, lines: changedLines(was, textOf(doc)) } }];
}
const textOf = ({ stands }: DocumentToPut): string => stands === null ? "" : textIn(stands.bytes);

async function put(doc: DocumentToPut, { amends, told }: { readonly amends: boolean; readonly told: readonly Said[] }, called: Called): Promise<ToolAnswer> {
  const { of, approval, digest, files, under: { run } } = doc;
  const [question] = consult(ASKED, { approval, documents: files }, [], "never");
  if (digest === null || question === undefined) throw new Error("what stands approved was put to the principal again");
  const reply = replyThatApproves({ of });
  const asked = await putToPrincipal({
    question: questionOfApproval(of), about: { is: "approval", approval: of, changes: amends ? CHANGES[of] : null }, words: approvalInAList({ of, amends }), digest,
    replies: [reply], sentence: inWords(question), replyLine: replyLineOf({ reply }),
  }, run.run, called);
  if (!asked.ok) return not({ message: "approval-not-put", facts: { of, fault: asked.error } });
  // A later document is made of the earlier ones, so its question stands for theirs.
  const isEarlier = (one: string): boolean => stepOf(one) < stepOf(of);
  const closed = amends ? [] : await closeQuestions((about) => about.is === "approval" && isEarlier(about.approval), run, { ...called, session: called.caller.session, direction: null });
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

const joined = (texts: readonly string[]): string => texts.map((text) => text.replace(/\n+$/, "")).join("\n\n");
/** At the head of the working branch, and before there is one at the commit of the main checkout. */
async function codeAsItStands(under: RunUnderWay): Promise<CodeToRead | null> {
  const { project } = under.begun;
  const commit = await headOfTheRun(under) ?? await ask(COMMANDS.commitAt(project, { name: "HEAD" }));
  return commit === null ? null : { project, commit };
}

interface OpinionHad {
  readonly refused: boolean;
  readonly stands: GivenOpinionOnAText | null;
  readonly says: readonly Said[];
}
async function opinionOnTheDesign(doc: DocumentToPut, { whole, keep }: Pick<HowAsked, "whole" | "keep">, called: Called): Promise<OpinionHad> {
  const { under } = doc;
  const read = await readWithADesign(doc);
  const textsOf = (...kinds: readonly ReadText["is"][]): readonly string[] => read.filter(({ is }) => kinds.includes(is)).map(({ text }) => text);
  // All the texts an opinion was given on are kept as they were read, for the next question to be about what changed since.
  const before = new Map<string, string>();
  for (const { asked: { opinion, question, documents } } of under.run.opinions) {
    if (question !== "design") continue;
    const copies = await Promise.all(documents.map((digest) => copyKept(digest, called.store)));
    const texts = copies.flatMap((copy) => (copy.ok && copy.value !== null ? [textIn(copy.value)] : []));
    if (texts.length === documents.length) before.set(opinion, joined(texts));
  }
  const given = await secondOpinionOn({
    of: "design", documents: read.map(({ digest }) => digest), whole, keep, isKept: (one) => before.has(one),
    question: async (wanted) => ({
      of: "design", design: joined(textsOf("design", "design-pointed-to")), requirements: textsOf("requirements")[0] ?? null, code: await codeAsItStands(under),
      change: wanted.ask === "whole" ? null : {
        changed: changedLines(before.get(wanted.since.opinion) ?? "", joined(read.map(({ text }) => text))), open: wanted.open?.reason ?? null,
        kept: wanted.kept.map(({ reason, keptBecause }) => ({ objection: reason, because: keptBecause ?? "" })),
      },
    }),
  }, under.run, called, called.ask);
  if (!given.ok) return { refused: true, stands: null, says: [{ message: "approval-not-put", facts: { of: doc.of, fault: given.error } }] };
  const { stands, says } = given.value;
  const kept = stands === null || stands.result === "no-answer" ? [] : await Promise.all(read.map((one) => keepDocument(one, called)));
  const unkept = kept.find((fault) => fault !== null) ?? null;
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
  const direction = directed(called);
  const unread = undo ? null : unlessRead(await runUnderWay(run, called.caller.session, called.store));
  if (unread !== null) return unread;
  if (!undo) return answerTo(of, "given", await giveApproval(of, run, { typed: null, direction }, { ...called, session: called.caller.session }));

  const refused = notStanding(of, run);
  if (refused.length > 0) return not(...refused);
  const added = await addAndRead(run, { kind: "approval-withdrawn", of, early: false, direction }, called);
  if (!added.ok) return not({ message: "approval-not-recorded", facts: { of, what: "taken-back", fault: added.error } });
  return added.value.counts ? did({ message: "approval-was-taken-back", facts: { of } }) : not(...notStanding(of, added.value.run));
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

export async function beforeRaise(raise: Raise, call: CallToCome): Promise<BeforeAsking["refusals"]> {
  const own = await openRunOf(call);
  return own.ok ? againstRaising(raise, own.value.run, { ...call, session: call.caller.session }) : [];
}
export async function raise(given: Raise, called: Called): Promise<ToolAnswer> {
  const own = await openRunOf(called);
  if (!own.ok) return own.error;
  const { run } = own.value;
  const by = { ...called, session: called.caller.session };
  const refused = await againstRaising(given, run, by);
  if (refused.length > 0) return not(...refused);
  return answerTo(given.allowance, "raised", await recordRaise(given, run, directed(called), by));
}

// ---- one is shown

export async function show(of: string, called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const { run } = found.value;
  const under = await runUnderWay(run, called.caller.session, called.store);
  const unread = unlessRead(under);
  if (unread !== null) return unread;
  const doc = isDocumentName(of) ? await documentToPut(of, under) : null;
  const approval = doc?.approval ?? approvalIn(await approvalsOf(under, (await planUnderWay(under)).plan), of);
  const [at, commit] = approval.is === "absent" ? ["", ""] : [localMoment(approval.given.at), approval.given.commit ?? ""];
  const state: Said = { message: "approval-state", facts: { of, is: approval.is, at, commit, early: approval.is === "absent" ? run.approvals.some((one) => one.early && one.of === of) : approval.given.early, waits: putFor(of, run) !== null } };
  if (doc === null) return did(state);
  return doc.stands === null ? did(state, { message: "page-not-there", facts: { of: doc.of, files: doc.files } }) : did(state, ...await shownOf(doc));
}
