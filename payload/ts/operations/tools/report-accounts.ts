// The three reports that look back on a run: the account of its time, its landings and its scorecard. Each reads the run once, has the domain
// work out the figures, and names every figure it was asked for that the record holds nothing of. None of them writes anything.
import { consult } from "../../core/consult.ts";
import type { Timestamp } from "../../core/time.ts";
import {
  actionsByHand, actionsByHandAreTold, landingByHandIsTold, landingChecksAreTold, landingIsTold, landingReport, landingsAreTold, landingTimesAreTold, spanOfTheActionsByHand,
} from "../../domain/report/landings.ts";
import { figuresAreNotRecorded, type ReportedFigure } from "../../domain/report/not-recorded.ts";
import type { RecordedRun } from "../../domain/report/run-of-a-report.ts";
import { scorecardFigureIsTold, scorecardOfARun } from "../../domain/report/scorecard.ts";
import { accountOfTheTime, timeRules } from "../../domain/report/time.ts";
import type { TimeAccount } from "../../domain/report/types.ts";
import { type Called, did, not, type Said, type ToolAnswer } from "../caller.ts";
import { tried } from "../kept.ts";
import { planReportedOn, runReportedOn, timeOf } from "../recorded-run.ts";

/** What a report says after its first line, which says what it is of. */
const reported = ({ state, until }: RecordedRun, lines: readonly Said[]): ToolAnswer =>
  did({ message: "report-is-of", facts: { run: state.run, until, isOver: state.closed !== null } }, ...lines);
const notRecorded = (asked: readonly ReportedFigure[], told: readonly ReportedFigure[]): readonly Said[] => consult([figuresAreNotRecorded] as const, { asked, told }, [], "never");

// ---- the account of time

const [, ...TIME_LINES] = timeRules;
export async function reportTime(called: Called): Promise<ToolAnswer> {
  const on = await runReportedOn(called);
  if (!on.ok) return on.error;
  const { recorded } = on.value;
  const account = await tried(timeOf(recorded, planReportedOn(on.value), called.store));
  if (!account.ok) return not({ message: "report-not-made", facts: { run: recorded.state.run, why: account.error } });
  return reported(recorded, linesOfTime(account.value));
}
function linesOfTime(account: TimeAccount): readonly Said[] {
  const says = consult(TIME_LINES, account, [], "never");
  return [...says, ...notRecorded(TIME_LINES.map(({ name }) => name), says.map(({ rule }) => rule))];
}

// ---- the landings

export interface LandingsAsked {
  /** Whether each task is to have a line of its own. */
  readonly tasks: boolean;
  /** Null where what was done by hand is not asked for. */
  readonly byHand: { readonly since: Timestamp | null; readonly until: Timestamp | null } | null;
}
export async function reportLandings(asked: LandingsAsked, called: Called): Promise<ToolAnswer> {
  const on = await runReportedOn(called);
  return on.ok ? reported(on.value.recorded, linesOfLandings(on.value.recorded, asked)) : on.error;
}
const LANDING_LINES = [landingsAreTold, landingTimesAreTold, landingChecksAreTold] as const;
export function linesOfLandings(run: RecordedRun, { tasks, byHand }: LandingsAsked): readonly Said[] {
  const report = landingReport.decide({ run, among: null });
  const says = consult(LANDING_LINES, report, [], "never");
  const span = byHand === null ? null : spanOfTheActionsByHand.decide({ run, ...byHand });
  const actions = span === null ? [] : consult([actionsByHandAreTold] as const, actionsByHand.decide({ run, since: span.since, until: span.until }), [], "never");
  const between = span === null ? [] : [{
    message: "by-hand-counted-between",
    facts: { since: span.since ?? run.state.begunAt, from: span.from, until: span.until ?? run.until, to: span.to },
  } as const];
  const asked: readonly ReportedFigure[] = [...LANDING_LINES.map(({ name }) => name), ...(span === null ? [] : [actionsByHandAreTold.name])];
  return [
    ...says, ...between, ...actions, ...notRecorded(asked, [...says, ...actions].map(({ rule }) => rule)),
    ...(tasks ? report.tasks.flatMap((task) => consult([landingIsTold, landingByHandIsTold] as const, task, [], "never")) : []),
  ];
}

// ---- the scorecard

export async function reportScorecard(called: Called): Promise<ToolAnswer> {
  const on = await runReportedOn(called);
  return on.ok ? reported(on.value.recorded, linesOfTheScorecard(on.value.recorded)) : on.error;
}
/** Of the account it takes the questions alone, which rest on neither the plan nor the test runs, so neither is read for it. */
function linesOfTheScorecard(run: RecordedRun): readonly Said[] {
  const account = accountOfTheTime.decide({ run, planned: [], fullTestRun: null, waitsForRoom: null });
  const figures = scorecardOfARun.decide({ run, landings: landingReport.decide({ run, among: null }), account });
  const told = figures.filter(({ measured }) => measured !== null);
  return [...told.flatMap((one) => consult([scorecardFigureIsTold] as const, one, [], "never")), ...notRecorded(figures.map(({ figure }) => figure), told.map(({ figure }) => figure))];
}
