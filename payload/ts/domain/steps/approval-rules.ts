// The rules on what the principal approves: when it may be asked, what their yes is of, when it counts, and how it is taken back.
import type { Id } from "../../core/ids.ts";
import { asks, chooses, refuses, tells } from "../../core/rule.ts";
import type { Digest } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import type { SaidIn } from "../../core/consult.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import type { TestTier } from "../evidence/types.ts";
import type { GivenApproval, SettingChoice } from "../run/types.ts";
import { type ApprovalInRun, approvalThatCounts, type ApprovalWaitedFor, APPROVED_AT, limitNow, type LimitInRun, PLAN } from "./approvals.ts";
import type { conditionRules } from "./condition-rules.ts";
import type { Approval } from "./types.ts";

export const stateOfAnApproval = chooses({
  name: "state-of-an-approval",
  decides: "An approval stands while each document it was given for is as it was then. A document that was changed, taken away or added ends it. Where it was not given, an early approval counts for it while each task that waits for it is one the early one was given for, in the same words.",
  appliesTo: "tool",
  decide: (one: ApprovalWaitedFor): Approval => approvalThatCounts(one),
});

// ---- asking for it

export const approvalIsAsked = asks({
  name: "approval-is-asked",
  decides: "What a step or a task waits for is put to the principal as one question, which says whether it is a first approval or a change to what they approved. What stands approved is not asked again.",
  appliesTo: "tool",
  decide: ({ approval, documents }: { readonly approval: Approval; readonly documents: readonly string[] }): { readonly of: string; readonly amends: boolean; readonly documents: readonly string[] } | null =>
    approval.is === "standing" ? null : { of: approval.of, amends: approval.is === "out-of-date", documents },
});

export const documentIsSoundBeforeItIsApproved = refuses({
  name: "document-is-sound-before-it-is-approved",
  decides: "A document is put to the principal, and their yes to it recorded, only where the checks of that document find no fault in it.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: ["faults"],
  /** Each fault is given in the words of the check that found it. Most of the checks let nobody pass them one by one: the principal lets the document through with its faults, or not. */
  decide: ({ of, faults }: { readonly of: string; readonly faults: readonly string[] }): { readonly of: string; readonly faults: readonly string[] } | null => (faults.length > 0 ? { of, faults } : null),
});

// ---- recording it

/** What was put to the principal, and the same as it stands now. */
export interface PutToThePrincipal {
  readonly of: string;
  /** Of every document and value the question named. Null where no question for it waits. */
  readonly put: Digest | null;
  /** Null where it can no longer be read. */
  readonly now: Digest | null;
}
export const approvalAnswersARequest = refuses({
  name: "approval-answers-a-request",
  decides: "An approval is recorded only as the answer to a question that was put to the principal and waits for them.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, put }: PutToThePrincipal): { readonly of: string } | null => (put === null ? { of } : null),
});
export const approvalIsOfWhatWasPut = refuses({
  name: "approval-is-of-what-was-put",
  decides: "A yes counts for the documents the principal was shown. Once one of them changed it is put again, and no yes to the other text is recorded.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ of, put, now }: PutToThePrincipal): { readonly of: string } | null => (put === null || put === now ? null : { of }),
});

export const changedPlanIsApprovedAsAnAmendment = refuses({
  name: "changed-plan-is-approved-as-an-amendment",
  decides: "A plan that changed after the principal approved it is approved again only as an amendment, which shows them what changed.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: ["changed"],
  decide: ({ approval, amends }: { readonly approval: Approval; readonly amends: boolean }): { readonly changed: number } | null =>
    approval.of === PLAN && approval.is === "out-of-date" && !amends ? { changed: approval.changed.length } : null,
});

const isOfDocuments = (given: GivenApproval): boolean => given.documents.length > 0;
export const approvalStandsAlready = tells({
  name: "approval-stands-already",
  decides: "Where the documents are as the principal approved them, a second approval records nothing, and the agent is told that the first one stands.",
  appliesTo: "tool",
  decide: (approval: Approval): { readonly of: string } | null => (approval.is === "standing" && isOfDocuments(approval.given) ? { of: approval.of } : null),
});
export const approvalIsGivenOnceAtACommit = refuses({
  name: "approval-is-given-once-at-a-commit",
  decides: "An approval of no document goes by the commit the working branch stood at, and is given once at each: again at a later one, and not where the plan names no branch to read a commit from.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ approval, at, head }: {
    readonly approval: Approval;
    /** The commit the standing one was given at. Null where it says none. */
    readonly at: Id<"commit"> | null;
    /** The commit the working branch stands at. Null where there is none. */
    readonly head: Id<"commit"> | null;
  }): { readonly of: string; readonly head: string } | null =>
    approval.is !== "standing" || isOfDocuments(approval.given) || (head !== null && head !== at) ? null : { of: approval.of, head: head ?? "" },
});

const OF_THE_STEPS: ReadonlySet<string> = new Set(Object.values(APPROVED_AT));
export const approvalIsWaitedFor = refuses({
  name: "approval-is-waited-for",
  decides: "An approval has the name of something that waits for it: a document of the first steps, or what a task of the plan names. Under any other name it would let nothing go on.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ of, waitedFor }: { readonly of: string; readonly waitedFor: readonly string[] }): { readonly of: string; readonly waitedFor: readonly string[] } | null =>
    OF_THE_STEPS.has(of) || waitedFor.includes(of) ? null : { of, waitedFor },
});

