// Which tasks of a run may start, and in what order: what each task that did not start still waits for, and, of those that wait for
// nothing, which comes first. It is a function of the plan and of what was read of the run. What another rule decides, such as whether an
// approval holds or a test run keeps agents from starting, is handed in.
import type { DecisionId, TaskId } from "../../core/ids.ts";
import { endNumber } from "../../core/text/numbers.ts";
import { secondsOf } from "../../core/time.ts";
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import type { QuestionState } from "../evidence/reviews.ts";
import { type HeadState, isPassedOrReleasedOver } from "../evidence/test-runs.ts";
import { unmergeableOf, writesCode } from "../plan/files.ts";
import { questionsOf } from "../plan/readers.ts";
import { isBuilding, PLAN, RELEASE } from "../plan/steps.ts";
import type { Plan, ReviewQuestion, Task } from "../plan/types.ts";
import { isRelease, type Wait, waitsOf } from "../plan/waits.ts";
import type { RunState } from "../run/types.ts";
import type { TaskStart, TaskWait } from "./types.ts";

/** Where a question of the reviews stands, as far as a start turns on it. `not-known`: it was read, and what that came to could not be told. */
export type QuestionNow = Without<QuestionState, "by" | "after"> | { readonly is: "not-known" };
type Without<State, Member extends PropertyKey> = State extends unknown ? Omit<State, Member> : never;

/** A run at the moment its tasks are put in order. */
export interface RunAtAStart {
  readonly plan: Plan;
  readonly run: Pick<RunState, "step" | "halt" | "tasks" | "reviews">;
  /** The tasks an open agent entry names. Each has started, though the run's record may not say so yet. */
  readonly withAnAgent: ReadonlySet<TaskId>;
  /** The tasks that write prose alone, which no review reads as code. The project's configuration says what is prose. */
  readonly ofProse: ReadonlySet<TaskId>;
  /** The names of the approvals that hold. */
  readonly approved: ReadonlySet<string>;
  /** A question that is not in it was not read. */
  readonly questions: ReadonlyMap<ReviewQuestion, QuestionNow>;
  /** What the full test runs say of the working branch's head. */
  readonly head: HeadState["is"];
  /** Whether the rule on a full test run that is due or under way keeps every agent from starting now. */
  readonly isHeldByATestRun: boolean;
  /** The decisions that wait for a ruling, and the tasks each holds. */
  readonly decisions: readonly { readonly decision: DecisionId; readonly holds: readonly TaskId[] }[];
}

// ---- how far a task is

type Stage = "pending" | "at-work" | "over";
/** A review is read again each time it is owed, so it is at work only until what it was started for stands in the record. */
function stageOf(task: Task, { run, withAnAgent }: RunAtAStart): Stage {
  const state = run.tasks.get(task.id) ?? { is: "pending" };
  if (state.is === "landed" || state.is === "dropped") return "over";
  if (withAnAgent.has(task.id)) return "at-work";
  if (state.is === "pending") return "pending";
  const isRecorded = (question: ReviewQuestion): boolean => run.reviews.some((one) => one.question === question && secondsOf(one.at) > secondsOf(state.started.at));
  return task.kind === "review" && questionsOf(task).every(isRecorded) ? "pending" : "at-work";
}

type Review = Extract<Task, { readonly kind: "review" }>;

// ---- what a task waits for

