// What the rules on a task that is to land are asked about: the worktree its work is in, where the run stands, what its record says, what its
// branch brings to the working branch, and of a task that leaves a record alone, that record. It judges nothing and changes nothing.
import { parseId, type TaskId, type WorktreeId } from "../core/ids.ts";
import { type Result, succeeded } from "../core/result.ts";
import { nameIn, pathIn } from "../core/text/paths.ts";
import { agentsHeld } from "../domain/agents/entries.ts";
import type { AgentEntry, TaskWorktree } from "../domain/agents/types.ts";
import type { Brought } from "../domain/agents/worktrees.ts";
import type { EvidenceFile } from "../domain/evidence/rules.ts";
import { headState } from "../domain/evidence/test-runs.ts";
import { taskRecordIn } from "../domain/landing/task-record.ts";
import type { Goal, Plan, ReviewQuestion, Task } from "../domain/plan/types.ts";
import type { Refusal } from "../domain/declared.ts";
import type { RunState } from "../domain/run/types.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS, type NotAnswered } from "../system/git.ts";
import { gitFolderOver, holds, isFile, resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { Called } from "./caller.ts";
import { known, worktreeOf } from "./checkout.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import { documentsOf, listsOnPlan, planOfRun, pointedFrom } from "./plan-written.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { otherSessionsOf } from "./sessions.ts";
import { mergeOf, planUnderWay, stepFacts } from "./step-facts.ts";

/** The run a call lands in, and its plan as it was read. */
export interface AtWork {
  readonly under: RunUnderWay;
  readonly read: Awaited<ReturnType<typeof planUnderWay>>;
}
export async function atWork(run: RunState, { caller: { session }, store }: Pick<Called, "caller" | "store">): Promise<AtWork> {
  const under = await runUnderWay(run, session, store);
  return { under, read: await planUnderWay(under) };
}
/** Where a path of the plan leads. */
const placeOf = (pointer: string, { under: { begun } }: AtWork): string => pointedFrom(pointer, { main: begun.project });

// ---- the worktree

/** A worktree as its record says last. */
export type OwnWorktree = Pick<TaskWorktree, "id" | "run" | "task" | "path" | "branch" | "base">;
/** Null where bionic has no record of it. */
export async function worktreeOfRecord(id: WorktreeId, store: Store): Promise<OwnWorktree | null> {
  const last = (await recordAt(worktreeOwner, { worktree: id }, store, failsOnUnread)).at(-1);
  return last === undefined ? null : { ...last, id };
}
/** That of a task that was started in one, which cannot be without a record. */
export async function worktreeStarted(id: WorktreeId, store: Store): Promise<OwnWorktree> {
  const own = await worktreeOfRecord(id, store);
  if (own === null) throw new Error(`no record says where the worktree ${id} is`);
  return own;
}
export type WorktreeFound = { readonly found: "nothing" | "no-worktree" } | { readonly found: "worktree"; readonly own: OwnWorktree };
/** The worktree a path lies in. One that bionic has no record of is none: nobody can say what it was made for. */
export async function worktreeAt(path: string, { under: { begun: { project }, store } }: AtWork): Promise<WorktreeFound> {
  const at = known(resolved(path));
  if (known(standing(at)) === null) return { found: "nothing" };
  const top = worktreeOf(at, { main: known(resolved(project)), gitFolder: known(gitFolderOver(project)) });
  const id = top === null ? null : parseId("worktree", nameIn(top));
  const own = id?.ok === true ? await worktreeOfRecord(id.value, store) : null;
  return own !== null && top !== null && holds(own.path, top) ? { found: "worktree", own } : { found: "no-worktree" };
}

// ---- where the run stands

export interface Standing extends BranchFollowed {
  readonly agents: readonly AgentEntry[];
}
/** The working branch as the rules on a full test run see it, with the questions of the reviews at its head. */
export async function standingOf({ under, read: { plan } }: AtWork): Promise<Standing> {
  const { run, session, store } = under;
  const agents = agentsHeld([session, ...await otherSessionsOf(session.session, store)]).flatMap(({ entry }) => (entry.run === run.run ? [entry] : []));
  return { ...await followedBranchOf(under, plan, agents), agents };
}
/** Whether a task mends what a review found whose question fails as it stands now. Of several readings of a question it is the last one with something to mend that fails. */
export function answersAFailedReview(task: TaskId, { resolutions, causeLinks, reviews }: RunState, { atStart: { questions } }: Standing): boolean {
  const failing = new Set([...questions].flatMap(([question, { is }]) => (is === "failing" ? reviews.findLast((one) => one.question === question && one.result !== "pass")?.file ?? [] : [])));
  return [...resolutions, ...causeLinks].some((one) => one.task === task && reviews.some(({ digest, file }) => digest === one.review && failing.has(file)));
}
/** Whether the branch the release goes into was seen to hold the head. */
export const isMerged = async ({ under: { begun }, read: { plan } }: AtWork, head: Commit | null): Promise<boolean> =>
  head !== null && (await mergeOf({ main: begun.project, head, integration: plan.header.integrationBranch })) === "seen";

// ---- its record, and the plan

/** What the task's own record says. One that is not there leaves nothing open and names no class. */
export async function recordOf(task: TaskId, { under: { begun } }: AtWork) {
  const record = pathIn(begun.recordFolder, `${task}.md`);
  return { record, ...taskRecordIn(known(await readAnyText(record)) ?? "") };
}
/** The goals of the plan that are read from a file the task leaves, each with the result that file gives. */
export async function goalsReadFrom({ artifact, files }: Pick<Task, "artifact" | "files">, at: AtWork): Promise<readonly { readonly goal: string; readonly record: string; readonly result: "reached" | "missed" | null }[]> {
  const left = new Set([...artifact === null ? [] : [artifact], ...files.map(({ path }) => path)].map((path) => placeOf(path, at)));
  const own = at.read.plan.header.goals.flatMap(({ theme, readFrom }: Goal) => (readFrom !== null && left.has(placeOf(readFrom, at)) ? [{ goal: theme, record: placeOf(readFrom, at) }] : []));
  return Promise.all(own.map(async (one) => ({ ...one, result: taskRecordIn(known(await readAnyText(one.record)) ?? "").result })));
}
/** The rules on a plan that refuse it as it stands, each once. */
export async function rulesOnPlanBroken(at: AtWork): Promise<readonly Refusal["rule"][]> {
  const { under: { run, begun: { plan: file } }, read: { text, written } } = at;
  const plan = await planOfRun({ file, document: written, present: text, at: file, pointsTo: (pointer) => placeOf(pointer, at) }, run);
  return [...new Set(listsOnPlan(plan, "never").flatMap((asked) => asked()).map(({ rule }) => rule))];
}

// ---- its branch

export interface BranchOfATask {
  /** Null where a commit is checked out and no branch. */
  readonly branch: string | null;
  readonly commit: Commit | null;
  /** What is in no commit, a file git does not track among it. */
  readonly changed: readonly string[];
  /** How many commits the working branch has not. Null where git could not count them. */
  readonly commits: number | null;
}
export async function branchIn({ path }: Pick<OwnWorktree, "path">, head: Commit): Promise<Result<BranchOfATask, NotAnswered>> {
  const [branch, commit, status, commits] = await Promise.all([askInTime(COMMANDS.branchAt(path)), askInTime(COMMANDS.commitAt(path, { name: "HEAD" })), askInTime(COMMANDS.status(path)), ask(COMMANDS.commitsAhead(path, { of: head }))]);
  if (!branch.ok) return branch;
  if (!commit.ok) return commit;
  if (!status.ok) return status;
  return succeeded({ branch: branch.value, commit: commit.value, changed: status.value.map((one) => one.path), commits });
}
/** The files a branch has and the head has not, each with the commit that put it there. A file at the top whose name is that of a folder on the disk would stand in its place. */
export async function broughtBy(project: string, { branch, commit, head }: { readonly branch: string; readonly commit: Commit; readonly head: Commit }): Promise<Result<readonly Brought[], NotAnswered>> {
  const [own, there, changes] = await Promise.all([askInTime(COMMANDS.filesAt(project, { commit })), askInTime(COMMANDS.filesAt(project, { commit: head })), ask(COMMANDS.changesSince(project, { branch, since: head }))]);
  if (!own.ok) return own;
  if (!there.ok) return there;
  const before = new Set(there.value);
  const isFolder = (path: string): boolean => !path.includes("/") && known(standing(pathIn(project, path)))?.isDirectory() === true;
  return succeeded(own.value.filter((path) => !before.has(path)).map((path) => ({ path, how: isFolder(path) ? "another-kind" : "added", commit: changes?.find(({ paths }) => paths.includes(path))?.commit ?? null })));
}

// ---- a task that leaves a record alone

/** Beside its record a task keeps its progress, and the run its judgment calls, and neither shows that the work was done. */
const SHOWS_NOTHING = /(?:\.progress\.md|(?:^|\/)assumptions\.md)$/;
/** The records among the files of a task, as the plan names them. */
export function recordsAmong({ files }: Pick<Task, "files">, at: AtWork): readonly string[] {
  const records = recordFolders(at);
  return files.flatMap(({ path }) => (!SHOWS_NOTHING.test(path) && placeOf(path, at).startsWith(`${records}/`) ? [path] : []));
}
/** The folder that holds the record folder of each run. */
const recordFolders = ({ under: { begun } }: AtWork): string => pathIn(documentsOf({ main: begun.project }), "record");
/** A record as evidence of its task. */
export function evidenceAt(named: string, at: AtWork): EvidenceFile & { readonly file: string } {
  const [path, folders] = [placeOf(named, at), recordFolders(at)];
  const isLink = known(standing(path))?.isSymbolicLink() === true;
  const [end, records] = [resolved(path), resolved(folders)];
  return { file: path, path: named, is: isLink ? "link" : isFile(path) ? "file" : "absent", inARecordFolder: end.ok && records.ok && holds(records.value, end.value), recordFolders: folders };
}
/** How many criteria the run has, and of how many something was shown. */
export async function criteriaShown({ under }: AtWork): Promise<{ readonly criteria: number; readonly shown: number }> {
  const { judged } = await stepFacts({ ...under, step: under.run.step, before: "next-step", commit: null });
  return { criteria: judged.length, shown: judged.filter(({ state }) => state !== "not-shown").length };
}
/** Those of a review's questions that are not answered for the head. */
export const notCoveredOf = (questions: readonly ReviewQuestion[], { atStart }: Standing): readonly ReviewQuestion[] => questions.filter((one) => atStart.questions.get(one)?.is !== "covered");
export const stateOfTheHead = ({ followed }: Standing): ReturnType<typeof headState> => headState(followed.said);

/** How many of the run's reviews and waivers the entry of its release leaves out, as the head holds that entry. Where there is no entry yet, nothing waits for one. */
export async function reviewsLeftOut({ under: { run, begun: { project } }, read: { plan: { header: { release } } } }: AtWork, head: Commit): Promise<Result<{ readonly release: string; readonly missing: number }, NotAnswered>> {
  const files = await askInTime(COMMANDS.filesAt(project, { commit: head }));
  if (!files.ok) return files;
  if (release === null || !files.value.includes(RELEASES)) return succeeded({ release: release ?? "", missing: 0 });
  const text = await askInTime(COMMANDS.fileAt(project, { commit: head, path: RELEASES }));
  if (!text.ok) return text;
  const entry = entryOf(release, text.value.raw);
  return succeeded({ release, missing: entry === null ? 0 : Math.max(0, run.reviews.length + run.waivers.length - reviewsListed(entry)) });
}
/** The list of the project's releases. */
const RELEASES = "CHANGELOG.md";
/** The lines of one release in the list of releases. Null where it has none. */
function entryOf(release: string, text: string): readonly string[] | null {
  const lines = text.split("\n");
  const isOfTheRelease = (line: string): boolean => line.startsWith("## ") && line.slice("## ".length).split(/[\s[\]()]+/).some((word) => word === release || word === `v${release}`);
  const from = lines.findIndex(isOfTheRelease);
  if (from < 0) return null;
  const rest = lines.slice(from + 1);
  const end = rest.findIndex((line) => line.startsWith("## "));
  return end < 0 ? rest : rest.slice(0, end);
}
function reviewsListed(entry: readonly string[]): number {
  const from = entry.findIndex((line) => line.trimEnd() === "### The reviews");
  const rest = from < 0 ? [] : entry.slice(from + 1);
  const end = rest.findIndex((line) => line.startsWith("### "));
  return (end < 0 ? rest : rest.slice(0, end)).filter((line) => line.startsWith("- ")).length;
}

/** The task of the plan with this id. */
export const taskOf = ({ tasks }: Plan, id: TaskId | null): Task | null => (id === null ? null : tasks.get(id) ?? null);
