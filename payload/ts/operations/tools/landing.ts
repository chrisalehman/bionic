// What the tools on landings do. Each gathers what the rules ask, lets them decide, and only then changes anything: git first, and the run's
// record after it, so that the record never says of the working branch what it does not hold. bionic starts no command of the project's: the
// orchestrator types the check, and what the harness reported of it is read here.
import { consult } from "../../core/consult.ts";
import type { TaskId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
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
import { wordingOfMessage } from "../../messages/message.ts";
import { COMMANDS, type NotAnswered } from "../../system/git.ts";
import type { Called, Said, ToolAnswer } from "../caller.ts";
import { ask, askInTime } from "../git-answers.ts";
import { checkOfALanding, headOfBranch, joinedBy, neededCheck, placeOfALanding } from "../landings.ts";
import { CHECKS_FROM } from "../release-checks.ts";
import { type RunUnderWay, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf } from "../runs.ts";
import { planUnderWay } from "../step-facts.ts";

type Entry = RunEntry["entry"];

const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
/** Why git did nothing, and its own words or the settings it was kept back for. What git says may hold a secret. */
function byGit(error: NotAnswered): Said {
  const said = "settings" in error ? error.settings.map(({ name, file }) => `${name} in ${file}`).join(", ") : "said" in error ? maskCommand(error.said) : "path" in error ? error.path : "";
  return { message: "landing-git-not-answered", facts: { why: error.why, said } };
}

// ---- the run of a call

/** The run a call changes, with its plan, as it stands once every landing that moved the working branch has its entry. */
interface AtWork {
  readonly under: RunUnderWay;
  readonly header: PlanHeader;
}
/** Adds an entry for the call. It gives back what the tool answers where that could not be done. */
async function added(run: RunState, entry: Entry, what: string, called: Called): Promise<Said | null> {
  const why = notKept(await addToRun(run.run, called.caller.session, entry, called, called.call));
  return why === null ? null : { message: "landing-not-recorded", facts: { what, why } };
}

/** What every one of these tools does first. Where there is no run to go on with, it gives what the tool answers. */
async function runOfTheCall(called: Called): Promise<{ readonly at: AtWork } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  if (!own.ok) return { answer: own.error };
  const at = await atWork(own.value.run, called);
  const owed = (await Promise.all(landingQueueOf(at.under.run).map(async (waiting) => landingGetsItsEntry.decide({ waiting, ...(await movedFor(waiting, at)) })))).flatMap((entry) => entry ?? []);
  if (owed.length === 0) return { at };
  for (const entry of owed) {
    const fault = await added(at.under.run, entry, `The landing of ${entry.task}`, called);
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
  const refused = consult(FROM_THE_BRANCH, { branch, named: named ?? head.value ?? "", head: head.value, isHeld }, [], "never");
  if (refused.length > 0 || commit.value === null) return not(...refused);
  const { direction } = called;
  if (direction === null) throw new Error("the checks were to be read from another commit and the principal was not asked");

  const fault = await added(run, { kind: "setting-chosen", setting: CHECKS_FROM, value: commit.value, direction }, "The commit the checks are read from", called);
  return fault !== null ? not(fault) : { did: true, says: [{ message: "landing-checks-set", facts: { commit: commit.value, hasCheck: !isBlank(configuration.values["release-check"] ?? "") } }] };
}

// ---- out of the queue

const OUT = [noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued] as const;
const LANDED = [noWithdrawalOfLandedTask] as const;
export async function withdraw({ given: { task }, ...called }: Called & { readonly given: { readonly task: TaskId } }): Promise<ToolAnswer> {
  const own = await runOfTheCall(called);
  if ("answer" in own) return own.answer;
  const before = own.at.under.run;
  const refused = consult(OUT, { queue: landingQueueOf(before), task, is: stateOfTask(before, task).is }, [], "never");
  if (refused.length > 0) return not(...refused);

  const reason = wordingOfMessage({ message: "landing-taken-back", facts: {} });
  const fault = await added(before, { kind: "landing-returned", task, reason, direction: called.direction }, `That ${task} was taken out of the landing queue`, called);
  if (fault !== null) return not(fault);
  // A landing of it may have been under way, and what landed first stays landed.
  const now = await runOfTheCall(called);
  if ("answer" in now) return now.answer;
  const { run } = now.at.under;
  const landed = consult(LANDED, { task, is: stateOfTask(run, task).is }, [], "never");
  return landed.length > 0 ? not(...landed) : { did: true, says: [{ message: "landing-withdrawn", facts: { task, queue: landingQueueOf(run).map((one) => one.task) } }] };
}
