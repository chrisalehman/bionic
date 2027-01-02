// The documents the principal approves, one at the end of each of the first steps: where each stands, what a yes to it is of, and what
// its checks say. They are asked before it is put to them and again before their yes is recorded, for the files may have changed between.
import { consult } from "../core/consult.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { type Digest, digestOf, digestOfValue } from "../core/text/digest.ts";
import { criteriaRows, standingTestNamedIn } from "../domain/plan/criteria.ts";
import {
  allowanceIsANumber, architectureIsCalled, architectureStatesItsParts, criterionNamesItsTest, decisionNamesWhatItServes, designHasItsTableOfTests, documentHasAGoal, namedTestStands,
  recordNamesItsDecision, requirementNamesItsIssues, requirementSaysWhereItComesFrom, rowNamesItsCriterion, settingChoiceIsRecorded,
} from "../domain/plan/document-rules.ts";
import {
  criterionSaysHowItIsTested, filesArePaths, fixesAreForecast, growthLimitIsStated, planHasCriteria, planHasItsTasks, questionsEndTheTask, reviewIsOneRoles, reviewLeavesItsFirstRecord,
  taskNamesItsRecords, taskSaysWhatItReuses, testsGrowWithAReason, waitOnASharedFileSaysWhy, walkIsPlanned,
} from "../domain/plan/task-rules.ts";
import type { Refusal } from "../domain/declared.ts";
import { APPROVED_AT, approvalIn } from "../domain/steps/approvals.ts";
import { type GivenOpinionOnAText, standingOpinion } from "../domain/steps/opinions.ts";
import { opinionsOn } from "../domain/steps/recorded-decisions.ts";
import type { Approval } from "../domain/steps/types.ts";
import { keepCopy, notKept } from "../formats/change.ts";
import { documentCopy } from "../formats/claims/document-copy.ts";
import type { WrittenDocument } from "../formats/documents/written-document.ts";
import { pathOf, read } from "../formats/format.ts";
import { bytesOf, readAnyText, textIn } from "../system/files.ts";
import { COMMANDS } from "../system/git.ts";
import { readKept, type Store } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";
import { known } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { why } from "./kept.ts";
import { designOf, documentAt, documentOf, listsOnPlan, planOfRun, pointedFrom } from "./plan-written.ts";
import { approvalsOf, documentsToApprove, type RunUnderWay, type StandingDocument } from "./run-read.ts";
import { heldAt, planUnderWay } from "./step-facts.ts";

/** What of a run is approved by a document of its own. */
export type DocumentName = (typeof APPROVED_AT)[keyof typeof APPROVED_AT];
const NAMES: readonly string[] = Object.values(APPROVED_AT);
export const isDocumentName = (name: string): name is DocumentName => NAMES.includes(name);

/** One of them as it stands, with the plan it belongs to. */
export interface DocumentToPut {
  readonly of: DocumentName;
  readonly approval: Approval;
  /** The files the principal is asked about. */
  readonly files: readonly string[];
  /** What of it is kept with their yes. */
  readonly stands: StandingDocument | null;
  /** Its text, which the checks read. For the configuration it is the plan, whose head says what was made of it. */
  readonly document: WrittenDocument;
  /** What their yes is bound to, as whoever asks later whether it stands reads it. A plan that holds its requirements or its design itself binds that yes to nothing. */
  readonly bound: readonly Digest[];
  /** Of every file the question names. Null where one cannot be read. */
  readonly digest: Digest | null;
  readonly plan: WrittenDocument;
  readonly design: WrittenDocument | null;
  readonly under: RunUnderWay;
}

