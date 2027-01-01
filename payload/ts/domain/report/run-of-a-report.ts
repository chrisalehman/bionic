// What every report of a run begins with: which run it is of, which entries of its record count, when an approval was given and how long
// it is from one entry to another.
import { chooses, refuses } from "../../core/rule.ts";
import { byBytes } from "../../core/text/order.ts";
import { secondsOf, type Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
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

/** A run's record with the state that was worked out from these same entries. */
export interface RecordedRun {
  readonly entries: readonly RunEntry[];
  readonly state: RunState;
}

/** The entries that changed something, in the order of the record. What the state did not count, no report counts either. */
export function countedIn({ entries, state }: RecordedRun): readonly RunEntry[] {
  const left = new Set(state.notCounted.map(({ entry }) => entry));
  return entries.filter((entry) => !left.has(entry));
}

/**
 * When the approval that stands was first given. Given again it stands from the first time, for the work began then. Null where it does
 * not stand; an early yes is another approval.
 */
export function approvedAt(counted: readonly RunEntry[], of: string): Timestamp | null {
  let first: Timestamp | null = null;
  for (const { at, entry } of counted) {
    if (entry.kind === "approval-given" && entry.of === of && !entry.early) first ??= at;
    if (entry.kind === "approval-withdrawn" && entry.of === of && !entry.early) first = null;
  }
  return first;
}

/** Below nought where the second is the earlier one. */
export const secondsFrom = (from: Timestamp, to: Timestamp): number => secondsOf(to) - secondsOf(from);
