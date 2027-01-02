// What the tools on landings do. Each gathers what the rules ask, lets them decide, and only then changes anything: git first, and the run's
// record after it, so that the record never says of the working branch what it does not hold. bionic starts no command of the project's: the
// orchestrator types the check, and what the harness reported of it is read here.
import { consult } from "../../core/consult.ts";
import type { TaskId } from "../../core/ids.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { landingCheckPassed, releaseCheckIsTakenFromTheWorkingBranch } from "../../domain/landing/check.ts";
import { landingGetsItsEntry } from "../../domain/landing/merge.ts";
import { landingQueueOf, noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued } from "../../domain/landing/queue.ts";
import type { QueuedTask } from "../../domain/landing/types.ts";
import type { PlanHeader } from "../../domain/plan/types.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import type { RunState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { COMMANDS, type NotAnswered } from "../../system/git.ts";
import { addAndRead } from "../added.ts";
import { type Called, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { ask, askInTime, faultOfGit } from "../git-answers.ts";
import { checkOfALanding, headOfBranch, joinedBy, neededCheck, placeOfALanding } from "../landings.ts";
import { CHECKS_FROM } from "../release-checks.ts";
import { type RunUnderWay, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf } from "../runs.ts";
import { planUnderWay } from "../step-facts.ts";

type Entry = RunEntry["entry"];

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
const byGit = (error: NotAnswered): Said => ({ message: "landing-git-not-answered", facts: faultOfGit(error) });

// ---- the run of a call

/** The run a call changes, with its plan, as it stands once every landing that moved the working branch has its entry. */
interface AtWork {
  readonly under: RunUnderWay;
  readonly header: PlanHeader;
}
type Recorded = FactsByMessage["landing-not-recorded"];
const notRecorded = (kind: Recorded["kind"], task: Recorded["task"], why: string): Said => ({ message: "landing-not-recorded", facts: { kind, task, why } });
/** Adds an entry for the call. It gives back what the tool answers where that could not be done. */
async function added(run: RunState, entry: Extract<Entry, { readonly kind: Recorded["kind"] }>, called: Called): Promise<Said | null> {
  const why = notKept(await addToRun(run.run, called.caller.session, entry, called, called.call));
  return why === null ? null : notRecorded(entry.kind, "task" in entry ? entry.task : "", why);
}

/** What every one of these tools does first. Where there is no run to go on with, it gives what the tool answers. */
async function runOfTheCall(called: Called): Promise<{ readonly at: AtWork } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  if (!own.ok) return { answer: own.error };
  const at = await atWork(own.value.run, called);
  const owed = (await Promise.all(landingQueueOf(at.under.run).map(async (waiting) => landingGetsItsEntry.decide({ waiting, ...(await movedFor(waiting, at)) })))).flatMap((entry) => entry ?? []);
  if (owed.length === 0) return { at };
  for (const entry of owed) {
    const fault = await added(at.under.run, entry, called);
    if (fault !== null) return { answer: not(fault) };
  }
  const now = await openRunOf(called);
  return now.ok ? { at: await atWork(now.value.run, called) } : { answer: now.error };
}
async function atWork(run: RunState, { caller: { session }, store }: Called): Promise<AtWork> {
  const under = await runUnderWay(run, session, store);
  return { under, header: (await planUnderWay(under)).plan.header };
}
/** Whether the working branch went to the commit that was prepared for a task, and whether that commit was checked. */
async function movedFor({ task, prepared }: QueuedTask, { under, header }: AtWork): Promise<Omit<Parameters<typeof landingGetsItsEntry.decide>[0], "waiting">> {
  const { project } = under.begun;
  const branch = header.workingBranch;
  const since = prepared === null || branch === null ? null : await ask(COMMANDS.commitsSince(project, { branch, since: prepared.base }));
  if (prepared === null || since?.includes(prepared.commit) !== true) return { since, passed: false };
  const joins = await joinedBy(project, prepared);
  const place = joins === null ? null : placeOfALanding(project, { base: prepared.base, joins });
  if (place?.ok !== true) return { since, passed: false };
  const check = await checkOfALanding({ ...under, header, joined: prepared, folder: place.value.folder });
  if (!check.ok) return { since, passed: false };
  const { command } = check.value;
  return { since, passed: command === null || landingCheckPassed.decide(await neededCheck({ task, commit: prepared.commit }, place.value, command, under)) === null };
}

// ---- the commit the checks are read from

const FROM_THE_BRANCH = [releaseCheckIsTakenFromTheWorkingBranch] as const;
export async function setCheck({ given: { commit: named }, ...called }: Called & { readonly given: { readonly commit: string | null } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const { under: { run, begun: { project }, configuration }, header: { workingBranch: branch } } = own.at;
  const head = await headOfBranch(project, branch);
  if (!head.ok) return not(byGit(head.error));
  const commit = named === null ? head : await askInTime(COMMANDS.commitAt(project, { name: named }));
  if (!commit.ok) return not(byGit(commit.error));
  const isHeld = commit.value === null || head.value === null ? false : await ask(COMMANDS.isHeldBy(project, { commit: commit.value, by: head.value }));
  const refused = consult(FROM_THE_BRANCH, { branch, named: named ?? head.value ?? "", head: head.value, isHeld }, openedIn(FROM_THE_BRANCH, called), "never");
  if (refused.length > 0 || commit.value === null) return not(...refused);
  const { direction } = called;
  if (direction === null) throw new Error("the checks were to be read from another commit and the principal was not asked");

  const fault = await added(run, { kind: "setting-chosen", setting: CHECKS_FROM, value: commit.value, direction }, called);
  return fault !== null ? not(fault) : { did: true, says: [{ message: "landing-checks-set", facts: { commit: commit.value, hasCheck: !isBlank(configuration.values["release-check"] ?? "") } }] };
}

// ---- out of the queue

const OUT = [noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued] as const;
/** Why the record says a task left the queue, for a reader to put into words. Who had it done is in the entry's direction. */
const WITHDRAWN = "withdrawn";
export async function withdraw({ given: { task }, ...called }: Called & { readonly given: { readonly task: TaskId } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const before = own.at.under.run;
  const refused = consult(OUT, { queue: landingQueueOf(before), task, is: stateOfTask(before, task).is }, openedIn(OUT, called), "never");
  if (refused.length > 0) return not(...refused);

  const gone = await addAndRead(before, { kind: "landing-returned", task, reason: WITHDRAWN, direction: called.direction }, called);
  if (!gone.ok) return not(notRecorded("landing-returned", task, gone.error));
  // Another session may have landed it or taken it out since it was read.
  const queue = landingQueueOf(gone.value.run);
  if (!gone.value.counts) return not(...consult(OUT, { queue, task, is: stateOfTask(gone.value.run, task).is }, openedIn(OUT, called), "never"));
  return { did: true, says: [{ message: "landing-withdrawn", facts: { task, queue: queue.map((one) => one.task) } }] };
}
