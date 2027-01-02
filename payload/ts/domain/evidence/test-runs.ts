// What the runs of the project's tests showed. bionic starts none: the event before the shell call keeps what was to run and where, the
// event after it what the harness reported, and the rest is worked out from those two each time it is asked for.
import type { FailedShellCommand, ShellReport } from "../../core/calls.ts";
import type { Id, ToolCallId, WorktreeId } from "../../core/ids.ts";
import type { MaskedText } from "../../core/mask.ts";
import { type Digest, digestOf } from "../../core/text/digest.ts";
import { secondsBetween } from "../../core/time.ts";
import type { TestRunEntry } from "../../formats/records/test-runs.ts";
import type { SessionState } from "../agents/types.ts";
import type { RunState } from "../run/types.ts";
import type { FullTestRun, ShownFailure, TestRun, TestRunEvidence } from "./types.ts";

// ---- one shell call

/** How the harness said that a shell call ended. */
export type EndOfShellCall = { readonly failed: false; readonly report: ShellReport } | ({ readonly failed: true } & FailedShellCommand);

/** The code of a command that ended by itself and failed, up to this one. A process that a signal ended has a higher one. */
const failedByItself = (end: EndOfShellCall, highest: number): boolean =>
  end.failed && !end.interrupted && end.exitCode !== null && end.exitCode >= 1 && end.exitCode <= highest;

/**
 * What the report says of the tests that the call ran. They passed only where the call ran to its end in the foreground: one that went on
 * in the background is reported too, while its tests still run. A run that a signal ended says nothing of them, neither way.
 */
export function resultOf(end: EndOfShellCall): "passed" | "failed" | "no-result" {
  if (!end.failed && end.report === "completed") return "passed";
  return failedByItself(end, 128) ? "failed" : "no-result";
}

/** What the report holds of a call that ran out its time limit is not known, and it may be 128, so that is left out here. */
export const showsAFailure = (end: EndOfShellCall): boolean => failedByItself(end, 127);
/** Whether the command is over, however it ended. One that went on in the background is not, and of a report in an unknown form it is not known. */
export const hasEnded = (end: EndOfShellCall): boolean => end.failed || end.report === "completed";

// ---- one run

/**
 * The runs of a worktree, in the order of the latest entry of each, so that the newest result stands last. A report is joined to its
 * intent by the call's id and by nothing else: where another plugin rewrites a command, the two texts differ. A report with no intent
 * before it is of no test run. The first of two entries of one kind under one call stands, for the second is the same one sent again.
 */
export function testRunsOf(worktree: WorktreeId, record: readonly TestRunEntry[]): readonly TestRun[] {
  const runs = new Map<ToolCallId, TestRun>();
  for (const { at, session, call, entry } of record) {
    const run = runs.get(call);
    if (entry.kind === "test-run-intended") {
      const { kind: _, ...says } = entry;
      if (run === undefined) runs.set(call, { worktree, session, call, intended: { at, ...says }, reported: null });
    } else if (run?.reported === null) {
      const { kind: _, ...says } = entry;
      runs.delete(call);
      runs.set(call, { ...run, reported: { at, ...says } });
    }
  }
  return [...runs.values()];
}

/** The one short command that must fail. Claude types it where nothing has shown yet that the shell of the session reports a failure. */
export const FAILING_COMMAND = "false";

/**
 * Whether the session's shell has shown that it reports a failure. Where the command that must fail has been reported, its latest report
 * decides, whatever other commands reported: a shell that reported it as passed has been seen to lose a failure.
 */
export function shownFailure(
  { session, failureShown, failingCommandReported }: Pick<SessionState, "session" | "failureShown" | "failingCommandReported">,
): ShownFailure {
  if (failingCommandReported?.as === "passed") return { session, shown: false, why: "failing-command-passed" };
  if (failingCommandReported !== null) return { session, shown: true, by: "failing-command", call: failingCommandReported.shellCall };
  if (failureShown !== null) return { session, shown: true, by: "failed-call", call: failureShown.shellCall };
  return { session, shown: false, why: "none-seen" };
}

/**
 * What a run is evidence of. It is worked out from the run and from what the session it ran in has shown, and is kept nowhere, so a
 * failure shown after a run that passed makes that run count. A run that failed is a reported failure itself and needs none.
 */
