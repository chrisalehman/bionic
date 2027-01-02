// What is known of the timed tests of a version: whether it owes them, which command is to be typed for them, and what was reported of it.
// Which time limits a run missed is told by no report of the harness, so each command writes what it prints to a file of the project's
// state folder, and whoever records the result reads it there.
import type { OwningFolder } from "../core/ids.ts";
import { maskCommand } from "../core/mask.ts";
import type { Timestamp } from "../core/time.ts";
import { startOfTheReleaseRange } from "../domain/close-out/release-check.ts";
import { type HeadState, type MadeTestRun, type NamedTestRun, testRunAt } from "../domain/evidence/test-runs.ts";
import { measuresAgain, outputOfTheTimedTests, readWithoutResult, stateOfTheTimedTests, TIMED_TEST, type TimedTests, timedTestRunsOf, versionOwingTimedTests } from "../domain/landing/timed-tests.ts";
import type { PlanHeader } from "../domain/plan/types.ts";
import type { RunState } from "../domain/run/types.ts";
import { RUNNER } from "../domain/shell-command/kinds.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { stateFolder } from "../system/owned.ts";
import { ask } from "./git-answers.ts";
import { tried } from "./kept.ts";
import { releaseHistoryOf } from "./release-checks.ts";

/** The folder a project's timed tests write their output in, which the core makes as it starts. */
export function folderOfOutputs(main: string): OwningFolder<"state-folder"> {
  const folder = stateFolder(main);
  if (!folder.ok) throw new Error(`the state folder of ${main} cannot be told`);
  return folder.value;
}

/** `configuration` is the one a run has to have been made under to count now. */
interface AskedVersion extends Pick<NamedTestRun, "configuration"> {
  readonly run: RunState;
  /** The main checkout's folder. */
  readonly project: string;
  readonly header: Pick<PlanHeader, "integrationBranch" | "base">;
  readonly head: Commit;
  readonly state: HeadState;
  readonly isQuiet: boolean;
  /** The runs of those commands, in the order of their results, those that showed nothing among them. */
  readonly made: readonly MadeTestRun[];
  /** The newest of them that goes on. */
  readonly underWay: MadeTestRun | null;
  /** The command of a full test run there. Null where the project has none. It throws where git does not say. */
  readonly commandAt: (commit: Commit) => Promise<string | null>;
}
/** The newest run of a command that is still to be read, and where and when it wrote what it printed. */
export interface ReportedTimedRun {
  readonly passed: boolean;
  /** Whether an earlier run of the same command failed. */
  readonly failedBefore: boolean;
  readonly file: string;
  readonly begunAt: Timestamp;
  readonly endedAt: Timestamp;
}
export interface SeenTimedTests {
  readonly timed: TimedTests;
  /** Null where none is to be read. */
  readonly reported: ReportedTimedRun | null;
}
export async function timedTestsOf({ run, project, configuration, header, head, state, isQuiet, made, underWay, commandAt }: AskedVersion): Promise<SeenTimedTests> {
  const outputs = folderOfOutputs(project).path;
  const commit = versionOwingTimedTests(state);
  const runs = timedTestRunsOf(run);
  const settled = commit === null ? [] : withAResult(commit);
  const timed = stateOfTheTimedTests.decide({
    head, state, runs, outputs, isQuiet, underWay: underWay === null ? null : underWay.run.intended.state?.commit ?? commit ?? head,
    hasTimedTests: commit === null ? false : await hasTimedTests(commit), reported: new Set(settled.map((one) => one.run.intended.command)),
    lastRelease: commit !== null && runs.some((one) => one.commit === commit && !one.passed) ? await lastRelease(commit) : null,
  });
  return { timed, reported: timed.is === "not-read" ? reportOf(timed) : null };

  /**
   * The runs that showed something of that commit, without those that were read and are no result. A reading names the file and not the run,
   * so it is of the last run that wrote there and was reported by then.
   */
  function withAResult(at: Commit): readonly MadeTestRun[] {
    const shown = made.filter((one) => hasPassed(one, at) !== null);
    const without = new Set(readWithoutResult(run, at).map((read) => shown.findLast(({ run: { intended, reported } }) =>
      reported !== null && reported.at <= read.at && outputOfTheTimedTests(outputs, at, measuresAgain(intended.command)) === read.file)));
    return shown.filter((one) => !without.has(one));
  }
  /** Null where the run shows nothing of that commit. */
  function hasPassed(one: MadeTestRun, at: Commit): boolean | null {
    const found = testRunAt({ command: one.run.intended.command, configuration }, at, [one]);
    return found === null || found.shows === "nothing" ? null : found.shows === "passed";
  }
  async function hasTimedTests(at: Commit): Promise<boolean | null> {
    const command = await tried(commandAt(at));
    if (!command.ok) return null;
    return command.value === RUNNER ? ask(COMMANDS.holdsLine(project, { commit: at, ...TIMED_TEST })) : false;
  }
  async function lastRelease(at: Commit): Promise<Commit | null | "not-read"> {
    const history = await releaseHistoryOf({ project, header, settings: run.settings, head: at });
    return history.ok ? startOfTheReleaseRange.decide(history.value)?.release ?? null : "not-read";
  }
  function reportOf({ commit: at, command, again }: Extract<TimedTests, { readonly is: "not-read" }>): ReportedTimedRun {
    const own = settled.filter((one) => one.run.intended.command === maskCommand({ raw: command }));
    const last = own.at(-1)?.run;
    if (last?.reported == null) throw new Error(`no run of ${command} was reported`);
    return {
      passed: last.reported.report.as === "passed", failedBefore: own.slice(0, -1).some((one) => hasPassed(one, at) === false), file: outputOfTheTimedTests(outputs, at, again !== null),
      begunAt: last.intended.at, endedAt: last.reported.at,
    };
  }
}