export const principalConfirmsWhatAPersonSees = refuses({
  name: "principal-confirms-what-a-person-sees",
  decides: "The principal confirms a criterion only where a person is to see it. Any other is shown by a test or a walk, and a review or a waiver says the rest.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ criterion, tier }: { readonly criterion: string; readonly tier: TestTier }): { readonly criterion: string; readonly tier: TestTier } | null => (tier === "human" ? null : { criterion, tier }),
});

// ---- taking it back

export const approvalStandsToBeTakenBack = refuses({
  name: "approval-stands-to-be-taken-back",
  decides: "An approval is taken back only where it was given.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ of, given }: Omit<ApprovalInRun, "now">): { readonly of: string; readonly standing: readonly string[] } | null =>
    given.some((one) => one.of === of) ? null : { of, standing: [...new Set(given.map((one) => one.of))].toSorted(byBytes) },
});
export const settingChoiceStandsToBeTakenBack = refuses({
  name: "setting-choice-stands-to-be-taken-back",
  decides: "The principal's choice of a setting is taken back only where they made one.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ setting, choices }: { readonly setting: string; readonly choices: readonly SettingChoice[] }): { readonly setting: string; readonly standing: readonly string[] } | null =>
    choices.some((one) => one.setting === setting) ? null : { setting, standing: choices.map((one) => one.setting).toSorted(byBytes) },
});

// ---- raising a limit

export interface RaisedLimit extends LimitInRun {
  readonly to: number;
}
export const limitHasAValueToRaise = refuses({
  name: "limit-has-a-value-to-raise",
  decides: "A limit is raised only from the value the approved plan or an earlier raise gives it. A plan that does not speak of the passes of a review grants none, which may be raised. How far a landing may grow is the one limit no plan states, so the principal's first word gives it.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ to: _, ...limit }: RaisedLimit): { readonly allowance: string } | null => (limit.allowance !== "landing-size" && limitNow(limit) === null ? { allowance: limit.allowance } : null),
});
export const raiseGoesAboveTheLimit = refuses({
  name: "raise-goes-above-the-limit",
  decides: "A raise goes above what the limit stands at.",
  appliesTo: "tool",
  override: "allowed",
  measuredAfresh: [],
  decide: ({ to, ...limit }: RaisedLimit): { readonly allowance: string; readonly now: number; readonly to: number } | null => {
    const now = limitNow(limit);
    return now === null || to > now ? null : { allowance: limit.allowance, now, to };
  },
});

// ---- putting a release to the principal

type SaidOfAStep = SaidIn<typeof conditionRules>;
/**
 * Whether what a step asks for is settled by what the principal is shown with the release: a criterion they confirm, rule on or waive, a
 * failed review or test run they release over, and the approval itself. What was never read or run has nothing to show them.
 */
function isSettledWithTheRelease(said: SaidOfAStep): boolean {
  switch (said.rule) {
    case "version-is-approved-for-release": case "criterion-is-seen-by-the-principal": case "criterion-has-the-word-it-owes": return true;
    case "criterion-has-its-evidence": return said.facts.fileGone.length === 0;
    case "step-has-its-reviews": return said.facts.notRead.length + said.facts.notCovered.length + said.facts.notChecked.length === 0;
    case "step-has-its-full-test-run": return said.facts.why !== "never-run";
    default: return false;
  }
}

/** What may still hold a version back before the principal is asked for its release. */
export interface ReleaseToBePut {
  /** The reviewing agents at work. */
  readonly reviewers: readonly string[];
  /** The tasks that review what landed after the release was written, and whose review is not recorded. */
  readonly unrecorded: readonly string[];
  /** The questions of the reviews that were not read up to the version, or of which that cannot be told. */
  readonly unread: readonly ReviewQuestion[];
  /** The questions whose review failed and which work of an agent can still pass. */
  readonly mending: readonly ReviewQuestion[];
  /** What the conditions of the last three steps before the close refuse now. */
  readonly refused: readonly SaidOfAStep[];
}
export const releaseIsPutOnceOnlyThePrincipalHoldsIt = refuses({
  name: "release-is-put-once-only-the-principal-holds-it",
  decides: "A release is put to the principal only once nothing but their word holds it: no reviewer is at work, every review is recorded and read up to the version, and each step before the close asks for nothing more than they can settle there.",
  appliesTo: "tool",
  override: "never",
  measuredAfresh: [],
  decide: ({ reviewers, unrecorded, unread, mending, refused }: ReleaseToBePut): {
    readonly why: "reviewer-at-work" | "review-not-recorded" | "question-not-read" | "work-can-pass-a-review" | "step-asks-for-more"; readonly of: readonly string[];
  } | null => {
    const more = [...new Set(refused.filter((said) => !isSettledWithTheRelease(said)).map(({ rule }) => rule))];
    const held = ([
      ["reviewer-at-work", reviewers], ["review-not-recorded", unrecorded], ["question-not-read", unread], ["work-can-pass-a-review", mending], ["step-asks-for-more", more],
    ] as const).find(([, of]) => of.length > 0);
    return held === undefined ? null : { why: held[0], of: held[1] };
  },
});

export const approvalRules = [
  stateOfAnApproval, approvalIsAsked, documentIsSoundBeforeItIsApproved,
  approvalAnswersARequest, approvalIsOfWhatWasPut, changedPlanIsApprovedAsAnAmendment, approvalStandsAlready, approvalIsGivenOnceAtACommit, approvalIsWaitedFor, principalConfirmsWhatAPersonSees,
  approvalStandsToBeTakenBack, settingChoiceStandsToBeTakenBack, limitHasAValueToRaise, raiseGoesAboveTheLimit,
  releaseIsPutOnceOnlyThePrincipalHoldsIt,
] as const;
