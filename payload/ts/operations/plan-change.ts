// A change to the plan the principal approved: what it is made of, what the checks say of it against the plan they approved, and whether it
// may be put to them. It is asked before the change is put and again before their yes to it is recorded.
import { consult } from "../core/consult.ts";
import type { FactsShape } from "../core/rule.ts";
import { digestOf } from "../core/text/digest.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { matching } from "../domain/plan/files.ts";
import { readPlan } from "../domain/plan/reader.ts";
import { soundOf } from "../domain/plan/reader.ts";
import { type FaultsOfAChange, faultsOfAChange, type LimitsOfAChange, limitsStated, type ShownFault } from "../domain/steps/amendment.ts";
import { amendmentChangesThePlan, amendmentMovesNoLimit, amendmentOfAPlan, faultWasApprovedAlready, onlyAnApprovedPlanIsAmended } from "../domain/steps/amendment-rules.ts";
import { documentIsSoundBeforeItIsApproved } from "../domain/steps/approval-rules.ts";
import type { PlanAmendment } from "../domain/steps/types.ts";
import { wordingToKeep } from "../messages/tell/before-shell-command.ts";
import { bytesOf } from "../system/files.ts";
import { approvedText, type DocumentToPut, faultsOf, faultsOfPlanText } from "./approved-documents.ts";
import { documentOf } from "./plan-written.ts";

export interface PlanChange {
  /** The plan as they approved it. Null where no copy of it was kept. */
  readonly approved: string | null;
  /** How the two differ. Null where the approved one is not there to compare. */
  readonly amendment: PlanAmendment | null;
  readonly refusals: readonly Refusal[];
  readonly says: readonly AddedContext[];
}

const ON_THE_CHANGE = [onlyAnApprovedPlanIsAmended, amendmentChangesThePlan] as const;
const ON_ITS_FAULTS = [documentIsSoundBeforeItIsApproved] as const;
const ON_ITS_LIMITS = [amendmentMovesNoLimit] as const;
const TOLD = [faultWasApprovedAlready] as const;

/** `opened` are the refusals of the one that lets a document through with its faults. */
export async function changeOfPlan(doc: DocumentToPut, opened: Parameters<typeof consult<Parameters<typeof documentIsSoundBeforeItIsApproved.consult>[0], typeof ON_ITS_FAULTS>>[2]): Promise<PlanChange> {
  const { approval, document, design, plan, under } = doc;
  const [digest] = approval.is === "absent" ? [] : approval.given.documents;
  const notAChange = consult(ON_THE_CHANGE, { approval }, [], "never");
  const approved = await approvedText(doc);
  if (notAChange.length > 0) return { approved, amendment: null, refusals: notAChange, says: [] };

  const before = approved === null ? null : documentOf(approved);
  const reading = readPlan(document);
  const patterns = (under.configuration.values["test-files"] ?? []).map(matching);
  const amendment = before === null || digest === undefined ? null : amendmentOfAPlan.decide({
    approved: { digest, reading: readPlan(before) }, found: { digest: digestOf(doc.stands?.bytes ?? bytesOf("")), reading }, isTest: (path) => patterns.some((one) => one.test(path)),
  });
  const found = await faultsOf(doc);
  const faults: FaultsOfAChange = { found: found.flatMap(shownFaults), approved: before === null ? [] : (await faultsOfPlanText(before, design, under)).flatMap(shownFaults), amendment: amendment ?? { added: [], changed: [] } };
  const { own } = faultsOfAChange(faults);
  const its = found.filter((one) => shownFaults(one).some((fault) => own.some((each) => each.task === fault.task && each.says === fault.says)));
  const limits: LimitsOfAChange | null = before === null ? null : { approved: limitsStated(before, soundOf(readPlan(before)).header), found: limitsStated(plan, soundOf(reading).header), raised: under.run.allowances };
  return {
    approved, amendment,
    refusals: [
      ...consult(ON_ITS_FAULTS, { of: doc.of, faults: its.map((fault) => wordingToKeep(fault)) }, opened, "never"),
      ...(limits === null ? [] : consult(ON_ITS_LIMITS, limits, [], "never")),
    ],
    says: consult(TOLD, faults, [], "never"),
  };
}

const isList = (fact: FactsShape[string]): fact is readonly string[] => typeof fact === "object";
/** What a check found, task by task where it says so: of each, what it has in the same place of its other lists. */
function shownFaults(refusal: Refusal): readonly ShownFault[] {
  const facts: FactsShape = refusal.facts;
  const { tasks } = facts;
  if (tasks === undefined || !isList(tasks)) return [{ task: null, says: wordingToKeep(refusal) }];
  const beside = Object.entries(facts).flatMap(([name, list]) => (name !== "tasks" && isList(list) && list.length === tasks.length ? [list] : []));
  return tasks.map((task, at) => ({ task, says: [refusal.rule, ...beside.map((list) => list[at] ?? "")].join(" ") }));
}
