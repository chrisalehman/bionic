// What the tools on a release do. Each gathers what the rules ask, lets them decide, and only then changes anything. bionic starts no
// command of the project's: the orchestrator types the release check, and what the harness reported of it is read here.
import { consult } from "../../core/consult.ts";
import { succeeded } from "../../core/result.ts";
import { digestOf } from "../../core/text/digest.ts";
import { releaseCheckLeavesItsCopy, releaseCheckOfAVersion, releaseCheckPassed, releaseChangesItsOwnCheck, releaseCheckReadsOneCommit, releaseRangeHoldsCommits } from "../../domain/close-out/release-check.ts";
import type { RunState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { COMMANDS, type NotAnswered } from "../../system/git.ts";
import { type Called, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { askInTime, faultOfGit } from "../git-answers.ts";
import { testRunsMadeIn } from "../landings.ts";
import { testRunsKeptUnder } from "../named-commands.ts";
import { copyOfChecks } from "../release-checks.ts";
import { checkOfTheVersion, filesOfTheCheck, hasReleaseCheck, type RunToRelease, toRelease, versionOf } from "../releases.ts";
import { runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf } from "../runs.ts";

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
const byGit = (error: NotAnswered): ToolAnswer => not({ message: "release-git-not-answered", facts: faultOfGit(error) });

// ---- the run of a call

/** The run a call is made in, with its plan, or what the tool answers where there is none to go on with. */
async function runOfTheCall(called: Called): Promise<{ readonly at: RunToRelease } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  return own.ok ? { at: await toRelease(await runUnderWay(own.value.run, called.caller.session, called.store)) } : { answer: own.error };
}
type Recorded = FactsByMessage["release-not-recorded"];
/** Adds an entry for the call. It gives what the tool says where that could not be done. */
async function added({ run }: RunState, entry: Extract<RunEntry["entry"], { readonly kind: Recorded["kind"] }>, called: Called): Promise<Said | null> {
  const why = notKept(await addToRun(run, called.caller.session, entry, called, called.call));
  return why === null ? null : { message: "release-not-recorded", facts: { kind: entry.kind, why } };
}

// ---- its check

const ONE_COMMIT = [releaseCheckReadsOneCommit] as const;
const RANGE = [releaseRangeHoldsCommits] as const;
const PASSED = [releaseCheckPassed] as const;
const CHANGES = [releaseChangesItsOwnCheck] as const;
const LEAVES = [releaseCheckLeavesItsCopy] as const;
/** What the record calls the result of the project's release check. */
const OF_THE_CHECK = "release-check";

/** Reads what the harness reported of the release check of the version, and records it. Where it was not run yet, its command is named, and the folder it is read from is made. */
export async function check(called: Called): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { at } = own;
  const { under, plan: { header: { integrationBranch: into } } } = at;
  const { begun: { project }, configuration, run } = under;
  if (!hasReleaseCheck(at)) return { did: true, says: [{ message: "release-has-no-check", facts: {} }] };

  const version = await versionOf(at);
  if (!version.ok) return byGit(version.error);
  const { head, folder } = version.value;
  const unread = consult(ONE_COMMIT, version.value, openedIn(ONE_COMMIT, called), "never");
  if (unread.length > 0 || head === null || folder === null) return not(...unread);
  const composed = await checkOfTheVersion(at, version.value);
  if (!composed.ok) return byGit(composed.error);
  const { range = null, command = null } = composed.value ?? {};
  const changed = range === null ? succeeded([]) : await askInTime(COMMANDS.filesAhead(folder, { of: range.base }));
  const commits = range === null ? succeeded(0) : await askInTime(COMMANDS.commitsAhead(folder, { of: range.base }));
  if (!changed.ok) return byGit(changed.error);
  if (!commits.ok) return byGit(commits.error);
  const empty = consult(RANGE, { into, head, range, commits: commits.value }, openedIn(RANGE, called), "never");
  if (empty.length > 0 || range === null || command === null) return not(...empty);

  const copy = await copyOfChecks(project, range.base);
  if (!copy.ok) return byGit(copy.error);
  const made = await testRunsMadeIn(testRunsKeptUnder(version.value.worktree), under);
  const result = releaseCheckOfAVersion.decide({ commit: head, command, configuration: digestOf(configuration.bytes), made });
  const notPassed = consult(PASSED, result, openedIn(PASSED, called), "never");
  const left = notPassed.length > 0 ? [] : consult(LEAVES, copy.value, openedIn(LEAVES, called), "never");
  const value = notPassed.length + left.length === 0 ? "passed" : left.length > 0 || result.showed?.shows === "failed" ? "failed" : null;
  if (value !== null && run.evidence.findLast(({ name, commit }) => name === OF_THE_CHECK && commit === head)?.value !== value) {
    const fault = await added(run, { kind: "evidence-recorded", step: run.step, name: OF_THE_CHECK, value, failed: [], commit: head, file: null }, called);
    if (fault !== null) return not(fault);
  }
  const weaker = consult(CHANGES, { base: range.base, changed: filesOfTheCheck(at, changed.value) }, [], "never");
  if (value !== "passed") return not(...notPassed, ...left, ...weaker, { message: "release-check-to-run", facts: { folder, copy: copy.value.folder } });
  return { did: true, says: [{ message: "release-check-counts", facts: { commit: head, base: range.base, from: range.from.is, tag: range.from.is === "tag" ? range.from.tag : "" } }, ...weaker] };
}
