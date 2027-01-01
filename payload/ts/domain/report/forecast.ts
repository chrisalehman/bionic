// When a run is expected to end: what its plan said, and what the tasks that are left come to, one after another.
import type { TaskId } from "../../core/ids.ts";
import { later, secondsOf, type Timestamp } from "../../core/time.ts";
import type { HeadValues } from "../../formats/documents/head.ts";
import { behind, minutesFrom } from "../admission/start-order.ts";
import type { TaskWait } from "../admission/types.ts";
import type { Task } from "../plan/types.ts";
import { circlesIn, reachedFrom } from "../plan/waits.ts";
import type { RunState, TaskState } from "../run/types.ts";
import { isAtWork } from "../steps/asked.ts";
import type { WaitingWork } from "./held.ts";
import type { ExpectedEnd, HeldQuestion, LongestLine, RunSheet, TimeTaken } from "./types.ts";
import { amountOf, stateOfTask, timeTakenBy, wholeMinutes, type WorkedTime } from "./work.ts";

// ---- what the plan said

/** Hours where no unit follows the number. */
const FORECAST = /^([0-9]+(?:\.[0-9]+)?)([hm]?)$/;
/** How long the plan said the run would take, from its approval. Without a forecast in words, its tasks one after another say it. */
export function forecastOf(words: HeadValues["forecast"], tasks: readonly Task[], approvedAt: Timestamp): NonNullable<RunSheet["forecast"]> {
  const [, number = "0", unit] = FORECAST.exec(words ?? "") ?? [];
  const stated = Number(number) * (unit === "m" ? 1 : 60);
  const minutes = stated > 0 ? stated : amountOf(tasks).minutes;
  return { by: stated > 0 ? "plan" : "tasks", minutes, ends: later(approvedAt, minutes * 60) };
}

// ---- the longest line

/**
 * What each task that did not start waits for, with each merge put behind the open walks and checks too. The longest line counts those before
 * the merge, and the start order does not, because a run that stands at the merge's step starts the merge whatever walk is open. One that
 * itself waits for the merge comes after it.
 */
function waitsWithTheChecks({ plan, next }: Pick<WaitingWork, "plan" | "next">, left: ReadonlyMap<TaskId, number>): ReadonlyMap<TaskId, readonly TaskWait[]> {
  const checks = [...plan.tasks.values()].filter(({ id, kind }) => left.has(id) && (kind === "walk" || kind === "verify")).map(({ id }) => id);
  const before = new Map(next.map(({ task, waits }) => [task, new Set(waits.flatMap((wait) => behind(wait, plan.tasks.get(task))))]));
  return new Map(next.map(({ task, waits }): readonly [TaskId, readonly TaskWait[]] => {
    if (plan.tasks.get(task)?.kind !== "integrate") return [task, waits];
    const tasks = checks.filter((check) => !reachedFrom(check, before).has(task));
    // A later merge is asked with what was put before this one, so that two merges make no circle.
    before.set(task, new Set([...(before.get(task) ?? []), ...tasks]));
    return [task, [...waits, { for: "dependency", dependency: { on: "earlier-steps" }, tasks }]];
  }));
}

/** The longest line of the tasks that have minutes left, which are the open ones. Of lines as long it is one. */
export function longestLineOf(at: WaitingWork, left: ReadonlyMap<TaskId, number>): LongestLine {
  const { plan, run } = at;
  const inState = (isIn: (is: TaskState["is"]) => boolean): readonly TaskId[] => [...plan.tasks.keys()].filter((id) => isIn(stateOfTask(run, id).is));
  const [circle] = circlesIn(plan, { begun: inState(isAtWork), landed: inState((is) => is === "landed"), dropped: inState((is) => is === "dropped") });
  if (circle !== undefined) return { is: "circle", tasks: circle };

  const waits = waitsWithTheChecks(at, left);
  const minutes = minutesFrom({ ...plan, tasks: new Map([...plan.tasks].map(([id, task]) => [id, { ...task, minutes: left.get(id) ?? 0 }])) }, waits);
  const first = (ids: readonly TaskId[]): TaskId | undefined => ids.toSorted((a, b) => minutes(b) - minutes(a))[0];
  const tasks: TaskId[] = [];
  for (let one = first([...left.keys()]); one !== undefined; one = first(after(one))) tasks.push(one);
  function after(before: TaskId): readonly TaskId[] {
    return [...waits].filter(([id, all]) => !tasks.includes(id) && all.some((wait) => behind(wait, plan.tasks.get(id)).includes(before))).map(([id]) => id);
  }
  const [begins] = tasks;
  return { is: "chain", tasks, minutes: begins === undefined ? 0 : minutes(begins) };
}

