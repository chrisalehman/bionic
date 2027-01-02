// What the principal approved and whether it still counts, and what a limit of the plan stands at. An approval is of documents as they
// stood when it was given, so only the digests of those documents say whether it stands.
import { type Digest, digestOfValue } from "../../core/text/digest.ts";
import { PLAN, RELEASE } from "../plan/steps.ts";
import type { AllowanceName, Plan, PlanHeader, Step, Task } from "../plan/types.ts";
import type { Allowance, EarlyApproval, GivenApproval } from "../run/types.ts";
import { isDecisionNumber } from "./decisions.ts";
import type { Approval } from "./types.ts";

/** What is approved at the end of each of the first steps, by the name its approval has. */
export const APPROVED_AT = { 0: "step0", 1: "step1", 2: "step2", 3: PLAN } as const satisfies { readonly [At in Step]?: string };
export { PLAN, RELEASE };

const isEarly = (given: GivenApproval): given is EarlyApproval => given.early;
/** The approval of this name as it was given last, whether or not it still stands. An early one is another. */
export const latestApproval = (given: readonly GivenApproval[], of: string): GivenApproval | null => given.findLast((one) => one.of === of && !isEarly(one)) ?? null;

/** What may be asked of the approvals of a run. */
export interface ApprovalInRun {
  readonly of: string;
  /** Those of the run that stand in its record, early ones among them. */
  readonly given: readonly GivenApproval[];
  /** Each document it is given for, as it stands now. None for an approval that is of no document. */
  readonly now: readonly Digest[];
}

/**
 * An early approval is none: it is a yes to what is not there yet, and the approval it allows is given when that is. A document that was
 * taken away or came new is a change as much as one that was written over, so each digest that only one side has is one.
 */
export function approvalOf({ of, given, now }: ApprovalInRun): Approval {
  const latest = latestApproval(given, of);
  if (latest === null) return { is: "absent", of };
  const changed = [...latest.documents.filter((one) => !now.includes(one)), ...now.filter((one) => !latest.documents.includes(one))];
  return changed.length === 0 ? { is: "standing", of, given: latest } : { is: "out-of-date", of, given: latest, changed };
}

/** What a list of approvals holds of one. What it does not hold was not given. */
export const approvalIn = (approvals: readonly Approval[], of: string): Approval => approvals.find((one) => one.of === of) ?? { is: "absent", of };

// ---- what an early approval is of

/** The tasks of the plan whose own cell names this approval. Those that are over count too: what one of them said may be done again. */
export const tasksWaitingFor = (of: string, { tasks }: Pick<Plan, "tasks">): readonly Task[] =>
  [...tasks.values()].filter(({ needs }) => needs.some((need) => need.on === "approval" && need.name === of));
/** Each name that a task of the plan waits for an approval by, once. */
export const approvalsWaitedFor = ({ tasks }: Pick<Plan, "tasks">): readonly string[] =>
  [...new Set([...tasks.values()].flatMap(({ needs }) => needs.flatMap((need) => (need.on === "approval" ? [need.name] : []))))];
/** What a task is told to do and may write, with its id: another task in the same words is another one. Its size and what it serves change nothing of that. */
export const textOfTask = ({ id, step, kind, does, needs, files }: Task): Digest =>
  digestOfValue({ id, step, kind, does, needs: needs.map((one) => ({ ...one })), files: files.map((one) => ({ ...one })) });

/**
 * Those of them that only a yes to their name gives. A document of the first steps is approved as it stands, and a decision by the ruling
 * on it.
 */
export function approvalsByName(plan: Pick<Plan, "tasks">): readonly string[] {
  const own: readonly string[] = Object.values(APPROVED_AT);
  return approvalsWaitedFor(plan).filter((name) => !own.includes(name) && !isDecisionNumber(name));
}

/** A limit, the plan as it was approved, and what was raised since. */
export interface LimitInRun {
  readonly allowance: AllowanceName;
  readonly approved: PlanHeader["allowances"];
  readonly raised: readonly Allowance[];
}
/** What a limit stands at. Null where neither the approved plan nor a raise gives it a value, and then nothing is known of it. */
export function limitNow({ allowance, approved, raised }: LimitInRun): number | null {
  const latest = raised.findLast((one) => one.allowance === allowance);
  if (latest !== undefined) return latest.to;
  // The plan never states how far a landing may grow. Where it says nothing of the passes of a review it grants none, which is a number.
  return allowance === "landing-size" ? null : approved[allowance] ?? (allowance === "review-passes" ? 0 : null);
}
