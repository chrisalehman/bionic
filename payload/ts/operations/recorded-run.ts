// A run as a report looks back on it: which run is meant, all that was recorded of it, read once from the store, and what the account of
// its time rests on. What of it counts, and up to when, is the domain's to say.
import { consult } from "../core/consult.ts";
import type { RunName } from "../core/ids.ts";
import { maskCommand } from "../core/mask.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { digestOf } from "../core/text/digest.ts";
import { byBytes } from "../core/text/order.ts";
import type { Timestamp } from "../core/time.ts";
import type { NamedTestRun } from "../domain/evidence/test-runs.ts";
import { readPlan, soundOf } from "../domain/plan/reader.ts";
import { PLAN } from "../domain/plan/steps.ts";
import type { Plan } from "../domain/plan/types.ts";
import { type RecordedRun, reportIsOfOneRun, runOfAReport, upToItsEnd } from "../domain/report/run-of-a-report.ts";
import { accountOfTheTime } from "../domain/report/time.ts";
import type { TimeAccount } from "../domain/report/types.ts";
import type { PlannedWork } from "../domain/report/work.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { runOfAReading } from "../domain/run/rules.ts";
import { openAmong } from "../domain/run/session.ts";
import { documentCopy } from "../formats/claims/document-copy.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { pathOf, read } from "../formats/format.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { COMMANDS } from "../system/git.ts";
import { readKept, type Store } from "../system/store.ts";
import { type Called, not, type ToolAnswer } from "./caller.ts";
import { toldByGit } from "./git-answers.ts";
import { failsOnUnread, idsKept, recordAt, tried, valueAt, valuesOf } from "./kept.ts";
import { commandOf, configurationOf, mustBeRead, type ReadConfiguration, withChoices } from "./run-read.ts";
import { factsOf, runAskedAbout, runsOf, toldOfUnread } from "./runs.ts";
import { keptOf } from "./sessions.ts";

/** A run to report on, with all that was recorded of it. */
export interface ReportedOn {
  readonly recorded: RecordedRun;
  /** Null where no file is there, and for a closed run also where it cannot be read. */
  readonly plan: WrittenDocument | null;
}
/**
 * The run a report is of, or what the tool answers where there is none to tell of. The event before the call found the run that was named,
 * the caller's own or the one open run; where it found none, the run that was closed last is looked back on.
 */
export async function runReportedOn({ caller, clock, store }: Pick<Called, "caller" | "clock" | "store">): Promise<Result<ReportedOn, ToolAnswer>> {
  const chosen = caller.run === null ? await runLookedBackOn(store) : succeeded(caller.run);
  if (!chosen.ok) return chosen;
  const found = await runAskedAbout({ caller: { ...caller, run: chosen.value }, store });
  if (!found.ok) return found;
  const recorded = await tried(recordedRun(chosen.value, clock.now(), store));
  if (!recorded.ok) return failed(not({ message: "report-not-made", facts: { run: chosen.value, why: recorded.error } }));
  return succeeded({ recorded: recorded.value, plan: found.value.plan });
}

async function runLookedBackOn(store: Store): Promise<Result<RunName, ToolAnswer>> {
  const { runs, unread } = await runsOf(store);
  const open = openAmong(runs);
  const of = runOfAReport.decide({ of: runOfAReading.decide({ named: null, own: { found: "none" }, open }), runs });
  const notRead = toldOfUnread(unread);
  if (of.found !== "one") return failed(not(...consult([reportIsOfOneRun] as const, of, [], "never"), ...notRead));
  // One that cannot be read may be open, or be the one that was closed last, so none is chosen in its place.
  return notRead.length === 0 ? succeeded(of.run) : failed(not({ message: "run-not-named", facts: { open } }, ...notRead));
}

/**
 * Everything that was recorded of a run up to its end, or to now while it is open. It throws where anything of it cannot be read: a figure
 * worked out from the rest would be a wrong one, and nobody would see it.
 */