interface StillWaiting {
  readonly stages: ReadonlyMap<TaskId, Stage>;
  /** Of each task that is not over. */
  readonly waits: ReadonlyMap<TaskId, readonly TaskWait[]>;
}
function stillWaitedFor(at: RunAtAStart): StillWaiting {
  const { plan, run, ofProse, approved, questions, head, isHeldByATestRun, decisions } = at;
  const all = [...plan.tasks.values()];
  const planned = waitsOf(plan);
  const stages = new Map(all.map((task) => [task.id, stageOf(task, at)]));
  const isOpen = (id: TaskId): boolean => stages.get(id) !== "over";
  const workHasBegun = isBuilding({ step: run.step, planIsApproved: approved.has(PLAN) });
  const hasRelease = all.some((task) => isRelease(task) && run.tasks.get(task.id)?.is !== "dropped");

  const now = (question: ReviewQuestion): QuestionNow => questions.get(question) ?? { is: "not-read" };
  const isRead = (question: ReviewQuestion): boolean => now(question).is !== "not-read";
  const owesAReading = (question: ReviewQuestion): boolean => {
    const one = now(question);
    return one.is === "not-read" || (one.is === "failing" ? one.waits === "confirming-reading" : one.is === "not-covered" && one.owes === "reading");
  };
  /** A reading is owed, or nobody knows that none is. */
  const holdsCode = (question: ReviewQuestion): boolean => owesAReading(question) || now(question).is === "not-known";
  const wasRead = (task: Review): boolean => (task.questions === null ? REVIEW_QUESTIONS.some(isRead) : task.questions.every(isRead));
  /** Every question of it was read, and nothing of them is to be read again, so it starts no more until more code lands. */
  const isIdle = (task: Review): boolean => stages.get(task.id) === "pending" && wasRead(task) && !questionsOf(task).some(holdsCode);

  /** The open tasks a wait is for. A review that has nothing to read is not waited for: it would be waited for until more code lands. */
  const openOf = ({ on, tasks }: Wait): readonly TaskId[] => tasks.filter((id) => {
    const other = plan.tasks.get(id);
    return isOpen(id) && !(on.on === "reviews" && other?.kind === "review" && isIdle(other));
  });

  /** A review never lands of itself: what waits for it starts once it was read. Code waits for a reading that is owed or not known too, and prose does not. */
  const isOver = (id: TaskId, task: Task): boolean => {
    const other = plan.tasks.get(id);
    return !isOpen(id) || (other?.kind === "review" && wasRead(other) && (ofProse.has(task.id) || !questionsOf(other).some(holdsCode)));
  };

  /** What a review waits for before there is code for it to read: null where there is some. */
  function unreadCode(task: Review, wait: Wait): readonly TaskId[] | null {
    const waitsForReviews = (id: TaskId): boolean => (planned.get(id) ?? []).some(({ on }) => on.on === "reviews");
    const writing = openOf(wait).filter((id) => plan.tasks.get(id)?.kind !== "review" && !waitsForReviews(id));
    if (writing.length > 0) return writing;

    const shares = (other: Review): boolean => task.questions === null || other.questions === null || other.questions.some((one) => task.questions?.includes(one));
    const place = all.indexOf(task);
    const before = all.filter((other, index): other is Review => other.kind === "review" && other !== task && shares(other)
      && (stages.get(other.id) === "at-work" || (stages.get(other.id) === "pending" && index < place && !(task.questions !== null && isIdle(other)))));
    if (before.length > 0) return before.map(({ id }) => id);

    const hasCode = all.some((other) => other !== task && run.tasks.get(other.id)?.is === "landed" && writesCode(other));
    return (wasRead(task) ? questionsOf(task).some(owesAReading) : hasCode) ? null : [];
  }

  /** The tasks a wait is still for, which may be none, or null where what it is for is there. */
  function unmet(task: Task, wait: Wait): readonly TaskId[] | null {
    const { on, isStated } = wait;
    const open = openOf(wait);
    const unless = (isThere: boolean): readonly TaskId[] | null => (open.length === 0 && isThere ? null : open);
    switch (on.on) {
      case "task": return isOver(on.task, task) ? null : [on.task];
      case "approval": {
        // The plan's own rule adds the approval of the release. With no document to approve there is nothing to wait for.
        if (on.name === RELEASE && !isStated && !hasRelease) return null;
        return unless(on.name === PLAN ? workHasBegun : approved.has(on.name));
      }
      case "outside": return [];
      case "earlier-steps": return unless(run.step >= task.step);
      case "merge": return unless(true);
      case "code": return task.kind === "review" ? unreadCode(task, wait) : unless(true);
      case "full-test-run": return unless(isPassedOrReleasedOver(head));
      // The merge alone waits for the release check too: every other task may go on once all the code was read.
      case "reviews": return unless(REVIEW_QUESTIONS.every((question) => {
        const one = now(question);
        return one.is === "covered" || (task.kind !== "integrate" && one.is === "not-covered" && one.owes === "release-check");
      }));
    }
  }

  const waits = new Map(all.filter(({ id }) => isOpen(id)).map((task): [TaskId, readonly TaskWait[]] => {
    const dependencies = (planned.get(task.id) ?? []).flatMap((wait): readonly TaskWait[] => {
      const tasks = unmet(task, wait);
      return tasks === null ? [] : [{ for: "dependency", dependency: wait.on, tasks }];
    });
    const waitsForPlan = workHasBegun || dependencies.some((one) => one.for === "dependency" && one.dependency.on === "approval" && one.dependency.name === PLAN);
    return [task.id, [
      ...(waitsForPlan ? [] : [{ for: "dependency", dependency: { on: "approval", name: PLAN }, tasks: [] } as const]), ...dependencies,
      ...(stages.get(task.id) === "pending" ? heldByFiles(task, all, stages) : []),
      ...decisions.filter(({ holds }) => holds.includes(task.id)).map(({ decision }) => ({ for: "decision", decision } as const)),
      ...(run.halt === null ? [] : [{ for: "halt" } as const]),
      // The orchestrator makes the merge itself, and a test run only keeps agents from starting.
      ...(!isHeldByATestRun || task.kind === "integrate" ? [] : [{ for: "full-test-run" } as const]),
    ]];
  }));
  return { stages, waits };
}

