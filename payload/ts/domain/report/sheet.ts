// The run's sheet of values: every figure a report of the run may state, worked out at once and from one reading, so that no two of them
// speak of different moments.
import { secondsOf, type Timestamp } from "../../core/time.ts";
import { type HeadValues, STEPS } from "../../formats/documents/head.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { QuestionState, StandingCause } from "../evidence/reviews.ts";
import type { ReviewQuestion } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import { isAtWork } from "../steps/asked.ts";
import { endOf, forecastOf } from "./forecast.ts";
import { type GoalSources, goalReadings, themeReadings, type ThemesToRead } from "./goals.ts";
import { type AskedQuestion, heldQuestions, type WaitingWork } from "./held.ts";
import { openCausesOf } from "./status.ts";
import type { RunSheet, TimeAccount } from "./types.ts";
import { atWorkAtOnce, type PlannedWork, shareOf, stateOfTask, timeAtWork, timeTakenBy, wholeMinutes, workAdded, workDone } from "./work.ts";

export interface SheetFacts extends WaitingWork, PlannedWork {
  readonly run: RunState;
  /** The record the state was worked out from. */
  readonly entries: readonly RunEntry[];
  readonly now: Timestamp;
  /** When the plan was approved first. A change that was approved later moves nothing here. */
  readonly approvedAt: Timestamp | null;
  /** The words of the plan's own setting. */
  readonly forecast: HeadValues["forecast"];
  readonly reportEvery: Parameters<typeof endOf>[0]["reportEvery"];
  readonly questions: readonly AskedQuestion[];
  /** Where each question of the reviews stands at the head of the working branch. */
  readonly readings: ReadonlyMap<ReviewQuestion, QuestionState["is"]>;
  readonly causes: readonly StandingCause[];
  readonly themes: Omit<ThemesToRead, "scale" | "step">;
  readonly goals: Omit<GoalSources, "byHand">;
  readonly time: TimeAccount;
}

/** The steps before the run's own are done, and so is every step of a run that is finished. A later one where a task was begun runs beside it. */
function stepsOf({ plan, run }: SheetFacts): RunSheet["steps"] {
  const tasks = [...plan.tasks.values()].map(({ id, step }) => ({ step, state: stateOfTask(run, id) })).filter(({ state }) => state.is !== "dropped");
  return STEPS.map((step) => {
    const own = tasks.filter((task) => task.step === step);
    const begun = own.some(({ state }) => state.is === "landed" || isAtWork(state.is));
    const is = run.closed?.how === "finished" || step < run.step ? "done" : step === run.step || begun ? "running" : "pending";
    return { step, is, tasks: own.length };
  });
}

/** The time since the approval against the time the plan said the run would take. */
function clockOf({ plan, run, now, approvedAt, forecast: words, time }: SheetFacts): Pick<RunSheet, "approvedAt" | "forecast" | "elapsed" | "forecastPassed" | "forecastUsed"> {
  if (approvedAt === null) return { approvedAt, forecast: null, elapsed: null, forecastPassed: null, forecastUsed: null };
  const forecast = forecastOf(words, [...plan.tasks.values()].filter(({ id }) => stateOfTask(run, id).is !== "dropped"), approvedAt);
  const elapsed = Math.max(0, Math.floor((secondsOf(now) - secondsOf(approvedAt)) / 60));
  const share = (minutes: number): number | null => shareOf(minutes, forecast.minutes);
  return { approvedAt, forecast, elapsed, forecastPassed: share(elapsed), forecastUsed: share(Math.max(0, elapsed - wholeMinutes(time.questions?.waitedSeconds ?? 0))) };
}

export function runSheet(facts: SheetFacts): RunSheet {
  const { plan, run, entries, now, approvedAt, readings, causes, goals, time } = facts;
  const worked = timeAtWork(entries);
  const tasks = [...plan.tasks.values()];
  const landed = tasks.filter(({ id }) => stateOfTask(run, id).is === "landed");
  const timeTaken = timeTakenBy(landed, worked);
  const questions = heldQuestions(facts.questions, facts);
  const byHand = entries.filter(({ entry }) => entry.kind === "manual-action");
  const standing = [...readings.values()];
  const count = (is: QuestionState["is"]): number => standing.filter((one) => one === is).length;
  return {
    release: plan.header.release, steps: stepsOf(facts), ...clockOf(facts), ...workAdded(facts), ...workDone(facts),
    atOnce: atWorkAtOnce(facts, worked, now), timeTaken, notTimed: landed.length - timeTaken.tasks,
    ...endOf({ ...facts, worked, questions }),
    reviews: {
      passed: count("covered"), failed: count("failing"), notCovered: count("not-covered"), notRead: count("not-read"),
      atWork: tasks.filter(({ id, kind }) => kind === "review" && isAtWork(stateOfTask(run, id).is)).length,
    },
    openCauses: openCausesOf(causes).length, manualActions: byHand.length, questions,
    goals: goalReadings(plan.header.goals, { ...goals, byHand: byHand.filter(({ at }) => approvedAt === null || at >= approvedAt).length }),
    themes: themeReadings({ ...facts.themes, scale: plan.header.scale, step: run.step }),
    landings: goals.landings, time,
  };
}