export async function documentToPut(of: DocumentName, under: RunUnderWay): Promise<DocumentToPut> {
  const { begun } = under;
  const { document: plan, plan: written } = await planUnderWay(under);
  const pointsTo = (pointer: string): string => pointedFrom(pointer, { main: begun.project });
  const [all, approvals, design] = await Promise.all([documentsToApprove(under, written.header), approvalsOf(under, written), designOf(plan, begun.plan, pointsTo)]);
  const ofThePlan = all.get(APPROVED_AT[3]) ?? null;
  const own = all.get(of) ?? null;
  const pointer = of === APPROVED_AT[1] ? written.header.requirements : of === APPROVED_AT[2] ? written.header.design : null;
  // A plan of one task holds its requirements and its design itself where it names no page for them.
  const isInThePlan = pointer === null && (of === APPROVED_AT[1] || of === APPROVED_AT[2]);
  const stands = isInThePlan ? ofThePlan : own;
  // The configuration is asked about together with what the head of the plan makes of it.
  const asked = of === APPROVED_AT[0] ? [own, ofThePlan] : [stands];
  const texts = asked.flatMap((one) => (one === null ? [] : [digestOf(one.bytes)]));
  const [first] = texts;
  return {
    of, approval: approvalIn(approvals, of), files: asked.map((one) => one?.file ?? (pointer === null ? begun.plan : pointsTo(pointer))), stands,
    document: of === APPROVED_AT[0] ? plan : documentOf(stands === null ? "" : textIn(stands.bytes)),
    bound: own === null ? [] : [digestOf(own.bytes)],
    digest: texts.length < asked.length || first === undefined ? null : texts.length === 1 ? first : digestOfValue(texts), plan, design, under,
  };
}

// ---- its checks

const ON_THE_CONFIGURATION = [documentHasAGoal, architectureIsCalled] as const;
const ON_THE_CHOICES = [settingChoiceIsRecorded] as const;
const ON_REQUIREMENTS = [documentHasAGoal, requirementSaysWhereItComesFrom, requirementNamesItsIssues] as const;
const ON_A_DESIGN = [documentHasAGoal, decisionNamesWhatItServes, recordNamesItsDecision, designHasItsTableOfTests, rowNamesItsCriterion, criterionNamesItsTest] as const;
const ON_ITS_TESTS = [namedTestStands] as const;
const ON_ITS_ARCHITECTURE = [architectureStatesItsParts] as const;
const ON_A_PLAN = [
  documentHasAGoal, planHasItsTasks, allowanceIsANumber, walkIsPlanned, waitOnASharedFileSaysWhy, filesArePaths, taskSaysWhatItReuses, taskNamesItsRecords, reviewLeavesItsFirstRecord, reviewIsOneRoles,
  questionsEndTheTask, growthLimitIsStated, testsGrowWithAReason, fixesAreForecast,
] as const;
const ON_ITS_CRITERIA = [planHasCriteria, criterionSaysHowItIsTested] as const;

/** What its checks refuse it for. None of these can be overridden one by one: the principal lets through a document with its faults, or none. */
export async function faultsOf({ of, document, plan, design, under }: DocumentToPut): Promise<readonly Refusal[]> {
  const { begun } = under;
  const pointsTo = (pointer: string): string => pointedFrom(pointer, { main: begun.project });
  switch (of) {
    case "step0": {
      const { written, text } = await planUnderWay(under);
      const { choices } = await planOfRun({ file: begun.plan, document: written, present: text, at: begun.plan, pointsTo }, under.run);
      return [...consult(ON_THE_CONFIGURATION, { document }, [], "never"), ...consult(ON_THE_CHOICES, choices, [], "never")];
    }
    case "step1": return consult(ON_REQUIREMENTS, { document }, [], "never");
    case "step2": {
      const named = document.head.values.design;
      return [
        ...consult(ON_A_DESIGN, { document }, [], "never"), ...consult(ON_ITS_TESTS, { absent: await absentTests(document, begun.project) }, [], "never"),
        ...consult(ON_ITS_ARCHITECTURE, { plan, design: document, pointed: named === null ? null : await documentAt(pointsTo(named)) }, [], "never"),
      ];
    }
    case "plan": return faultsOfPlanText(document, design, under);
  }
}
/** The same of a text of the plan, which may be an earlier one. */
export async function faultsOfPlanText(document: WrittenDocument, design: WrittenDocument | null, { begun, run }: Pick<RunUnderWay, "begun" | "run">): Promise<readonly Refusal[]> {
  const pointsTo = (pointer: string): string => pointedFrom(pointer, { main: begun.project });
  const written = await planOfRun({ file: begun.plan, document, present: known(await readAnyText(begun.plan)), at: begun.plan, pointsTo }, run);
  const form = listsOnPlan(written, "never").map((asked) => asked()).find((refusals) => refusals.length > 0) ?? [];
  return [...form, ...consult(ON_A_PLAN, { document, reading: written.reading, adding: false }, [], "never"), ...consult(ON_ITS_CRITERIA, { plan: document, design }, [], "never")];
}