export function testRunEvidence({ session, intended, reported }: TestRun, shown: ShownFailure): TestRunEvidence {
  if (reported === null) return { shows: "nothing", why: "not-reported" };
  if (intended.state === null || reported.state === null) return { shows: "nothing", why: "state-not-read" };
  if (!intended.state.clean || !reported.state.clean) return { shows: "nothing", why: "uncommitted-change" };
  const { commit } = intended.state;
  if (reported.state.commit !== commit) return { shows: "nothing", why: "other-commit" };
  if (reported.report.as === "failed") return { shows: "failed", commit, at: reported.at };
  if (shown.session !== session) return { shows: "nothing", why: "no-shown-failure" };
  if (!shown.shown) return { shows: "nothing", why: shown.why === "none-seen" ? "no-shown-failure" : shown.why };
  return { shows: "passed", commit, at: reported.at };
}

// ---- the runs of one command

/** The two facts that the evidence of a run is worked out from. */
export interface MadeTestRun {
  readonly run: TestRun;
  /** Of the session the run was made in. */
  readonly shown: ShownFailure;
}

/** The test run that something rests on: the command as a tool named it, under the configuration as it is approved now. */
export interface NamedTestRun {
  readonly command: MaskedText;
  readonly configuration: Digest;
}

/** What each run of that command showed. The command is compared whole, for one that only holds it may run fewer tests. */
function shownByRunsOf({ command, configuration }: NamedTestRun, made: readonly MadeTestRun[]): readonly { readonly run: TestRun; readonly showed: TestRunEvidence }[] {
  return made.filter(({ run }) => run.intended.command === command).map(({ run, shown }) => ({
    run,
    showed: run.intended.configuration === configuration ? testRunEvidence(run, shown) : { shows: "nothing", why: "other-configuration" },
  }));
}

/**
 * Those of the runs whose command was typed so, to the letter. What is kept of a command does not tell one commit from another, so for a
 * command that names commits it is this that says over which it ran. A run that does not say what was typed is none of them.
 */
export const typedAs = (command: string, made: readonly MadeTestRun[]): readonly MadeTestRun[] => {
  const typed = digestOf(command);
  return made.filter(({ run }) => run.intended.typed === typed);
};

/**
 * What the named run showed at this commit, from runs given in the order of their results: the newest that showed something, else why the
 * newest showed nothing. Null where none was made there.
 */
export function testRunAt(named: NamedTestRun, commit: Id<"commit">, made: readonly MadeTestRun[]): TestRunEvidence | null {
  const there = shownByRunsOf(named, made).filter(({ run }) => run.intended.state?.commit === commit).map(({ showed }) => showed);
  return there.findLast(({ shows }) => shows !== "nothing") ?? there.at(-1) ?? null;
}

interface AskedRuns extends Pick<NamedTestRun, "configuration"> {
  /** Each as a tool names it. A run of any other command says nothing of what is asked. */
  readonly commands: readonly string[];
  readonly commit: Id<"commit">;
}
/**
 * The newest run of any of these commands at a commit: of those that showed something where one did, for a run that shows nothing takes
 * nothing back. One whose commit could not be read may have been made there. Null where there is none.
 */
export function newestRunAt({ commands, configuration, commit }: AskedRuns, made: readonly MadeTestRun[]): MadeTestRun | null {
  const there = made.filter(({ run: { intended } }) => commands.includes(intended.command) && intended.configuration === configuration && (intended.state === null || intended.state.commit === commit));
  return there.findLast(({ run, shown }) => testRunEvidence(run, shown).shows !== "nothing") ?? there.at(-1) ?? null;
}
export type ShowsNothing = Extract<TestRunEvidence, { readonly shows: "nothing" }>["why"];
/** Why the newest of these runs is evidence of nothing, whichever command it was of. Null where it shows something, or none was made. */
export function newestShowsNothing({ configuration }: Pick<NamedTestRun, "configuration">, made: readonly MadeTestRun[]): ShowsNothing | null {
  const last = made.at(-1);
  const [newest] = last === undefined ? [] : shownByRunsOf({ command: last.run.intended.command, configuration }, [last]);
  return newest?.showed.shows === "nothing" ? newest.showed.why : null;
}

/** What the project's whole test command showed, at each commit it showed something of, in the order of the results. */
export const fullTestRunsOf = (named: NamedTestRun, made: readonly MadeTestRun[]): readonly FullTestRun[] =>
  shownByRunsOf(named, made).flatMap(({ showed }) => (showed.shows === "nothing" ? [] : [{ commit: showed.commit, at: showed.at, passed: showed.shows === "passed" }]));

/** The same, each with how long it took from its call to its result. */
export const timedFullTestRuns = (named: NamedTestRun, made: readonly MadeTestRun[]): readonly (FullTestRun & { readonly seconds: number })[] =>
  made.flatMap((one) => fullTestRunsOf(named, [one]).map((full) => ({ ...full, seconds: secondsBetween(one.run.intended.at, full.at) })));

// ---- a head, and the full test runs before it

/**
 * The commits of the branch from one to its head, without that one, the oldest first, as git gave them: `elsewhere` where the one is none
 * of the branch's, `not-read` where git could not list them.
 */
