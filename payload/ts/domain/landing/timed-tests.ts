// The timed tests: the tests of a project's own runner that hold a duration to a limit. They are run alone, at a commit the full test run
// passed on or that was released over its failure, and a limit that was missed is measured once more beside the last release, since a busy machine misses one too.
import type { Id } from "../../core/ids.ts";
import { maskCommand, type MaskedText } from "../../core/mask.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { short } from "../../core/text/commit.ts";
import { pathIn } from "../../core/text/paths.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import type { Timestamp } from "../../core/time.ts";
import { meets, type Target } from "../evidence/figures.ts";
import type { HeadState } from "../evidence/test-runs.ts";
import type { FullTestRuns } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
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
  /** Its command was reported on, and what the run printed is still to be read. */
  | { readonly is: "not-read"; readonly commit: Commit; readonly command: string; /** The limits it measured again. Null where it was the first run. */ readonly again: readonly string[] | null }
  /** git did not say whether a test is timed there, or what the last release is. */
  | { readonly is: "not-known"; readonly commit: Commit }
  /** Limits were missed, and there is no other release to measure them beside. So whether they failed is not decided. */
  | { readonly is: "no-release"; readonly commit: Commit; readonly missed: readonly string[] }
  | { readonly is: "failed"; readonly commit: Commit; readonly why: "measured-again" | "not-a-limit" };

export interface TimedVersion {
  readonly head: Commit;
  readonly state: HeadState;
  /** Whether the project's tests are run by its own runner and one of them is timed. Null where git did not say. */
  readonly hasTimedTests: boolean | null;
  /** The commit the timed tests are running on. Null where they are not. */
  readonly underWay: Commit | null;
  /** In the order of their results. */
  readonly runs: readonly TimedTestRun[];
  /** The commands a run was reported of that showed something at the commit they were named for, as they are kept. */
  readonly reported: ReadonlySet<string>;
  readonly lastRelease: Commit | null | "not-read";
  /** The folder a named command writes its output in. */
  readonly outputs: string;
  /** Whether the work of the run has begun, no build task is open and no task of any kind is at work. */
  readonly isQuiet: boolean;
}

/** The name of a limit is read from what a test printed and goes into a command, so it is one plain word there and no option. */
const PLAIN = /^[A-Za-z0-9][A-Za-z0-9._-]*$/;

// ---- the commands, and where each writes its output

const ALONE = "--timed";
const TIMED = `${RUNNER} ${ALONE}`;
const PAIRED = "--pairs";
/**
 * Which limits were missed is told by the output alone, and the harness reports only that a run failed. So each run of a commit has a file
 * of its own. The commit is named by its first characters here and in the command, for a whole one is masked where the command is kept.
 */
export const outputOfTheTimedTests = (outputs: string, commit: Commit, isAgain: boolean): string => pathIn(outputs, `timed-tests-${isAgain ? "again" : "first"}-${short(commit)}.log`);
/** `>|`, since the file of an earlier try may be there and a shell can be set to write over none. */
const intoOutput = (words: readonly string[], file: string): string => `${typedIn([words])} >| ${typedIn([[file]])} 2>&1`;
const firstCommand = (outputs: string, commit: Commit): string => intoOutput([RUNNER, ALONE], outputOfTheTimedTests(outputs, commit, false));
const againCommand = (outputs: string, commit: Commit, release: string, missed: readonly string[]): string =>
  intoOutput([RUNNER, ALONE, PAIRED, short(release), ...missed], outputOfTheTimedTests(outputs, commit, true));

/** Whether a command that was kept is one of the timed tests. Only one that a tool names is kept. */
export const isOfTheTimedTests = (kept: string): boolean => kept.startsWith(`${TIMED} `);
/** Whether a command of the timed tests that was kept measures again what an earlier run missed. */
export const measuresAgain = (kept: string): boolean => kept.startsWith(`${TIMED} ${PAIRED} `);
/** Whether a typed command is one that a tool names for the timed tests of a commit, to the letter. Whether those are the limits that were missed is asked where its run is read. */
export function isNamedForTheTimedTests(typed: string, { outputs, commit }: { readonly outputs: string; readonly commit: Commit }): boolean {
  if (typed === firstCommand(outputs, commit)) return true;
  const start = `${TIMED} ${PAIRED} `;
  const [release = "", ...missed] = typed.startsWith(start) ? typed.slice(start.length, typed.indexOf(" >| ")).split(" ") : [];
  return missed.length > 0 && [release, ...missed].every((word) => PLAIN.test(word)) && typed === againCommand(outputs, commit, release, missed);
}

