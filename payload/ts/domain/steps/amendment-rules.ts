// The rules on changing a plan the principal approved.
import { chooses, refuses, tells } from "../../core/rule.ts";
import { amendmentOf, type ChangedPlan, type FaultsOfAChange, faultsOfAChange, type LimitsOfAChange, movedLimits } from "./amendment.ts";
import type { Approval, PlanAmendment } from "./types.ts";

export const amendmentOfAPlan = chooses({
  name: "amendment-of-a-plan",
  decides: "A change to the approved plan is the principal's to approve where it changes a setting, drops a task, changes what a task is to do, lets a task start without an approval or anything else it waited for, or has a task write code that no approved task writes. What only changes how the approved work is done is the orchestrator's.",
  appliesTo: "tool",
  decide: (change: ChangedPlan): PlanAmendment => amendmentOf(change),
});

/** A change to the plan that is to be put to the principal, and their approval of the plan. */
interface ToBeAmended {
  readonly approval: Approval;
}
export const onlyAnApprovedPlanIsAmended = refuses({
  name: "only-an-approved-plan-is-amended",
  decides: "A change to the plan is put to the principal only where they approved the plan. Before that the whole plan is what they are asked about.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ approval }: ToBeAmended): { readonly of: string } | null => (approval.is === "absent" ? { of: approval.of } : null),
});
export const amendmentChangesThePlan = refuses({
  name: "amendment-changes-the-plan",
  decides: "A change is put to the principal only where the plan differs from what they approved.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ approval }: ToBeAmended): { readonly of: string } | null => (approval.is === "standing" ? { of: approval.of } : null),
});

export const amendmentMovesNoLimit = refuses({
  name: "amendment-moves-no-limit",
  decides: "A change to the plan leaves every limit the approved plan states as it was: an allowance goes up only by the principal's own yes to that raise, and the ceiling of the starts not at all while the run goes on. A limit the plan did not state may be added.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (change: LimitsOfAChange): { /** Those the principal can raise. */ readonly raisable: readonly string[]; readonly fixed: readonly string[] } | null => {
    const moved = movedLimits(change);
    const names = (mayBeRaised: boolean): readonly string[] => moved.filter((one) => one.mayBeRaised === mayBeRaised).map(({ limit }) => limit);
    return moved.length === 0 ? null : { raisable: names(true), fixed: names(false) };
  },
});

export const faultWasApprovedAlready = tells({
  name: "fault-was-approved-already",
  decides: "A fault the approved plan had already does not hold a change back where the change did not touch its task, and the agent is told of it.",
  appliesTo: "tool",
  decide: (change: FaultsOfAChange): { readonly faults: readonly string[] } | null => {
    const { approvedWith } = faultsOfAChange(change);
    return approvedWith.length === 0 ? null : { faults: approvedWith.map(({ task, says }) => (task === null ? says : `${task}: ${says}`)) };
  },
});

export const amendmentRules = [amendmentOfAPlan, onlyAnApprovedPlanIsAmended, amendmentChangesThePlan, amendmentMovesNoLimit, faultWasApprovedAlready] as const;