export type CommitsSince =
  | "elsewhere" | "not-read"
  /** What a commit changes: prose alone; the documents a release writes, and prose with them; or anything else, which is code. */
  | readonly { readonly commit: Id<"commit">; readonly changes: "prose" | "release-documents" | "code" }[];

/** The test files that the logs of a failed run name. Null where one of them names more or fewer than it counts, or none names any: what failed is then not known. */
export function failedTestsIn(logs: readonly { readonly counted: number | null; readonly names: readonly string[] }[]): readonly string[] | null {
  const names = [...new Set(logs.flatMap((one) => one.names))];
  return names.length === 0 || logs.some((one) => one.counted !== one.names.length) ? null : names;
}
/** The test files that failed in the full test run of a commit, as the run's record names them. None where it names none. */
export const failedTestsAt = (commit: Id<"commit">, { evidence }: Pick<RunState, "evidence">): readonly string[] =>
  evidence.findLast((one) => one.name === "full-test-run" && one.commit === commit)?.failed ?? [];
/** Of these the ones that are not shown there to have failed before the run of bionic's began. */
export const failedFirstIn = (commit: Id<"commit">, run: Pick<RunState, "evidence">): readonly string[] =>
  failedTestsAt(commit, run).filter((test) => !run.evidence.some((one) => one.name === "earlier-failure" && one.commit === commit && one.value === test));
/** Whether each test that failed at a commit was shown there to have failed before the run of bionic's began. A failure that names no test was not. */
export const failedBefore = (commit: Id<"commit">, run: Pick<RunState, "evidence">): boolean => failedTestsAt(commit, run).length > 0 && failedFirstIn(commit, run).length === 0;
/** The full test run that was recorded last, with the test files that failed in it. Null where there was none. */
export function latestFullTestRun({ evidence }: Pick<RunState, "evidence">): { readonly commit: Id<"commit">; readonly failed: readonly string[] } | null {
  const made = evidence.flatMap(({ name, commit, failed }) => (name === "full-test-run" && commit !== null ? [{ commit, failed }] : []));
  return made.at(-1) ?? null;
}

/** One thing that bears on whether a head passes its tests. */
export type SaidOfHead =
  | {
    readonly kind: "full-test-run";
    readonly run: FullTestRun;
    /** Whether each test that failed in it had failed before the run of bionic's began. */
    readonly failedBefore: boolean;
    readonly since: CommitsSince;
  }
  /** The principal releases that commit although its full test run failed. */
  | { readonly kind: "released-over"; readonly commit: Id<"commit">; readonly since: CommitsSince };

export type HeadState =
  | { readonly is: "passed"; readonly run: FullTestRun }
  | { readonly is: "released-over"; readonly commit: Id<"commit"> }
  | { readonly is: "failed"; readonly run: FullTestRun }
  /** It passed at an earlier commit, and this is the first after it that changes code. */
  | { readonly is: "changed-since"; readonly run: FullTestRun; readonly changed: Id<"commit"> }
  | { readonly is: "not-known"; readonly run: FullTestRun }
  /** The newest run there was is of a commit that is not in the branch. */
  | { readonly is: "run-elsewhere"; readonly run: FullTestRun }
  | { readonly is: "never-run" };
/** Whether nothing more is owed of a full test run at the head. */
export const isPassedOrReleasedOver = (is: HeadState["is"]): is is "passed" | "released-over" => is === "passed" || is === "released-over";

/**
 * Whether the head passes its tests, by what was said in the order of the record. The newest full test run of a commit of the branch
 * decides. One that passed stands until code changes. One that failed stands until a later one passes, whatever was changed since, and the
 * principal's direction goes over it until a later run has a result of its own.
 */
export function headState(said: readonly SaidOfHead[]): HeadState {
  const newest = said.at(-1);
  if (newest?.kind === "released-over" && typeof newest.since !== "string" && newest.since.every(({ changes }) => changes === "prose")) {
    return { is: "released-over", commit: newest.commit };
  }
  const runs = said.filter((one) => one.kind === "full-test-run");
  const latest = runs.findLast(({ since }) => since !== "elsewhere");
  if (latest === undefined) {
    const elsewhere = runs.at(-1);
    return elsewhere === undefined ? { is: "never-run" } : { is: "run-elsewhere", run: elsewhere.run };
  }
  const { run, failedBefore, since } = latest;
  if (!run.passed && !failedBefore) return { is: "failed", run };
  if (typeof since === "string") return { is: "not-known", run };
  const changed = since.find(({ changes }) => changes === "code");
  return changed === undefined ? { is: "passed", run } : { is: "changed-since", run, changed: changed.commit };
}