export async function recordedRun(run: RunName, now: Timestamp, store: Store): Promise<RecordedRun> {
  const begun = await valueAt(runBegun, { run }, store, failsOnUnread);
  if (begun === null) throw new Error(`the run ${run} was taken away while it was read`);
  const facts = await factsOf(run, begun, store);
  const sessions = [...new Set(entriesOfKind(facts.entries, "orchestrator-named").map(({ session }) => session))];
  const inWorktrees = await valuesOf(await idsKept(testRuns.place, store), (worktree) => recordAt(testRuns, { worktree }, store, failsOnUnread));
  // A session that only ran tests before the run began says nothing of the run.
  const testing = [...inWorktrees.values()].flat().filter(({ at }) => at >= begun.at).map(({ session }) => session);
  const kept = await keptOf([...sessions, ...testing], store, failsOnUnread);
  return upToItsEnd({ ...facts, sessions, kept, testRuns: inWorktrees, now });
}

/** Each text of the plan that the principal approved, from the copies the store keeps by their digest. With one that is not there none says what was added since. */
export async function plansApproved(entries: readonly RunEntry[], store: Store): Promise<PlannedWork["approvedPlans"]> {
  const given = entriesOfKind(entries, "approval-given").filter(({ of, early }) => of === PLAN && !early);
  const plans = await Promise.all(given.map(async ({ documents: [digest] }): Promise<Plan | null> => {
    if (digest === undefined) return null;
    const copy = read(documentCopy, await readKept(pathOf(store.protected, documentCopy.place, { digest })), digest);
    const text = copy.ok && copy.value.found ? readWrittenDocument({ ok: true, value: copy.value.value }) : null;
    return text?.ok === true && text.value.found ? soundOf(readPlan(text.value.value)) : null;
  }));
  const found = plans.flatMap((plan) => plan ?? []);
  return found.length === plans.length ? found : "not-read";
}

// ---- where its time went

/** The plan of a run that is reported on, with the settings the principal chose since. Null where there is none that can be read as one. */
export function planReportedOn({ recorded: { state }, plan }: ReportedOn): Plan | null {
  const reading = plan === null ? null : readPlan(withChoices(plan, state.settings));
  return reading?.valid === true ? reading.plan : null;
}

/**
 * The account of the run's time. Without a plan no task has minutes to be held against. How long tasks waited for room on the machine is
 * recorded nowhere. It throws where test runs were made and it is not known which of them were of all the tests, for the settings cannot be read or git does not say.
 */
export async function timeOf(recorded: RecordedRun, plan: Plan | null, store: Store): Promise<TimeAccount> {
  const fullTestRun = recorded.testRuns.length === 0 ? null : await fullTestRunOf(recorded, plan, store);
  return accountOfTheTime.decide({ run: recorded, planned: [...plan?.tasks.values() ?? []], fullTestRun, waitsForRoom: null });
}

/** The run of all the tests by its command, as the records name it. */
export const fullTestRunBy = (command: string, { bytes }: Pick<ReadConfiguration, "bytes">): NamedTestRun => ({ command: maskCommand({ raw: command }), configuration: digestOf(bytes) });
/** The same as the project has it now, null where it has none. The command may name the project's test files, and those are the ones at the run's newest commit that is still there. */
async function fullTestRunOf({ state: { run, tasks } }: RecordedRun, plan: Plan | null, store: Store): Promise<NamedTestRun | null> {
  const begun = await valueAt(runBegun, { run }, store, failsOnUnread);
  if (begun === null) throw new Error(`the run ${run} was taken away while it was read`);
  const { project } = begun;
  const newest = [...tasks.values()].flatMap((task) => (task.is === "landed" ? [task.landed] : [])).toSorted((one, other) => byBytes(one.at, other.at)).at(-1)?.commit ?? null;
  const branch = plan?.header.workingBranch ?? null;
  const [configuration, commits] = await Promise.all([
    configurationOf(project).then(mustBeRead),
    Promise.all([branch === null ? null : `refs/heads/${branch}`, newest, plan?.header.base ?? null].map((name) => (name === null ? null : toldByGit(COMMANDS.commitAt(project, { name }))))),
  ]);
  const commit = commits.find((one) => one !== null) ?? null;
  if (commit === null) throw new Error("git knows none of the run's commits, so which test runs were of all the tests is not known");
  const command = await commandOf(project, commit, configuration.values);
  return command === null ? null : fullTestRunBy(command, configuration);
}