// ---- what was read of them

/** What a run of the timed tests is recorded as. The last two are those of a run that measured again. */
export type TimedResult = "passed" | "limits-missed" | "other-failure" | "cleared" | "not-cleared";
const RESULTS: Readonly<Record<TimedResult, Pick<TimedTestRun, "passed" | "isAgain">>> = {
  passed: { passed: true, isAgain: false }, "limits-missed": { passed: false, isAgain: false }, "other-failure": { passed: false, isAgain: false }, cleared: { passed: true, isAgain: true }, "not-cleared": { passed: false, isAgain: true },
};
/** What a run is recorded as that was read and is no result, so that it is known once the next run of its command has written over what it printed. */
export const NO_RESULT = "no-result";
/** The readings of those runs at a commit: the file each was read from, and when. Such a run counts as one that was never made. */
export const readWithoutResult = ({ evidence }: Pick<RunState, "evidence">, at: Commit): readonly { readonly file: string | null; readonly at: Timestamp }[] =>
  evidence.filter(({ name, value, commit }) => name === "timed-test-run" && value === NO_RESULT && commit === at);
const isResult = (words: string): words is TimedResult => Object.hasOwn(RESULTS, words);
/** The newest reading at a commit that is a result. */
export const timedTestResult = ({ evidence }: Pick<RunState, "evidence">, at: Commit): RunState["evidence"][number] | null =>
  evidence.findLast(({ name, value, commit }) => name === "timed-test-run" && commit === at && isResult(value)) ?? null;
/** The runs whose output was read, from the run's record. */
export const timedTestRunsOf = ({ evidence }: Pick<RunState, "evidence">): readonly TimedTestRun[] =>
  evidence.flatMap(({ name, value, commit, failed }) => (name !== "timed-test-run" || commit === null || !isResult(value) ? [] : [{ commit, ...RESULTS[value], missed: value === "other-failure" ? null : failed }]));

// ---- where they stand

/** A test file of the project's runner says with such a line that it holds a clock against a limit. */
export const TIMED_TEST = { files: "tests/*.test.sh", pattern: "^# timed[[:space:]]*$" } as const;
/** The commit whose timed tests are owed: the one the full test run passed on, or that was released over its failure. Null where there is none. */
export const versionOwingTimedTests = (state: HeadState): Commit | null => (state.is === "passed" ? state.run.commit : state.is === "released-over" ? state.commit : null);

