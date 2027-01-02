// The timed tests: the tests of a project's own runner that hold a duration to a limit. They are run alone, at a commit the full test run
// passed on or that was released over its failure, and a limit that was missed is measured once more beside the last release, since a busy machine misses one too.
import type { Id } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { meets, type Target } from "../evidence/figures.ts";
import type { HeadState } from "../evidence/test-runs.ts";
import { RUNNER } from "../shell-command/kinds.ts";

type Commit = Id<"commit">;

/** How often a missed limit is measured again, on the last release and on this version in turn. */
const PAIRS = 5;

export interface TimedTestRun {
  readonly commit: Commit;
  /** A second measure passed where it cleared every limit that was missed. */
  readonly passed: boolean;
  /** The limits that were missed. Null where a test failed for another reason, or a limit was not read. */
  readonly missed: readonly string[] | null;
  /** Whether it measured again what an earlier run had missed. */
  readonly isAgain: boolean;
}

export type TimedTests =
  | { readonly is: "none" }
  | { readonly is: "passed" }
  | { readonly is: "under-way"; readonly commit: Commit }
  /** `now`: nothing is at work that would take the machine, so they are to run now. */
  | { readonly is: "first"; readonly commit: Commit; readonly command: string; readonly now: boolean }
  | { readonly is: "again"; readonly commit: Commit; readonly command: string; readonly now: boolean; readonly missed: readonly string[]; readonly release: Commit }
  /** Limits were missed, and there is no other release to measure them beside. So whether they failed is not decided. */
  | { readonly is: "no-release"; readonly commit: Commit; readonly missed: readonly string[] }
  | { readonly is: "failed"; readonly commit: Commit; readonly why: "measured-again" | "not-a-limit" };

export interface TimedVersion {
  readonly head: Commit;
  readonly state: HeadState;
  /** Whether the project's tests are run by its own runner and one of them is timed. */
  readonly hasTimedTests: boolean;
  /** The commit the timed tests are running on. Null where they are not. */
  readonly underWay: Commit | null;
  /** In the order of their results. */
  readonly runs: readonly TimedTestRun[];
  readonly lastRelease: Commit | null;
  /** Whether the work of the run has begun, no build task is open and no task of any kind is at work. */
  readonly isQuiet: boolean;
}

/** The name of a limit is read from what a test printed and goes into a command, so it is one plain word there and no option. */
const PLAIN = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;

/** The command of the timed tests, the first time they are run at a version. */
export const TIMED = `${RUNNER} --timed`;
export const stateOfTheTimedTests = chooses({
  name: "state-of-the-timed-tests",
  decides: "A version that passed its full test run, or that the principal releases over the failure of that run, owes its timed tests, run at the commit that passed or was released. Where they only missed time limits, those are measured once more beside the last release, and that decides.",
  appliesTo: "tool",
  decide: ({ head, state, hasTimedTests, underWay, runs, lastRelease, isQuiet: now }: TimedVersion): TimedTests => {
    // First, for what lands meanwhile leaves the head without a pass and does not end the run.
    if (underWay !== null) return { is: "under-way", commit: underWay };
    const commit = state.is === "passed" ? state.run.commit : state.is === "released-over" ? state.commit : null;
    if (commit === null || !hasTimedTests) return { is: "none" };
    const newest = runs.findLast((one) => one.commit === commit);
    if (newest?.passed === true || runs.findLast((one) => one.commit === head)?.passed === true) return { is: "passed" };
    if (newest === undefined) return { is: "first", commit, command: TIMED, now };
    const { missed, isAgain } = newest;
    if (isAgain) return { is: "failed", commit, why: "measured-again" };
    if (missed === null || missed.length === 0 || !missed.every((name) => PLAIN.test(name))) return { is: "failed", commit, why: "not-a-limit" };
    if (lastRelease === null || lastRelease === commit) return { is: "no-release", commit, missed };
    return { is: "again", commit, command: [RUNNER, "--timed", "--pairs", lastRelease, ...missed].join(" "), now, missed, release: lastRelease };
  },
});

type Waiting = {
  readonly commit: string; readonly is: Exclude<TimedTests["is"], "none" | "passed">;
  readonly missed: readonly string[];
  /** The last release, which the limits are measured beside. Empty where they are not. */
  readonly release: string;
  /** Empty where they have not failed. */
  readonly why: Extract<TimedTests, { readonly is: "failed" }>["why"] | "";
};
interface ToBeReleased {
  readonly timed: TimedTests;
  /** Whether the principal releases this version over the newest result of its timed tests. */
  readonly isReleasedOver: boolean;
}
/**
 * The principal's direction is on a result they were shown, so it goes over a failure and over nothing that is still to be measured. It is
 * handed in, and so there is no override beside it.
 */