// ---- what is left of each task

/** With fewer landed build tasks their time says little of the next one's. */
const ENOUGH_TO_MEASURE_BY = 3;
/** What a task at work is taken to need still where its agent was told no time between its reports. */
const USUAL_REPORT = 15;

interface LeftOver extends WaitingWork {
  readonly worked: ReadonlyMap<TaskId, WorkedTime>;
  readonly now: Timestamp;
  /** The minutes between the reports of the agent of a task, for those that were told some. */
  readonly reportEvery: ReadonlyMap<TaskId, number>;
}
/** What the landed build tasks took. Null where that is nothing to measure by. */
export function measuredBy({ plan, run, worked }: Pick<LeftOver, "plan" | "run" | "worked">): TimeTaken | null {
  const taken = timeTakenBy([...plan.tasks.values()].filter(({ id, kind }) => kind === "build" && stateOfTask(run, id).is === "landed"), worked);
  return taken.tasks >= ENOUGH_TO_MEASURE_BY && taken.planned > 0 ? taken : null;
}
/**
 * The minutes left of every open task. A build task is measured by those that landed, unless the principal holds it, for then it is no
 * work that runs long. A task at work has what its minutes leave, and never less than the time to its next report.
 */
export function minutesLeft({ plan, run, worked, now, reportEvery }: LeftOver, measure: TimeTaken | null, held: ReadonlySet<TaskId>): ReadonlyMap<TaskId, number> {
  return new Map([...plan.tasks.values()].flatMap(({ id, kind, minutes }): readonly (readonly [TaskId, number])[] => {
    const state = stateOfTask(run, id);
    if (state.is === "landed" || state.is === "dropped") return [];
    const whole = (minutes ?? 0) * (measure !== null && kind === "build" && !held.has(id) ? measure.minutes / measure.planned : 1);
    if (!isAtWork(state.is)) return [[id, wholeMinutes(whole * 60)]];
    const began = worked.get(id)?.began ?? now;
    const passed = Math.max(0, secondsOf(now) - secondsOf(began)) / 60;
    return [[id, wholeMinutes(Math.max(whole - passed, reportEvery.get(id) ?? USUAL_REPORT) * 60)]];
  }));
}

// ---- the end

interface Ending extends LeftOver {
  readonly run: Pick<RunState, "tasks" | "closed">;
  readonly approvedAt: Timestamp | null;
  readonly questions: readonly HeldQuestion[];
}
/** The longest line of a run and its end. The line is told with the minutes the plan gives its tasks, and the end is worked out from what is left of them. */
export function endOf(at: Ending): Pick<RunSheet, "longestLine" | "expectedEnd"> {
  const { plan, run, now, approvedAt, questions } = at;
  const asked = questions.flatMap(({ wait, holds }) => (wait.waitsOn === "principal" && holds.is === "work" ? [{ question: wait.question, ...holds }] : []));
  const measure = measuredBy(at);
  const left = minutesLeft(at, measure, new Set(asked.flatMap(({ tasks }) => tasks)));
  const line = longestLineOf(at, left);
  const longestLine: LongestLine = line.is === "circle" ? line : { ...line, minutes: amountOf(line.tasks.flatMap((id) => plan.tasks.get(id) ?? [])).minutes };
  const is = (expectedEnd: ExpectedEnd): Pick<RunSheet, "longestLine" | "expectedEnd"> => ({ longestLine, expectedEnd });

  if (run.closed !== null) return is({ is: "ended", at: run.closed.at });
  if (approvedAt === null) return is({ is: "not-known", why: "plan-not-approved" });
  if (line.is === "circle") return is({ is: "not-known", why: "circle" });
  const atPlan = longestLineOf(at, minutesLeft(at, null, new Set()));
  const inMinutes = (minutes: number): Timestamp => later(now, wholeMinutes(secondsOf(now) + minutes * 60) * 60 - secondsOf(now));
  // A task at work that takes longest of those may hold the end as much as the line does.
  const [longestAtWork] = [...left].filter(([id]) => isAtWork(stateOfTask(run, id).is)).toSorted(([, a], [, b]) => b - a);
  const decides = new Set([...line.tasks, ...(longestAtWork === undefined ? [] : [longestAtWork[0]])]);
  return is({
    is: "expected", at: inMinutes(line.minutes), atPlannedMinutes: inMinutes(atPlan.is === "chain" ? atPlan.minutes : line.minutes), measuredBy: measure,
    ifAnswered: asked.filter(({ tasks, ends }) => ends.length > 0 || tasks.some((id) => decides.has(id))).map(({ question }) => question),
  });
}
