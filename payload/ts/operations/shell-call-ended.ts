// What bionic keeps and says once a shell call was reported to end, for the event after a call and the one after a call that failed. The
// report is joined to what the event before the call recorded by the call's id and by nothing else, since another plugin may have
// rewritten the command. What the command printed is kept nowhere: of a failure the line with its exit code is.
import type { RawText } from "../core/calls.ts";
import { consult } from "../core/consult.ts";
import type { AgentId, SessionId, ToolCallId, WorktreeId } from "../core/ids.ts";
import { maskCommand } from "../core/mask.ts";
import { slotsGivenBackAtTheEnd } from "../domain/admission/slot-rules.ts";
import { isActive } from "../domain/agents/session-state.ts";
import type { ActiveSession } from "../domain/agents/types.ts";
import type { AddedContext } from "../domain/declared.ts";
import { callThatShowsAFailure, passingTestRunNeedsAShownFailure, resultOfATestRun, testRunIsOfCommittedCode, testRunRanToItsEnd } from "../domain/evidence/rules.ts";
import { type EndOfShellCall, hasEnded, shownFailure } from "../domain/evidence/test-runs.ts";
import type { TestRun } from "../domain/evidence/types.ts";
import { addEntry, type ChangeResult, notKept } from "../formats/change.ts";
import { type TestRunEntry, testRuns } from "../formats/records/test-runs.ts";
import { COMMANDS } from "../system/git.ts";
import { resolved } from "../system/paths.ts";
import { admissionEntries, endSlots } from "./admission.ts";
import type { Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { checkoutOf, known, projectHere, worktreeOf } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { tried } from "./kept.ts";
import { type StateOfAWorktree, stateOfAWorktree, testRunsKeptUnder } from "./named-commands.ts";
import { testRunsKept } from "./run-read.ts";
import { addToSession, sessionOf } from "./sessions.ts";
import { keepUnadmittedCommits } from "./unadmitted-commits.ts";

/** A shell call, as the harness reports that it ended. */
export interface EndedShellCall {
  readonly session: SessionId;
  /** The agent that made the call. Null for the main thread. */
  readonly agent: AgentId | null;
  readonly toolCall: ToolCallId;
  /** The folder the shell stands in after the call. */
  readonly folder: string;
  /** As it ran, which is not as it was typed where another plugin rewrote it. */
  readonly command: RawText;
  readonly end: EndOfShellCall;
}

/**
 * Keeps what the call showed and gives what is to be said of it. In a session in which bionic is not active nothing was recorded before
 * the call, so nothing is now. The slot of a heavy command is given back whatever else failed, for the command is over, and the fault is
 * told after. One that went on in the background, or of which that is not known, may still be at work, and its slot lapses by itself.
 */
export async function shellCallEnded(call: EndedShellCall, working: Working): Promise<readonly AddedContext[]> {
  const showed = await tried(shownBy(call, working));
  if (showed.ok && !showed.value.isActive) return [];
  if (hasEnded(call.end)) await endSlots(slotsGivenBackAtTheEnd.decide({ entries: await admissionEntries(working.store), ended: { command: call.toolCall } }), working);
  if (!showed.ok) throw new Error(showed.error);
  return showed.value.says;
}

async function shownBy(call: EndedShellCall, working: Working): Promise<{ readonly isActive: boolean; readonly says: readonly AddedContext[] }> {
  const session = await sessionOf(call.session, working.store);
  if (!isActive(session)) return { isActive: false, says: [] };
  const { end, toolCall } = call;
  const exitLine = exitLineOf(end);
  const showsAFailure = callThatShowsAFailure.decide(end);
  if (showsAFailure && exitLine !== null) must(await addToSession(call.session, { kind: "failure-shown", shellCall: toolCall, exitLine }, working, toolCall));
  const passed = resultOfATestRun.decide(end) === "passed";
  // Only its first report is kept: a second one sent late would stand over that of a later call of the same command.
  if (session.failingCommandsUnreported.includes(toolCall) && (showsAFailure || passed)) {
    must(await addToSession(call.session, { kind: "failing-command-reported", shellCall: toolCall, as: passed ? "passed" : "failed" }, working, toolCall));
  }
  // A command that failed may have made no commit, and the head would then be one that was let through.
  if (!end.failed) await keepUnadmittedCommits({ ...call, session }, working);
  return { isActive: true, says: await ofTheTests(call, session, working) };
}
const exitLineOf = (end: EndOfShellCall): string | null => (end.failed && end.exitCode !== null ? `Exit code ${end.exitCode}` : null);
function must(change: ChangeResult): void {
  const fault = notKept(change);
  if (fault !== null) throw new Error(`what the command showed was not recorded: ${fault}`);
}

// ---- a test run

export const TEST_RUN = [testRunRanToItsEnd, testRunIsOfCommittedCode] as const;
/** Of a run of the tests that is evidence of nothing, one of them says so, and why. */
export const SHOWS_NOTHING = [...TEST_RUN, passingTestRunNeedsAShownFailure] as const;

/** A call for which the event before it recorded no test run is none. The first report of one counts, so a second leaves no entry. */
async function ofTheTests(call: EndedShellCall, session: ActiveSession, working: Working): Promise<readonly AddedContext[]> {
  const made = async (): Promise<TestRun | undefined> => (await testRunsKept(working.store)).find((one) => one.call === call.toolCall);
  const run = await made();
  if (run === undefined) return [];
  const report = reportOf(call.end);
  if (run.reported === null && report !== null) {
    const entry = { kind: "test-run-reported", report, ran: maskCommand(call.command), state: await stateNow(call.folder, run.worktree) } as const;
    must(await byThisCore(working, (by) => addEntry(testRuns, { worktree: run.worktree }, { ...by, session: call.session, call: call.toolCall, override: null, entry })));
  }
  return consult(SHOWS_NOTHING, { run: await made() ?? run, shown: shownFailure(session) }, [], "never");
}
/** Null for a run of no result, which leaves no report. */
function reportOf(end: EndOfShellCall): Extract<TestRunEntry["entry"], { readonly kind: "test-run-reported" }>["report"] | null {
  const [result, exitLine] = [resultOfATestRun.decide(end), exitLineOf(end)];
  if (result === "passed") return { as: "passed" };
  return result === "failed" && exitLine !== null ? { as: "failed", exitLine } : null;
}

/** The worktree of a run as it stands after it. Where the shell stands in another one by then, it was not read. */
async function stateNow(folder: string, ofTheRun: WorktreeId): Promise<StateOfAWorktree> {
  const checkout = checkoutOf(projectHere());
  const worktree = worktreeOf(known(resolved(folder)), checkout);
  if (testRunsKeptUnder(worktree) !== ofTheRun) return null;
  const top = worktree ?? checkout.main;
  return stateOfAWorktree(top, await ask(COMMANDS.commitAt(top, { name: "HEAD" })));
}