export const releaseWaitsForTheTimedTests = refuses({
  name: "release-waits-for-the-timed-tests",
  decides: "A version that owes its timed tests is released only where they passed, or where they failed and the principal releases over that failure.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ timed, isReleasedOver }: ToBeReleased): Waiting | null =>
    (timed.is === "none" || timed.is === "passed" || (timed.is === "failed" && isReleasedOver) ? null : {
      commit: timed.commit, is: timed.is, missed: "missed" in timed ? timed.missed : [], release: timed.is === "again" ? timed.release : "", why: timed.is === "failed" ? timed.why : "",
    }),
});

// ---- a limit that was measured again

/** A time may reach its limit, or has to stay under it. */
interface TimeLimit extends Target {
  readonly bound: "at most" | "under";
  readonly unit: "s";
}
/** One reading of a limit. */
export interface MeasuredPair {
  /** Which of the pairs it is of, from 1 up. */
  readonly pair: number;
  readonly of: "last-release" | "this-version";
  /** Null where no number was read. */
  readonly seconds: number | null;
  /** Null where none was read. */
  readonly limit: TimeLimit | null;
}
interface MeasuredLimit {
  readonly limit: string;
  /** Whether the run that measured it passed. */
  readonly runPassed: boolean;
  readonly measured: readonly MeasuredPair[];
}
/** One reading that holds a time and a limit. */
interface Reading {
  readonly seconds: number;
  readonly limit: TimeLimit;
}

/** The least of the readings of one version, or null where a pair has none or more than one. */
function leastOf(measured: readonly MeasuredPair[], version: MeasuredPair["of"]): Reading | null {
  const own = measured.filter(({ of, pair }) => of === version && pair >= 1 && pair <= PAIRS);
  const read = own.flatMap(({ seconds, limit }): readonly Reading[] => (seconds === null || limit === null ? [] : [{ seconds, limit }]));
  if (read.length !== own.length || read.length !== PAIRS || new Set(own.map(({ pair }) => pair)).size !== PAIRS) return null;
  return read.reduce((least, one) => (one.seconds < least.seconds ? one : least));
}

type Missed = {
  readonly limit: string;
  readonly runFailed: boolean;
  /** Where it is false every number is 0. */
  readonly isRead: boolean;
  /** The least time of this version, and its limit, in seconds. */
  readonly least: number; readonly bound: number; readonly isUnder: boolean; readonly isPast: boolean;
  /** The same of the last release. */
  readonly releaseLeast: number; readonly releaseMissed: boolean;
  /** Whether this version took more than a tenth longer than the last release. */
  readonly isSlower: boolean;
};
/** The least time is compared, for what else runs on the machine only ever makes a time longer. */
export const missedTimeLimitIsCleared = refuses({
  name: "missed-time-limit-is-cleared",
  decides: "A time limit that was missed is cleared only by a passing run that measured it in five pairs, on the last release and on this version in turn: the least time of this version meets the limit and is no more than a tenth over the last release's.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ limit, runPassed, measured }: MeasuredLimit): Missed | null => {
    const own = leastOf(measured, "this-version");
    const release = leastOf(measured, "last-release");
    if (own === null || release === null) {
      return { limit, runFailed: !runPassed, isRead: false, least: 0, bound: 0, isUnder: false, isPast: false, releaseLeast: 0, releaseMissed: false, isSlower: false };
    }
    const isPast = !meets(own.limit, own.seconds);
    // Ten times and eleven times are compared, and not 1.1 times, which no binary number holds.
    const isSlower = own.seconds * 10 > release.seconds * 11 + 1e-9;
    if (runPassed && !isPast && !isSlower) return null;
    return {
      limit, runFailed: !runPassed, isRead: true, least: own.seconds, bound: own.limit.figure, isUnder: own.limit.bound === "under", isPast, releaseLeast: release.seconds, releaseMissed: !meets(release.limit, release.seconds), isSlower,
    };
  },
});

export const timedTestRules = [stateOfTheTimedTests, releaseWaitsForTheTimedTests, missedTimeLimitIsCleared] as const;
