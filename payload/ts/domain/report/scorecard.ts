// The scorecard of a run: the few figures its way of working is judged by, each held to its target where it has one. What the landing report
// and the account of the time worked out is read from them.
import type { TaskId } from "../../core/ids.ts";
import { chooses, tells } from "../../core/rule.ts";
import type { AgentEntry } from "../agents/types.ts";
import { type Bound, meets, type Target } from "../evidence/figures.ts";
import { RELEASE } from "../plan/steps.ts";
import { approvedAt, countedIn, type RecordedRun, secondsFrom } from "./run-of-a-report.ts";
import type { LandingReport, TimeAccount } from "./types.ts";

/** One figure of the scorecard. */
export interface ScorecardFigure {
  readonly figure: "answers-of-the-principal" | "agents-after-the-release" | "slowest-landing" | "wait-for-the-principal" | "questions-put" | "questions-open";
  /** A number of times, or minutes. Null where the record does not hold it. */
  readonly measured: number | null;
  /** The task it is of. */
  readonly task: TaskId | null;
  /** Null for a figure that is the principal's own. */
  readonly target: Target | null;
}

interface ScoredRun {
  readonly run: RecordedRun;
  /** The agents that worked for the run. */
  readonly agents: readonly Pick<AgentEntry, "at">[];
  readonly landings: Pick<LandingReport, "slowest">;
  readonly account: Pick<TimeAccount, "questions">;
}

export const scorecardOfARun = chooses({
  name: "scorecard-of-a-run",
  decides: "Once the plan is approved a run should need one answer of the principal's at most and start no agent after the yes to its release, and each landing should take under a quarter of an hour. How long the principal takes is theirs, so it has no target.",
  appliesTo: "tool",
  decide: ({ run, agents, landings: { slowest }, account: { questions } }: ScoredRun): readonly ScorecardFigure[] => {
    const { closed } = run.state;
    const released = approvedAt(countedIn(run), RELEASE);
    const starts = agents.flatMap(({ at }) => (closed === null || at <= closed.at ? [at] : []));
    const afterTheRelease = released === null || starts.length === 0 ? null : Math.ceil(Math.max(0, ...starts.map((at) => secondsFrom(released, at))) / 60);
    return [
      { figure: "answers-of-the-principal", measured: questions?.answered ?? null, task: null, target: { bound: "at most", figure: 1, unit: "" } },
      { figure: "agents-after-the-release", measured: afterTheRelease, task: null, target: { bound: "at most", figure: 0, unit: "min" } },
      { figure: "slowest-landing", measured: slowest?.minutes ?? null, task: slowest?.task ?? null, target: { bound: "under", figure: 15, unit: "min" } },
      { figure: "wait-for-the-principal", measured: questions === null ? null : questions.waitedSeconds / 60, task: null, target: null },
      { figure: "questions-put", measured: questions?.put ?? null, task: null, target: null },
      { figure: "questions-open", measured: questions === null ? null : questions.openSeconds / 60, task: null, target: null },
    ];
  },
});

/** Where it has no target, the bound is empty and the target 0. */
type Scored = { readonly figure: ScorecardFigure["figure"]; readonly measured: number; readonly task: string; readonly bound: Bound | ""; readonly target: number; readonly met: "yes" | "no" | "no-target" };
export const scorecardFigureIsTold = tells({
  name: "scorecard-figure-is-told",
  decides: "Each figure of the scorecard is told with its target and whether it meets it.",
  appliesTo: "tool",
  decide: ({ figure, measured, task, target }: ScorecardFigure): Scored | null => {
    if (measured === null) return null;
    const of = { figure, measured, task: task ?? "" };
    return target === null ? { ...of, bound: "", target: 0, met: "no-target" } : { ...of, bound: target.bound, target: target.figure, met: meets(target, measured) ? "yes" : "no" };
  },
});

export const scorecardRules = [scorecardOfARun, scorecardFigureIsTold] as const;
