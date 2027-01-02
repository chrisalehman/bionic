// What the tools on the full test run do: one says whether it is due and how the last one ended, and the other has time limits that were
// missed measured again. Neither starts a command of the project: each names it, and it is typed through the shell tool.
import { consult } from "../../core/consult.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { agentsHeld } from "../../domain/agents/entries.ts";
import { failedTestsAt, headState } from "../../domain/evidence/test-runs.ts";
import { fullTestRunIsDue, fullTestRunIsTold, fullTestRunWaitsForWorkUnderWay, placesBeforeTheNextFullTestRun } from "../../domain/landing/full-test-runs.ts";
import {
  limitsMeasured, missedLimitsAreThereToMeasure, missedTimeLimitIsCleared, NO_RESULT, printedByTheRun, resultOfTheTimedTests, standOfTheTimedTests, timedTestsHaveAResult, type TimedTests,
} from "../../domain/landing/timed-tests.ts";
import { runCanBeRead } from "../../domain/run/rules.ts";
import type { RunState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import { readAnyText } from "../../system/files.ts";
import { type Called, did, not, openedIn, type ToolAnswer } from "../caller.ts";
import { type BranchFollowed, changeOf, followedBranchOf, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout, runOf } from "../runs.ts";
import { otherSessionsOf } from "../sessions.ts";
import { planUnderWay } from "../step-facts.ts";
import type { ReportedTimedRun } from "../timed-tests.ts";

type Says = ToolAnswer["says"];
type Known = Pick<Called, "caller" | "store">;

/**
 * The working branch as the run's own session follows it, whoever asks: a run of its tests goes on in that session's turn. Where the
 * project's configuration cannot be read it may name another command than the one that would be told, and where git cannot be asked a run may
 * be under way already, so none is.
 */
async function branchNow(run: RunState, { caller, store }: Known): Promise<Result<BranchFollowed & { readonly branch: string | null }, ToolAnswer>> {
  const under = await runUnderWay(run, run.orchestrator ?? caller.session, store);
  const notKnown = (why: string) => failed(not({ message: "test-commands-not-known", facts: { run: run.run, why } }));
  if (!under.configuration.isRead) return notKnown("the configuration of the project, .bionic/config.yaml, cannot be read");
  let isWhole = true;
  const others = await otherSessionsOf(under.session.session, store, () => { isWhole = false; });
  const { plan } = await planUnderWay(under);
  const seen = await followedBranchOf(under, plan, agentsHeld([under.session, ...others]).map(({ entry }) => entry));
  const { underWay } = seen.followed;
  if (typeof underWay !== "boolean") return notKnown(underWay.unread);
  // An agent of a session that cannot be read may be at work.
  const followed = isWhole ? seen.followed : { ...seen.followed, work: null };
  return succeeded({ ...seen, followed, runs: { ...seen.runs, due: fullTestRunIsDue.decide(followed) }, branch: plan.header.workingBranch });
}

const WAITS = [fullTestRunWaitsForWorkUnderWay] as const;
const TOLD = [fullTestRunIsTold] as const;
/** The command that is to be typed now, or what it waits for. Nothing where none is due. */
function nextCommand({ runs, followed: { work } }: BranchFollowed, called: Pick<Called, "opened">): { readonly waits: boolean; readonly says: Says } {
  const waits = consult(WAITS, { ...runs, work }, openedIn(WAITS, called), "never");
  return waits.length > 0 ? { waits: true, says: waits } : { waits: false, says: consult(TOLD, runs, [], "never") };
}

// ---- whether the full test run is due

export async function regressionStatus(called: Called): Promise<ToolAnswer> {
  const asked = await runAskedAbout(called);
  if (!asked.ok) return asked.error;
  const { run, plan } = asked.value;
  if (run.closed !== null) return did({ message: "regression-of-closed-run", facts: { run: run.run } });
  if (plan === null) return not(...consult(UNREAD, { run: run.run, record: "read", plan: "absent" }, openedIn(UNREAD, called), "never"));

  const seen = await branchNow(run, called);
  if (!seen.ok) return seen.error;
  const now = seen.value;
  const { followed, runs: { due, timed }, nothing } = now;
  const state = headState(followed.said);
  const at = state.is === "never-run" ? null : state.is === "released-over" ? state.commit : state.run.commit;
  const places = placesBeforeTheNextFullTestRun({ branch: followed, open: [] });
  const stand = standOfTheTimedTests(timed, followed.setting);
  return did(
    {
      message: "regression-status",
      facts: {
        branch: now.branch ?? "", head: followed.head ?? "", state: state.is, at: at ?? "", failed: at === null ? [] : failedTestsAt(at, run), changed: state.is === "changed-since" ? state.changed : "",
        due: due.due === true ? "due" : due.due === false ? due.why : "not-known", count: places?.count ?? 0, landed: places?.landed ?? 0,
      },
    },
    ...(nothing.full === null || followed.underWay ? [] : [{ message: "test-run-shows-nothing", facts: { of: "full", why: nothing.full } } as const]),
    ...(stand.is === "none" || stand.is === "never" ? [] : [{ message: "timed-tests-stand", facts: stand } as const]),
    ...(nothing.timed === null || timed.is === "under-way" ? [] : [{ message: "test-run-shows-nothing", facts: { of: "timed", why: nothing.timed } } as const]),
    ...nextCommand(now, called).says,
  );
}
const UNREAD = [runCanBeRead] as const;

// ---- the time limits that were missed

const MEASURED = [missedLimitsAreThereToMeasure] as const;
const READ = [timedTestsHaveAResult] as const;
const CLEARED = [missedTimeLimitIsCleared] as const;

/**
 * What the last run of the timed tests printed is read and recorded first, and what is to be typed next is worked out from the run as it
 * then stands. So the same call again reads the run that was typed in between, and measures nothing twice.
 */
export async function measureAgain(called: Called): Promise<ToolAnswer> {
  const open = await openRunOf(called);
  if (!open.ok) return open.error;
  const { run } = open.value;
  const seen = await branchNow(run, called);
  if (!seen.ok) return seen.error;
  const now = seen.value;
  const nothingToMeasure = consult(MEASURED, { timed: now.runs.timed, setting: now.followed.setting }, openedIn(MEASURED, called), "never");
  if (nothingToMeasure.length > 0) return not(...nothingToMeasure, ...nextCommand(now, called).says);
  const { runs: { timed }, timedRun } = now;
  if (timed.is !== "not-read" || timedRun === null) {
    const { waits, says } = nextCommand(now, called);
    return { did: !waits, says };
  }
  return resultRead(run, { timed, timedRun }, called);
}

interface ToRead {
  readonly timed: Extract<TimedTests, { readonly is: "not-read" }>;
  readonly timedRun: ReportedTimedRun;
}
async function resultRead(run: RunState, { timed: { commit, command, again }, timedRun: { file, begunAt, endedAt, ...of } }: ToRead, called: Called): Promise<ToolAnswer> {
  const { call, caller: { session }, store } = called;
  const ran = { ...of, again };
  const text = await readAnyText(file);
  // Asked after the reading, so a change made meanwhile shows too.
  const changed = changeOf(file);
  const output = !text.ok || (text.value !== null && changed === null) ? "not-read" : text.value === null || changed === null ? null : { at: changed, printed: text.value };
  const notAResult = consult(READ, { commit, command, file, output, begunAt, endedAt, ran }, openedIn(READ, called), "never");
  const own = printedByTheRun({ output, begunAt, endedAt });
  if ("why" in own) return not(...notAResult);
  const printed = { ...ran, ...own };
  const read = resultOfTheTimedTests.decide(printed);
  const limits = read?.limits ?? [];
  const fault = notKept(await addToRun(run.run, session, { kind: "evidence-recorded", step: run.step, name: "timed-test-run", value: read?.result ?? NO_RESULT, failed: limits, commit, file }, called, call));
  if (fault !== null) return not(...notAResult, { message: "timed-tests-not-recorded", facts: { commit, fault } });
  if (read === null) return not(...notAResult);
  const after = await runOf(run.run, store);
  if (after === null) throw new Error(`the run ${run.run} was taken away while it was read`);
  const measured: Says = [
    { message: "timed-tests-read", facts: { commit, result: read.result, limits, file } },
    ...(again === null ? [] : limitsMeasured(printed, again).flatMap((one) => consult(CLEARED, one, openedIn(CLEARED, called), "never"))),
  ];
  const seen = await branchNow(after, called);
  if (!seen.ok) return did(...measured, ...seen.error.says);
  const next = seen.value;
  const { says } = nextCommand(next, called);
  const isOver = next.runs.timed.is === "passed" || says.length > 0;
  return did(
    ...measured, ...says,
    ...(isOver ? [] : [{ message: "timed-tests-stand", facts: standOfTheTimedTests(next.runs.timed, next.followed.setting) } as const]),
  );
}
