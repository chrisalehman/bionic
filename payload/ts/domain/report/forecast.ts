// When a run is expected to end: what its plan said, and what the tasks that are left come to, one after another.
import type { TaskId } from "../../core/ids.ts";
import { secondsOf, type Timestamp, timestampAt } from "../../core/time.ts";
import type { HeadValues } from "../../formats/documents/head.ts";
import type { Task } from "../plan/types.ts";
import { circlesIn } from "../plan/waits.ts";
import type { RunState } from "../run/types.ts";
import type { WaitingWork } from "./held.ts";
import type { ExpectedEnd, HeldQuestion, LongestLine, RunSheet, TimeTaken } from "./types.ts";
import { amountOf, isAtWork, stateOfTask, timeTakenBy, wholeMinutes, type WorkedTime } from "./work.ts";

/** A moment so many seconds after another. Past the year 9999 there is none, and then the first stands. */
function later(from: Timestamp, seconds: number): Timestamp {
  const moment = timestampAt(secondsOf(from) + seconds);
  return moment.ok ? moment.value : from;
}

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

interface Line {
  readonly tasks: readonly TaskId[];
  readonly minutes: number;
}
/** From each task the longest line of tasks that begins with it, each of which waits for the one before it. */
function linesFrom(minutes: ReadonlyMap<TaskId, number>, after: ReadonlyMap<TaskId, readonly TaskId[]>): (id: TaskId) => Line {
  const found = new Map<TaskId, Line>();
  const from = (id: TaskId, passed: ReadonlySet<TaskId>): Line => {
    const known = found.get(id);
    if (known !== undefined) return known;
    if (passed.has(id)) return { tasks: [], minutes: 0 };
    const through = new Set([...passed, id]);
    const rest = longer((after.get(id) ?? []).map((next) => from(next, through)));
    const line = { tasks: [id, ...rest.tasks], minutes: (minutes.get(id) ?? 0) + rest.minutes };
    found.set(id, line);
    return line;
  };
  return (id) => from(id, new Set());
}
/** Of lines as long the first. */
const longer = (lines: readonly Line[]): Line => lines.reduce((longest, one) => (one.minutes > longest.minutes || longest.tasks.length === 0 ? one : longest), { tasks: [], minutes: 0 });

/**
 * For each task those that stand behind it. A review reads the code as it is when it starts, so it stands behind no one task of it. The
 * merge comes after every walk of an earlier step, though it waits for the step and names none.
 */
function afterEach({ plan, next }: Pick<WaitingWork, "plan" | "next">, isOpen: (id: TaskId) => boolean): ReadonlyMap<TaskId, readonly TaskId[]> {
  const behind = new Map(next.map(({ task, waits }) => [task, waits.flatMap((wait): readonly TaskId[] => {
    if (wait.for === "file") return [wait.task];
    return wait.for === "dependency" && !(wait.dependency.on === "code" && plan.tasks.get(task)?.kind === "review") ? wait.tasks : [];
  })]));
  const walks = [...plan.tasks.values()].filter(({ id, kind }) => kind === "walk" && isOpen(id));
  const pairs = [...behind].flatMap(([task, all]) => {
    const own = plan.tasks.get(task);
    const walked = own?.kind === "integrate" ? walks.filter(({ id, step }) => step < own.step && behind.get(id)?.includes(task) !== true).map(({ id }) => id) : [];
    return [...new Set([...all, ...walked])].map((before) => ({ before, task }));
  });
  return new Map([...Map.groupBy(pairs, ({ before }) => before)].map(([before, all]) => [before, all.map(({ task }) => task)]));
}

/** The longest line of the tasks that have minutes left, which are the open ones. */
export function longestLineOf(at: WaitingWork, left: ReadonlyMap<TaskId, number>): LongestLine {
  const inState = (...states: readonly string[]): readonly TaskId[] => [...at.plan.tasks.keys()].filter((id) => states.includes(stateOfTask(at.run, id).is));
  const [circle] = circlesIn(at.plan, { begun: [...at.plan.tasks.keys()].filter((id) => isAtWork(stateOfTask(at.run, id))), landed: inState("landed"), dropped: inState("dropped") });
  if (circle !== undefined) return { is: "circle", tasks: circle };
  const from = linesFrom(left, afterEach(at, (id) => left.has(id)));
  return { is: "chain", ...longer([...left.keys()].map(from)) };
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
    if (!isAtWork(state)) return [[id, wholeMinutes(whole * 60)]];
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
  const [longestAtWork] = [...left].filter(([id]) => isAtWork(stateOfTask(run, id))).toSorted(([, a], [, b]) => b - a);
  const decides = new Set([...line.tasks, ...(longestAtWork === undefined ? [] : [longestAtWork[0]])]);
  return is({
    is: "expected", at: inMinutes(line.minutes), atPlannedMinutes: inMinutes(atPlan.is === "chain" ? atPlan.minutes : line.minutes), measuredBy: measure,
    ifAnswered: asked.filter(({ tasks, ends }) => ends.length > 0 || tasks.some((id) => decides.has(id))).map(({ question }) => question),
  });
}