/** The tests a design says stand that the newest commit of the main checkout does not hold. */
async function absentTests(design: WrittenDocument, main: string): Promise<Parameters<typeof namedTestStands.decide>[0]["absent"]> {
  const named = criteriaRows(design).flatMap(({ criteria, cell }) => { const test = standingTestNamedIn(cell("test")); return criteria === null || test === null ? [] : [{ criterion: cell("criterion"), ...test }]; });
  if (named.length === 0) return [];
  const head = await ask(COMMANDS.commitAt(main, { name: "HEAD" }));
  if (head === null) throw new Error("git did not say at which commit the project stands");
  const isHeld = await heldAt(head, main, named);
  return named.filter((test) => !isHeld(test));
}

// ---- what a second opinion on a design is given on

/** A text the one who is asked is handed. */
export interface ReadText {
  readonly is: "design" | "design-pointed-to" | "requirements";
  readonly digest: Digest;
  readonly bytes: Uint8Array;
  readonly text: string;
}
const readText = (is: ReadText["is"], bytes: Uint8Array): ReadText => ({ is, digest: digestOf(bytes), bytes, text: textIn(bytes) });
/** The page of the design, the file it points to, and the requirements it is made from. */
export async function readWithADesign({ stands, document, plan, under: { begun } }: Pick<DocumentToPut, "stands" | "document" | "plan" | "under">): Promise<readonly ReadText[]> {
  const at = async (is: ReadText["is"], pointer: string | null): Promise<readonly ReadText[]> => {
    const text = pointer === null ? null : known(await readAnyText(pointedFrom(pointer, { main: begun.project })));
    return text === null ? [] : [readText(is, bytesOf(text))];
  };
  const own: readonly ReadText[] = stands === null ? [] : [readText("design", stands.bytes)];
  return [...own, ...await at("design-pointed-to", document.head.values.design ?? null), ...await at("requirements", plan.head.values.requirements ?? null)];
}

/** The second opinion that was given on these very texts. Null where none was. */
export const opinionOnADesign = async (doc: Parameters<typeof readWithADesign>[0] & Pick<DocumentToPut, "under">): Promise<GivenOpinionOnAText | null> =>
  standingOpinion(opinionsOn("design", doc.under.run), (await readWithADesign(doc)).map(({ digest }) => digest));

// ---- the copies

/** Keeps the bytes of a document under their digest. Gives why they could not be kept. */
export const keepDocument = async ({ bytes }: Pick<StandingDocument, "bytes">, working: Working): Promise<string | null> => notKept(await apply(keepCopy(documentCopy, bytes), working));
/** The document that was kept under this digest, and null where none was, or why it cannot be read. */
export async function copyKept(digest: Digest, store: Store): Promise<Result<Uint8Array | null, string>> {
  const copy = read(documentCopy, await readKept(pathOf(store.protected, documentCopy.place, { digest })), digest);
  return copy.ok ? succeeded(copy.value.found ? copy.value.value : null) : failed(why(copy.error));
}
/** What the text the principal approved is kept under. Null where they approved none. */
export const approvedDigest = ({ approval }: Pick<DocumentToPut, "approval">): Digest | null => (approval.is === "absent" ? null : approval.given.documents[0] ?? null);
/** The text the principal approved. Null where they approved none, or where no copy of it was kept. */
export async function approvedText(doc: Pick<DocumentToPut, "approval" | "under">): Promise<string | null> {
  const digest = approvedDigest(doc);
  const copy = digest === null ? succeeded(null) : await copyKept(digest, doc.under.store);
  if (!copy.ok) throw new Error(`the copy of the approved document cannot be read, so what changed is not known: ${copy.error}`);
  return copy.value === null ? null : textIn(copy.value);
}
