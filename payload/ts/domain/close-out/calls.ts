// The close-out as a run goes through it: the one call of it at a time, and the stage that is next. What is done is read from the
// run's record, so a call that was cut off is gone on from by the next one.
import { chooses, refuses, tells } from "../../core/rule.ts";
import type { CloseOutCall } from "../../formats/claims/close-out-call.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Liveness } from "../agents/types.ts";
import type { EntryOf, RunState } from "../run/types.ts";
import type { CloseOut, CloseOutStage } from "./types.ts";

// ---- one call at a time

/** A call that took its turn, by the file it claimed for the run and its count. */
export interface ClaimedCall {
  /** From 1, and one more for each call. */
  readonly count: number;
  readonly call: CloseOutCall;
  readonly alive: Liveness;
}
export interface CallsOfARun {
  /** Every claim of the run, in any order. None is ever taken away. */
  readonly calls: readonly ClaimedCall[];
  readonly ended: RunState["closeOutCallsEnded"];
}

const lastOf = (calls: readonly ClaimedCall[]): ClaimedCall | undefined => calls.toSorted((one, other) => one.count - other.count).at(-1);
/** The last call alone may be under way, since each came after the one before it was over. One of which nobody can say whether it lives is under way. */
function underWayIn({ calls, ended }: CallsOfARun): ClaimedCall | null {
  const last = lastOf(calls);
  return last === undefined || last.alive === "dead" || ended.some(({ closeOut }) => Number(closeOut) === last.count) ? null : last;
}

export const oneCloseOutAtATime = refuses({
  name: "one-close-out-at-a-time",
  decides: "One call at a time closes a run out. The next may begin once the last has its end in the record, or once the process that made it is dead. Where it could not be seen whether that process lives, it is not taken for dead.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (run: CallsOfARun): { readonly count: number; readonly since: string; readonly session: string; readonly isKnownToLive: boolean } | null => {
    const last = underWayIn(run);
    return last === null ? null : { count: last.count, since: last.call.at, session: last.call.session, isKnownToLive: last.alive === "alive" };
  },
});
export const countOfTheNextCall = chooses({
  name: "count-of-the-next-call",
  decides: "A call of the close-out claims the count after the last one's. The claim of a dead holder stays where it is and is passed over.",
  appliesTo: "tool",
  /** Null while a call is under way. Two that ask at once get one count, and the claim of it is given to one of them alone. */
  decide: (run: CallsOfARun): number | null => (underWayIn(run) === null ? (lastOf(run.calls)?.count ?? 0) + 1 : null),
});

// ---- the stages

/** In the order they are done. */
export const STAGES = ["merge", "delivery", "task-branches", "worktrees", "run-files", "continuation", "epic", "steps", "archive"] as const satisfies readonly CloseOutStage[];
/** Of a run that was put off nothing is merged and nothing delivered, and its branches, its worktrees and its files are kept for the one that goes on with it. */
const NOT_OF_A_PARKED_RUN: ReadonlySet<CloseOutStage> = new Set<CloseOutStage>(["merge", "delivery", "task-branches", "worktrees", "archive"]);

export const closeOutOfARun = chooses({
  name: "close-out-of-a-run",
  decides: "Where a close-out stands is what the run's record says was done of it, and the call that is under way.",
  appliesTo: "tool",
  decide: (run: CallsOfARun & { /** As the record names them. */ readonly parts: readonly string[] }): CloseOut => {
    const last = underWayIn(run);
    return { done: STAGES.filter((stage) => run.parts.includes(stage)), underWay: last === null ? null : { call: last.call, alive: last.alive } };
  },
});

export interface RunAtItsEnd {
  readonly done: readonly CloseOutStage[];
  /** Whether the principal put the run off, as its plan says and why. */
  readonly isParked: boolean;
  /** How the run was closed. Null while it is open. */
  readonly closed: EntryOf<RunEntry, "run-closed">["how"] | null;
  /** Whether each file that the archive takes is in it. */
  readonly isWhollyArchived: boolean;
}
function nextStage({ done, isParked, closed, isWhollyArchived }: RunAtItsEnd): CloseOutStage | null {
  if (closed === null) return STAGES.find((stage) => !done.includes(stage) && !(isParked && NOT_OF_A_PARKED_RUN.has(stage))) ?? null;
  // To close the run is the last act before its files are moved, so a closed run owes the archive alone.
  return !isParked && (!isWhollyArchived || (closed === "finished" && !done.includes("archive"))) ? "archive" : null;
}
export const stageOfACloseOut = chooses({
  name: "stage-of-a-close-out",
  decides: "A close-out goes on with the first stage that is not done. One of a run that was put off leaves out what a merge would bring and the archive. A closed run is only archived, as often as a file of it is not.",
  appliesTo: "tool",
  decide: nextStage,
});
export const closeOutIsOver = tells({
  name: "close-out-is-over",
  decides: "A call on a closed run that has nothing left to archive does nothing and says so.",
  appliesTo: "tool",
  decide: (run: RunAtItsEnd): { readonly how: "finished" | "abandoned"; readonly isParked: boolean } | null =>
    (run.closed !== null && nextStage(run) === null ? { how: run.closed, isParked: run.isParked } : null),
});

export const closeOutCallRules = [oneCloseOutAtATime, countOfTheNextCall, closeOutOfARun, stageOfACloseOut, closeOutIsOver] as const;