/** The tasks that write a file of this one's that git cannot merge: those at work, and those before it in the table that did not start. */
function heldByFiles(task: Task, all: readonly Task[], stages: ReadonlyMap<TaskId, Stage>): readonly TaskWait[] {
  const place = all.indexOf(task);
  return all.flatMap((other, index): readonly TaskWait[] => {
    const stage = stages.get(other.id);
    if (other === task || !(stage === "at-work" || (stage === "pending" && index < place))) return [];
    const pair = unmergeableOf(task, other);
    return pair === null ? [] : [{ for: "file", path: pair.find(({ mergeable }) => !mergeable)?.path ?? pair[0].path, task: other.id }];
  });
}

// ---- the order

/** The open tasks a wait leaves its task behind. A review reads the code as it is when it starts, so it stands behind no one task of it. */
export function behind(wait: TaskWait, task: Task | undefined): readonly TaskId[] {
  if (wait.for === "file") return [wait.task];
  return wait.for === "dependency" && !(wait.dependency.on === "code" && task?.kind === "review") ? wait.tasks : [];
}

/** The minutes of a task and of the longest line of open tasks that wait for it, one after another. */
export function minutesFrom(plan: Plan, waits: ReadonlyMap<TaskId, readonly TaskWait[]>): (id: TaskId) => number {
  const pairs = [...waits].flatMap(([next, all]) => all.flatMap((wait) => behind(wait, plan.tasks.get(next))).map((before) => ({ before, next })));
  const after = Map.groupBy(pairs, ({ before }) => before);
  const found = new Map<TaskId, number>();
  const from = (id: TaskId, passed: ReadonlySet<TaskId>): number => {
    const known = found.get(id);
    if (known !== undefined) return known;
    // A circle of waits is a fault of the plan, and here it only must come to an end.
    if (passed.has(id)) return 0;
    const through = new Set([...passed, id]);
    const minutes = (plan.tasks.get(id)?.minutes ?? 0) + Math.max(0, ...(after.get(id) ?? []).map(({ next }) => from(next, through)));
    found.set(id, minutes);
    return minutes;
  };
  return (id) => from(id, new Set());
}

/**
 * The tasks that did not start, each with its place: those that wait for nothing first, and in each half the one that begins the longest
 * line of work, for the run cannot end before that line does. Of two with as long a line the lower number goes first.
 */
export function startOrderOf(at: RunAtAStart): readonly TaskStart[] {
  const { stages, waits } = stillWaitedFor(at);
  const minutes = minutesFrom(at.plan, waits);
  const pending = [...waits].filter(([id]) => stages.get(id) === "pending").map(([task, still]) => ({ task, waits: still }));
  const inOrder = (half: typeof pending): typeof pending => half.toSorted((a, b) => {
    const longer = minutes(b.task) - minutes(a.task);
    return longer === 0 ? endNumber(a.task) - endNumber(b.task) : longer;
  });
  return [...inOrder(pending.filter((one) => one.waits.length === 0)), ...inOrder(pending.filter((one) => one.waits.length > 0))].map((one, index) => ({ ...one, place: index + 1 }));
}
