// How a plan differs from the one the principal approved, and what of that is theirs to approve again.
import type { TaskId } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import { ALLOWANCES } from "../../formats/documents/head.ts";
import { isCode } from "../plan/files.ts";
import { soundOf } from "../plan/reader.ts";
import type { PlanHeader, PlanReading, Task } from "../plan/types.ts";
import type { Allowance } from "../run/types.ts";
import { limitNow } from "./approvals.ts";
import type { PlanAmendment } from "./types.ts";

export interface ReadPlan {
  readonly digest: Digest;
  readonly reading: PlanReading;
}
/** The plan as the principal approved it, and as it stands now. */
export interface ChangedPlan {
  readonly approved: ReadPlan;
  readonly found: ReadPlan;
  /** Whether the project calls a path a test. A fix may bring its own test and change nothing that is released. */
  readonly isTest: (path: string) => boolean;
}

/** Whether two values of a plan hold the same, member by member, whatever order the members were written in. */
function isSame(one: unknown, other: unknown): boolean {
  if (typeof one !== "object" || one === null || typeof other !== "object" || other === null) return one === other;
  const [own, its] = [new Map<string, unknown>(Object.entries(one)), new Map<string, unknown>(Object.entries(other))];
  return own.size === its.size && [...own].every(([name, value]) => isSame(value, its.get(name)));
}

/** What the plan says of each task, by the task as it was written. A task with a fault is not read, so its faults stand for it, without the lines they are on. */
function saidOfTasks({ reading }: ReadPlan): ReadonlyMap<string, unknown> {
  const said = new Map<string, unknown>(soundOf(reading).tasks);
  for (const { in: where, why, found } of reading.valid ? [] : reading.faults) {
    if (where.part === "task") said.set(where.task, [said.get(where.task), where.column, why, found]);
  }
  return said;
}

/** What a task is to do. When it is done and how long it takes are the orchestrator's. */
const work = ({ does, kind, serves }: Task): unknown => [does, kind, serves];

export function amendmentOf({ approved, found, isTest }: ChangedPlan): PlanAmendment {
  const [before, now] = [soundOf(approved.reading), soundOf(found.reading)];
  const [was, is] = [saidOfTasks(approved), saidOfTasks(found)];
  const ids = [...new Set([...before.tasks.keys(), ...now.tasks.keys()])];
  const named = (which: (id: string) => boolean): readonly TaskId[] => ids.filter(which);
  const added = named((id) => !was.has(id));
  const removed = named((id) => !is.has(id));
  const changed = named((id) => was.has(id) && is.has(id) && !isSame(was.get(id), is.get(id)));
  const settings = Object.keys(before.header).filter((name): name is keyof PlanHeader => Object.hasOwn(now.header, name)).filter((name) => !isSame(before.header[name], now.header[name]));

  const files = new Set([...before.tasks.values()].flatMap((task) => task.files.map(({ path }) => path)));
  /** A task that writes what no approved task writes, or that is to do something else than was approved, changes what is released. */
  const changesTheRelease = (id: TaskId): boolean => {
    const [task, earlier] = [now.tasks.get(id), before.tasks.get(id)];
    if (task === undefined || (earlier !== undefined && !isSame(work(task), work(earlier)))) return true;
    return task.files.some((file) => isCode(file) && !isTest(file.path) && !files.has(file.path));
  };
  return {
    approved: approved.digest, found: found.digest, added, changed, removed, settings,
    asksApproval: settings.length > 0 || removed.length > 0 || [...added, ...changed].some(changesTheRelease),
  };
}

// ---- the limits it states

/** The limits a plan states: how far each thing may grow, and for each kind of task how many agents may be started after the first. */
export interface StatedLimits {
  readonly allowances: PlanHeader["allowances"];
  /** By the kind, each as the plan writes it. */
  readonly startsOfAKind: ReadonlyMap<string, number>;
}
export interface MovedLimit {
  readonly limit: string;
  /** Null where the plan does not state it. */
  readonly from: number | null;
  readonly to: number | null;
  /** The principal can raise an allowance while the run goes on, and no number of starts. */
  readonly mayBeRaised: boolean;
}
export interface LimitsOfAChange {
  readonly approved: StatedLimits;
  readonly found: StatedLimits;
  readonly raised: readonly Allowance[];
}
/** The limits that had a value and are stated otherwise now. One the approved plan left open may be stated: the approval of the change gives it. */
export function movedLimits({ approved, found, raised }: LimitsOfAChange): readonly MovedLimit[] {
  const allowances = ALLOWANCES.flatMap((allowance): readonly MovedLimit[] => {
    // No plan states how far a landing may grow.
    if (allowance === "landing-size") return [];
    const [from, to] = [approved.allowances[allowance], found.allowances[allowance]];
    return from === to || limitNow({ allowance, approved: approved.allowances, raised }) === null ? [] : [{ limit: allowance, from, to, mayBeRaised: true }];
  });
  const starts = [...approved.startsOfAKind].map(([limit, from]): MovedLimit => ({ limit, from, to: found.startsOfAKind.get(limit) ?? null, mayBeRaised: false }));
  return [...allowances, ...starts.filter(({ from, to }) => from !== to)];
}

// ---- its faults

/** A fault the checks of a plan find. */
export interface ShownFault {
  /** As the plan writes it. Null where it is of no one task. */
  readonly task: string | null;
  /** What was found, without the line it stands on, which every change above it moves. */
  readonly says: string;
}
export interface FaultsOfAChange {
  readonly found: readonly ShownFault[];
  readonly approved: readonly ShownFault[];
  readonly amendment: Pick<PlanAmendment, "added" | "changed">;
}
/** The faults the change answers for, and those the principal approved the plan with. A task that was touched answers for all of its own. */
export function faultsOfAChange({ found, approved, amendment }: FaultsOfAChange): { readonly own: readonly ShownFault[]; readonly approvedWith: readonly ShownFault[] } {
  const touched: ReadonlySet<string> = new Set([...amendment.added, ...amendment.changed]);
  const isOwn = ({ task, says }: ShownFault): boolean => (task !== null && touched.has(task)) || !approved.some((one) => one.task === task && one.says === says);
  return { own: found.filter(isOwn), approvedWith: found.filter((one) => !isOwn(one)) };
}
