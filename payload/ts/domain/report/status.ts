// Where a run stands, put together from what the other modules worked out. What could not be told stays in it as that.
import type { Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { agentsHeld, entryOfAgent, isJoined, isOpen } from "../agents/entries.ts";
import type { SessionState } from "../agents/types.ts";
import { causeName, type StandingCause, toldAs } from "../evidence/reviews.ts";
import type { FullTestRun } from "../evidence/types.ts";
import { landingQueueOf } from "../landing/queue.ts";
import type { Plan } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import type { StepCondition } from "../steps/types.ts";
import type { OpenCause, SaidByPrincipal, StatusReport, UnjoinedAgent } from "./types.ts";
import { stateOfTask } from "./work.ts";

export interface RunToReport extends Pick<StatusReport, "next" | "criteria" | "fullTestRunDue"> {
  readonly run: RunState;
  /** The record the state was worked out from, to the entry. */
  readonly entries: readonly RunEntry[];
  readonly plan: Plan;
  /** Everything the step asks, met or not. */
  readonly conditions: readonly StepCondition[];
  /** The sessions of the project whose records could be read. */
  readonly sessions: readonly SessionState[];
  /** The causes of every question of the reviews. */
  readonly causes: readonly StandingCause[];
  /** In the order of their results. */
  readonly fullTestRuns: readonly FullTestRun[];
  readonly now: Timestamp;
}

/** Those of the causes for which something is left to do or to say. */
export const openCausesOf = (causes: readonly StandingCause[]): readonly OpenCause[] => causes.flatMap(({ reading, cause, state, waived }) =>
  (state === "fixed" || state === "refuted" || waived ? [] : [{ cause, name: causeName(reading, cause), told: toldAs(cause), state }]));

/** The agents of the run that are at work, by whether bionic can tell what each calls itself. */
function agentsOf({ run, sessions }: RunToReport): Pick<StatusReport, "agents" | "unjoined"> {
  const held = agentsHeld(sessions).map(({ entry }) => entry);
  const open = held.filter((entry) => entry.run === run.run && isOpen(entry));
  const waiting = new Set(open.filter((entry) => !isJoined(entry)).map(({ agentCall }) => agentCall));
  const untold = sessions.flatMap(({ agents }) => agents.notToldApart).filter(({ agent, agentCalls }) => agentCalls.some((call) => waiting.has(call)) && entryOfAgent(agent, held) === null);
  const listed = open.filter((entry) => !isJoined(entry)).map((entry): UnjoinedAgent => ({ stop: "listed", entry }));
  return { agents: open.filter(isJoined), unjoined: [...listed, ...untold.map(({ agent, agentCalls, at }): UnjoinedAgent => ({ stop: "unlisted", agent, mayBe: agentCalls, at }))] };
}

/** Every entry under the principal's name. One that counts for nothing is among them, for somebody wrote that name all the same. */
function saidByPrincipal({ run, entries }: RunToReport): readonly SaidByPrincipal[] {
  const notCounted = new Map(run.notCounted.map(({ entry, why }) => [entry, why]));
  return entries.filter(({ entry }) => "direction" in entry && entry.direction !== null).map((entry) => ({ entry, notCounted: notCounted.get(entry) ?? null }));
}

export function statusReport(of: RunToReport): StatusReport {
  const { run, plan, conditions, next, criteria, causes, fullTestRuns, fullTestRunDue, now } = of;
  return {
    run: run.run, at: now, step: run.step, halt: run.halt,
    needs: conditions.filter(({ state }) => state !== "met"),
    tasks: new Map([...plan.tasks.keys(), ...run.tasks.keys()].map((id) => [id, stateOfTask(run, id)])),
    next, ...agentsOf(of), queue: landingQueueOf(run), criteria, causes: openCausesOf(causes),
    lastFullTestRun: fullTestRuns.at(-1) ?? null, fullTestRunDue, questions: run.questions, saidByPrincipal: saidByPrincipal(of),
  };
}
