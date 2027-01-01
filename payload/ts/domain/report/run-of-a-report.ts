// What every report of a run begins with: which run it is of, what was recorded of it up to its end, and when an approval was given.
import type { SessionId, WorktreeId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { byBytes } from "../../core/text/order.ts";
import type { Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { TestRunEntry } from "../../formats/records/test-runs.ts";
import { agentsHeld } from "../agents/entries.ts";
import { type KeptOfSessions, sessionState } from "../agents/session-state.ts";
import type { AgentEntry } from "../agents/types.ts";
import { type MadeTestRun, shownFailure, testRunsOf } from "../evidence/test-runs.ts";
import { type RunFacts, stateOf } from "../run/state.ts";
import type { DirectedRun, RunOfCall, RunState } from "../run/types.ts";

interface ReportedRun {
  /** What a reading found: the run that was named, else the caller's own, else the project's one open run. */
  readonly of: RunOfCall;
  /** The runs of the project, the closed ones too. */
  readonly runs: readonly Pick<DirectedRun, "run" | "closed">[];
}
/** A run is looked back on once it is over, and then the project may have no open run at all. */
export const runOfAReport = chooses({
  name: "run-of-a-report",
  decides: "A report is of the run a reading finds, and where that finds none of the run that was closed last.",
  appliesTo: "tool",
  decide: ({ of, runs }: ReportedRun): RunOfCall => {
    if (of.found !== "none") return of;
    const ended = runs.flatMap(({ run, closed }) => (closed === null ? [] : [{ run, at: closed.at }]));
    const last = ended.toSorted((a, b) => byBytes(a.at, b.at)).at(-1);
    return last === undefined ? of : { found: "one", run: last.run };
  },
});

type NoOneRun = { readonly why: "none" | "several"; readonly runs: readonly string[] };
export const reportIsOfOneRun = refuses({
  name: "report-is-of-one-run",
  decides: "A report is of one run, so none is made where the project has no run, or several and none was named.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (of: RunOfCall): NoOneRun | null => {
    if (of.found === "one") return null;
    return of.found === "none" ? { why: "none", runs: [] } : { why: "several", runs: of.runs.toSorted(byBytes) };
  },
});

export const runOfAReportRules = [runOfAReport, reportIsOfOneRun] as const;

// ---- the run up to its end

/** What was read of a run, in its own record and in those of its sessions and worktrees. */
export interface ReadRun extends RunFacts {
  /** The sessions that directed it. */
  readonly sessions: readonly SessionId[];
  /** What was read of those, of the sessions their agents were taken over from, and of each in which tests were run. */
  readonly kept: KeptOfSessions;
  /** What was recorded of the test runs in each worktree of the project. */
  readonly testRuns: ReadonlyMap<WorktreeId, readonly TestRunEntry[]>;
  readonly now: Timestamp;
}
/** A run as every report is handed it: what was recorded up to its end, or to now while it is open, and what follows from that alone. */
export interface RecordedRun {
  /** Those that changed something, in the order of the record. What the state does not count, no report counts either. */
  readonly entries: readonly RunEntry[];
  readonly state: RunState;
  /** The agents that worked for it. */
  readonly agents: readonly AgentEntry[];
  /** The test runs begun since it was, in the order of their results. */
  readonly testRuns: readonly MadeTestRun[];
  /** The entries of the sessions that directed it, since it was begun. */
  readonly ofSessions: readonly SessionEntry[];
  /** Its end, or now while it is open. */
  readonly until: Timestamp;
}

/** The entries up to the one that closed the run, and all of them while it is open. One that was closed a second time still ended at the first. */
function upToTheClose(counted: readonly RunEntry[]): readonly RunEntry[] {
  let end = counted.length;
  for (const [place, { entry }] of counted.entries()) {
    if (entry.kind === "run-closed" && end === counted.length) end = place + 1;
    if (entry.kind === "run-opened-again") end = counted.length;
  }
  return counted.slice(0, end);
}

/**
 * A closed run may be looked back on at any time, and each of its figures is then the one it had at its end. So the records are cut here,
 * once, and everything else is worked out from what is left of them: a report that went by a later entry would tell of another run.
 */
export function upToItsEnd({ sessions, kept, testRuns, now, ...facts }: ReadRun): RecordedRun {
  const without = new Set(stateOf(facts).notCounted.map(({ entry }) => entry));
  const entries = upToTheClose(facts.entries.filter((entry) => !without.has(entry)));
  const state = stateOf({ ...facts, entries });
  const until = state.closed?.at ?? now;
  const isInTime = ({ at }: { readonly at: Timestamp }): boolean => at <= until;
  const isOfTheRun = (one: { readonly at: Timestamp }): boolean => one.at >= state.begunAt && isInTime(one);

  const records = new Map([...kept.records].map(([session, record]) => [session, record.filter(isInTime)]));
  const joins = new Map([...kept.joins].filter(([, join]) => isInTime(join)));
  const stateAtTheEnd = (session: SessionId) => sessionState(session, { ...kept, records, joins });
  const runs = [...testRuns].flatMap(([worktree, record]) => testRunsOf(worktree, record.filter(isOfTheRun)));
  const made = [...Map.groupBy(runs, ({ session }) => session)].flatMap(([session, own]) => {
    const shown = shownFailure(stateAtTheEnd(session));
    return own.map((run): MadeTestRun => ({ run, shown }));
  });
  const lastOf = ({ run: { intended, reported } }: MadeTestRun): Timestamp => (reported ?? intended).at;
  return {
    entries, state, until,
    agents: agentsHeld(sessions.map(stateAtTheEnd)).map(({ entry }) => entry).filter(({ run }) => run === state.run),
    testRuns: made.toSorted((a, b) => byBytes(lastOf(a), lastOf(b))),
    ofSessions: sessions.flatMap((session) => records.get(session) ?? []).filter(isOfTheRun),
  };
}

/**
 * When the approval that stands was first given. Given again it stands from the first time, for the work began then. Null where it does
 * not stand; an early yes is another approval.
 */
export function approvedAt({ entries }: Pick<RecordedRun, "entries">, of: string): Timestamp | null {
  let first: Timestamp | null = null;
  for (const { at, entry } of entries) {
    if (entry.kind === "approval-given" && entry.of === of && !entry.early) first ??= at;
    if (entry.kind === "approval-withdrawn" && entry.of === of && !entry.early) first = null;
  }
  return first;
}