export const stateOfTheTimedTests = chooses({
  name: "state-of-the-timed-tests",
  decides: "A version that passed its full test run, or that the principal releases over the failure of that run, owes its timed tests, run at the commit that passed or was released. Where they only missed time limits, those are measured once more beside the last release, and that decides.",
  appliesTo: "tool",
  decide: ({ head, state, hasTimedTests, underWay, runs, reported, lastRelease, outputs, isQuiet: now }: TimedVersion): TimedTests => {
    // First, for what lands meanwhile leaves the head without a pass and does not end the run.
    if (underWay !== null) return { is: "under-way", commit: underWay };
    const commit = versionOwingTimedTests(state);
    if (commit === null || hasTimedTests === false) return { is: "none" };
    const newest = runs.findLast((one) => one.commit === commit);
    if (newest?.passed === true || runs.findLast((one) => one.commit === head)?.passed === true) return { is: "passed" };
    if (hasTimedTests === null) return { is: "not-known", commit };
    if (newest === undefined) {
      const command = firstCommand(outputs, commit);
      return reported.has(maskCommand({ raw: command })) ? { is: "not-read", commit, command, again: null } : { is: "first", commit, command, now };
    }
    const { missed, isAgain } = newest;
    if (isAgain) return { is: "failed", commit, why: "measured-again" };
    if (missed === null || missed.length === 0 || !missed.every((name) => PLAIN.test(name))) return { is: "failed", commit, why: "not-a-limit" };
    if (lastRelease === "not-read") return { is: "not-known", commit };
    if (lastRelease === null || lastRelease === commit) return { is: "no-release", commit, missed };
    const command = againCommand(outputs, commit, lastRelease, missed);
    return reported.has(maskCommand({ raw: command })) ? { is: "not-read", commit, command, again: missed } : { is: "again", commit, command, now, missed, release: lastRelease };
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
const waitingFor = (timed: Exclude<TimedTests, { readonly is: "none" | "passed" }>): Waiting =>
  ({ commit: timed.commit, is: timed.is, missed: "missed" in timed ? timed.missed : [], release: timed.is === "again" ? timed.release : "", why: timed.is === "failed" ? timed.why : "" });
export interface ToBeReleased {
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
    (timed.is === "none" || timed.is === "passed" || (timed.is === "failed" && isReleasedOver) ? null : waitingFor(timed)),
});

/** `never`: the plan has no full test run made, and so no timed tests either. */
type Stand = Omit<Waiting, "is"> & { readonly is: TimedTests["is"] | "never" };
/** Where the timed tests stand, for whoever is told of them. */
export function standOfTheTimedTests(timed: TimedTests, setting: FullTestRuns): Stand {
  if (setting.when === "never") return { commit: "", is: "never", missed: [], release: "", why: "" };
  return timed.is === "none" || timed.is === "passed" ? { commit: "", is: timed.is, missed: [], release: "", why: "" } : waitingFor(timed);
}
/** What a run printed is read whenever it was reported. To be run is what waits for a quiet moment. */
export const missedLimitsAreThereToMeasure = refuses({
  name: "missed-limits-are-there-to-measure",
  decides: "Time limits are measured again only where the timed tests of a version missed some, were not measured again yet, and no task is at work. What an earlier run printed is read first.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ timed, setting }: { readonly timed: TimedTests; readonly setting: FullTestRuns }): Stand | null =>
    (setting.when !== "never" && (timed.is === "not-read" || (timed.is === "again" && timed.now)) ? null : standOfTheTimedTests(timed, setting)),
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
// ---- what a run printed

const NUMBER = /^\d+(?:\.\d+)?$/;
const numberIn = (word: string | undefined): number | null => (word !== undefined && NUMBER.test(word) ? Number(word) : null);
/** `10` may be reached, and `<10` may not. */
function limitIn(word: string | undefined): TimeLimit | null {
  const isUnder = word?.startsWith("<") === true;
  const figure = numberIn(isUnder ? word?.slice(1) : word);
  return figure === null ? null : { figure, unit: "s", bound: isUnder ? "under" : "at most" };
}
/** The words of each line that gives a time: a limit's name, the seconds and the limit, and after them in a pair whose time it is and which pair. */
const timesIn = (printed: string): readonly (readonly string[])[] => printed.split("\n").filter((line) => line.startsWith("timed: ")).map((line) => line.split(/[ \t]+/).filter((word) => word !== "").slice(1));

/** What one run printed of one limit that it measured again. */
const pairsIn = (printed: string, limit: string): readonly MeasuredPair[] =>
  timesIn(printed).flatMap(([name, seconds, bound, version, pair, ...more]): readonly MeasuredPair[] =>
    (name !== limit || (version !== "last" && version !== "this") || more.length > 0 ? []
      : [{ pair: numberIn(pair) ?? 0, of: version === "last" ? "last-release" : "this-version", seconds: numberIn(seconds), limit: limitIn(bound) }]));

/** How many files a file says passed and failed of its checks, and how many the whole run says. */
const OF_A_FILE = /^[^ ]+: \d+\/\d+ passed, (\d+) failed/gm;
const OF_THE_RUN = /^Gating: (\d+) passed, (\d+) failed$/m;
/**
 * The limits a run that failed has missed. Null where something else failed or may have: where a limit was not read, where more checks
 * failed than limits were missed, or where more files failed than say so themselves, since one that was cut short read only some of its limits.
 */
function missedIn(printed: string): readonly string[] | null {
  const missed = timesIn(printed).flatMap(([name = "", seconds, bound, ...more]) => {
    const [time, limit] = [numberIn(seconds), limitIn(bound)];
    return more.length > 0 || bound === undefined || (time !== null && limit !== null && meets(limit, time)) ? [] : [name];
  });
  const failed = [...printed.matchAll(OF_A_FILE)].map(([, count]) => Number(count)).filter((count) => count > 0);
  const isWhole = failed.length === Number(OF_THE_RUN.exec(printed)?.[2]) && failed.reduce((sum, count) => sum + count, 0) === missed.length;
  return missed.length > 0 && isWhole && !/^not measured: /m.test(printed) && missed.every((name) => PLAIN.test(name)) ? missed : null;
}

export interface ReportedTimedTests {
  /** What the harness reported of the run that printed this. */
  readonly passed: boolean;
  /** Whether an earlier run of the same command failed, whose output this run's has replaced. */
  readonly failedBefore: boolean;
  readonly printed: string;
  /** What it was to measure again. Null for a first run. */
  readonly again: readonly string[] | null;
}
interface ReadTimedTests {
  readonly result: TimedResult;
  /** The limits that were missed, or that stand after they were measured again. */
  readonly limits: readonly string[];
}
/** What the measure of each of the limits rests on, for the rule that says which of them stand and why. */
export const limitsMeasured = ({ passed, failedBefore, printed }: ReportedTimedTests, again: readonly string[]): readonly MeasuredLimit[] =>
  again.map((limit) => ({ limit, runPassed: passed && !failedBefore, measured: pairsIn(printed, limit) }));
/**
 * The runner ends as a run that passed also where a busy machine had it judge nothing, and as one that failed where it refuses to start
 * any test. Only what it prints tells either from a run that judged its files. And a run that passed shows nothing of the limits one before
 * it missed: a command typed until it passes would clear each of them.
 */
export const resultOfTheTimedTests = chooses({
  name: "result-of-the-timed-tests",
  decides: "A run of the timed tests is a result only where what it printed counts its files, and a run that passed left none of them unjudged. It passed only where none before it failed on that version, and it missed time limits alone only where every failure it printed is one.",
  appliesTo: "tool",
  decide: (ran: ReportedTimedTests): ReadTimedTests | null => {
    const { passed, failedBefore, printed, again } = ran;
    const [, judged, failed] = OF_THE_RUN.exec(printed) ?? [];
    if (judged === undefined || (passed && (Number(judged) === 0 || Number(failed) > 0))) return null;
    if (again !== null) {
      const limits = limitsMeasured(ran, again).filter((one) => missedTimeLimitIsCleared.decide(one) !== null).map(({ limit }) => limit);
      return { result: limits.length === 0 ? "cleared" : "not-cleared", limits };
    }
    if (passed && !failedBefore) return { result: "passed", limits: [] };
    const missed = passed ? null : missedIn(printed);
    return missed === null ? { result: "other-failure", limits: [] } : { result: "limits-missed", limits: missed };
  },
});

interface FoundOutput {
  readonly commit: Commit;
  readonly command: string;
  readonly file: string;
  /** When the file was written last, and what it holds. Null where no file is there. */
  readonly output: { readonly at: Timestamp; readonly printed: string } | null | "not-read";
  readonly begunAt: Timestamp;
  readonly endedAt: Timestamp;
  readonly ran: Omit<ReportedTimedTests, "printed">;
}
/** Why a file does not say what the run printed. */
type NotItsOwn = "absent" | "not-read" | "other-time";
export function printedByTheRun({ output, begunAt, endedAt }: Pick<FoundOutput, "output" | "begunAt" | "endedAt">): { readonly printed: string } | { readonly why: NotItsOwn } {
  if (output === null) return { why: "absent" };
  if (output === "not-read") return { why: "not-read" };
  return output.at < begunAt || output.at > endedAt ? { why: "other-time" } : { printed: output.printed };
}
type NoResult = {
  readonly commit: string; readonly command: string; readonly file: string;
  readonly why: NotItsOwn | "nothing-run" | "not-counted" | "judged-nothing";
  /** The runner's own words, where it gave no count. */
  readonly said: MaskedText | "";
};
/** The lines the runner speaks in itself, and not through a test. */
const runnersOwn = (printed: string): string => printed.split("\n").filter((line) => line.startsWith(`${RUNNER}: `)).join("\n");
/** Where it is not known which limits were missed, that is said, and never that none was. */
export const timedTestsHaveAResult = refuses({
  name: "timed-tests-have-a-result",
  decides: "What a run of the timed tests printed is read only from a file that was last written while that run went on, and only where the run judged something. Otherwise it is not known which limits were missed, and the command is typed again. A run that was read and judged nothing is as one never made.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ commit, command, file, output, begunAt, endedAt, ran }: FoundOutput): NoResult | null => {
    const no = (why: NoResult["why"], said: NoResult["said"] = ""): NoResult => ({ commit, command, file, why, said });
    const own = printedByTheRun({ output, begunAt, endedAt });
    if ("why" in own) return no(own.why);
    if (resultOfTheTimedTests.decide({ ...ran, ...own }) !== null) return null;
    if (OF_THE_RUN.test(own.printed)) return no("judged-nothing");
    const said = runnersOwn(own.printed);
    return no(/nothing was run/i.test(said) ? "nothing-run" : "not-counted", maskCommand({ raw: said }));
  },
});

// ---- a limit that was measured again, judged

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

export const timedTestRules = [stateOfTheTimedTests, releaseWaitsForTheTimedTests, missedLimitsAreThereToMeasure, timedTestsHaveAResult, resultOfTheTimedTests, missedTimeLimitIsCleared] as const;
