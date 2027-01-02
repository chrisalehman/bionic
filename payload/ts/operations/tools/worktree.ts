// What the tools on worktrees do: one is made on a branch of its own, is given to an agent, and goes while its branch stays. Each asks the
// rules before it changes anything, and git makes and removes the folder. What is made is recorded at once, for a worktree that no record
// speaks of is nobody's.
import { consult } from "../../core/consult.ts";
import { type OwnedPath, parseId, type RunName, type WorktreeId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { type Result, succeeded } from "../../core/result.ts";
import { folderOf, isUnder, isWithin, nameIn, pathIn } from "../../core/text/paths.ts";
import { readBrief } from "../../domain/agents/brief-reader.ts";
import { taskOfStart } from "../../domain/agents/briefs.ts";
import {
  noChangeToWhatIsNoWorktree, noChangeToWorktreeOfAnotherRun, noRemovalWithUncommittedWork, noWorktreeBeforeBrief, noWorktreeForIntegration, noWorktreeFromUnknownCommit, noWorktreeOnExistingBranch,
  noWorktreeOnUnfitBranchName, noWorktreeOverWhatStands, noWorktreeWithoutRoom,
} from "../../domain/agents/worktrees.ts";
import type { Task } from "../../domain/plan/types.ts";
import type { RunState } from "../../domain/run/types.ts";
import { addEntry, notKept } from "../../formats/change.ts";
import { renderedDocument } from "../../formats/documents/rendered-document.ts";
import { pathOf, read } from "../../formats/format.ts";
import { type WorktreeOwner, worktreeOwner } from "../../formats/records/worktree-owner.ts";
import { readEnvironment } from "../../system/environment.ts";
import { type Commit, COMMANDS, type GitCommand, type NotAnswered } from "../../system/git.ts";
import { freeDiskAt, roomTakenBy } from "../../system/load.ts";
import { type NotOwned, worktreesFolder } from "../../system/owned.ts";
import { resolved, standing } from "../../system/paths.ts";
import { deadlineIn } from "../../system/signals.ts";
import { passOverWorktrees, readKept, type Store } from "../../system/store.ts";
import { namedPath } from "../asked.ts";
import { byThisCore, type Called, openedIn, type ToolAnswer } from "../caller.ts";
import { type Checkout, checkoutOf, known, projectOf, worktreeOf } from "../checkout.ts";
import { askInTime } from "../git-answers.ts";
import { failsOnUnread, recordAt, tried, why } from "../kept.ts";
import { runUnderWay } from "../run-read.ts";
import { openRunOf } from "../runs.ts";
import { planUnderWay } from "../step-facts.ts";

type Said = ToolAnswer["says"];

// ---- where a call is made

/** The main checkout of the project, with the git folder its worktrees share. */
export function checkoutHere(): Checkout {
  const project = projectOf(readEnvironment());
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  return checkoutOf(project.value);
}
/** What git answered. Nothing is decided on what it did not say. */
async function saidByGit<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await askInTime(command);
  if (answer.ok) return answer.value;
  const { why: code, said } = faultOfGit(answer.error);
  throw new Error(`git did not answer: ${code}${said === "" ? "" : `, ${said}`}`);
}
/** Why git did nothing, and its own words or the settings it was kept back for. What git says may hold a secret. */
export function faultOfGit(error: NotAnswered): { readonly why: string; readonly said: string } {
  if ("settings" in error) return { why: error.why, said: error.settings.map(({ name, file }) => `${name} in ${file}`).join(", ") };
  return { why: error.why, said: "said" in error ? maskCommand(error.said) : "path" in error ? error.path : "" };
}

/** The text of the brief bionic made under an agent's name in a run. Null where it made none. */
export async function briefUnder(name: string, run: RunName, store: Store): Promise<string | null> {
  const document = parseId("document", name);
  if (!document.ok) return null;
  const file = read(renderedDocument, await readKept(pathOf(store.state, renderedDocument.place, { run, document: document.value })));
  if (!file.ok) throw new Error(`the brief of ${name} was not read: ${why(file.error)}`);
  return file.value.found ? file.value.value.body : null;
}

// ---- making one

/** What a worktree is to be. */
export interface ToMake {
  readonly base: string;
  readonly branch: string;
  /** The folder it is put in. Null for the one worktrees are kept in. */
  readonly parent: string | null;
  /** The name of the agent it is for. */
  readonly agent: string | null;
}
type Input<Rule extends { readonly decide: (input: never) => unknown }> = Parameters<Rule["decide"]>[0];

const FOR_A_TASK = [noWorktreeBeforeBrief, noWorktreeForIntegration] as const;
const FROM = [noWorktreeFromUnknownCommit] as const;
const FIT = [noWorktreeOnUnfitBranchName] as const;
const NEW = [noWorktreeOnExistingBranch] as const;
const FREE = [noWorktreeOverWhatStands] as const;
const ROOM = [noWorktreeWithoutRoom] as const;

/** A worktree that was made, as its record has it, or what kept it from being made. */
export type Made = { readonly made: NewOwner; /** What the person has to know of it beside that. */ readonly beside: Said } | { readonly refused: Said };

export async function createWorktree({ given, ...called }: Called & { readonly given: ToMake }): Promise<ToolAnswer> {
  const one = await worktreeMade(given, called);
  if ("refused" in one) return { did: false, says: one.refused };
  const { path, branch, base, agentName, task } = one.made;
  return { did: true, says: [{ message: "worktree-created", facts: { path, branch, base, agent: agentName ?? "", task: task ?? "" } }, ...one.beside] };
}

export async function worktreeMade(asked: ToMake, called: Called): Promise<Made> {
  const own = await openRunOf(called);
  if (!own.ok) return { refused: own.error.says };
  const { run } = own.value;
  const checkout = checkoutHere();
  const { main } = checkout;
  const { base, branch, agent } = asked;

  const of = agent === null ? NO_TASK : await taskOfAgent(agent, run, called);
  const from = await askInTime(COMMANDS.commitAt(main, { name: base }));
  // Where git is kept back from this question it is kept back from every one.
  if (!from.ok) return { refused: [{ message: "worktree-not-created", facts: { path: "", branch, ...faultOfGit(from.error) } }] };
  const commit = from.value;
  const isTaken = await saidByGit(COMMANDS.takesForABranch(main, { name: branch }));
  const place = isTaken ? placeFor(asked, checkout) : null;
  if (place?.ok === false) return { refused: [{ message: "worktree-has-no-place", facts: { parent: asked.parent ?? main, why: place.error.why, path: place.error.path } }] };

  const refused = [
    ...(agent === null ? [] : consult(FOR_A_TASK, { ...of, name: agent }, openedIn(FOR_A_TASK, called), "never")), ...consult(FROM, { base, commit }, openedIn(FROM, called), "never"), ...consult(FIT, { branch, isTaken }, openedIn(FIT, called), "never"),
    ...(isTaken ? consult(NEW, { branch, standing: await branchStanding(branch, main) }, openedIn(NEW, called), "never") : []),
    ...(place === null ? [] : consult(FREE, await takenBy(place.value, called.store), openedIn(FREE, called), "never")),
  ];
  if (refused.length > 0 || place === null || commit === null) return { refused };
  // To measure the others takes time, so it is done only for one that nothing else stands against.
  const withoutRoom = consult(ROOM, await roomFor(main), openedIn(ROOM, called), "never");
  if (withoutRoom.length > 0) return { refused: withoutRoom };

  const { id, path, at } = place.value;
  const added = await askInTime(COMMANDS.addWorktree(main, { at, branch, commit }));
  if (!added.ok) return { refused: [{ message: "worktree-not-created", facts: { path, branch, ...faultOfGit(added.error) } }] };
  return recorded({ id, run: run.run, task: of.task, agentName: agent, path, branch, base: commit }, checkout, called);
}

interface ForTask extends Pick<Input<typeof noWorktreeBeforeBrief>, "task" | "hasBrief"> {
  readonly kind: Task["kind"] | null;
}
const NO_TASK: ForTask = { task: null, hasBrief: false, kind: null };
/** The task an agent of this name works on: the one of its brief, or the one its name is of. An agent of none gets its worktree all the same. */
async function taskOfAgent(name: string, run: RunState, { store, caller: { session } }: Called): Promise<ForTask> {
  const [{ plan }, text] = await Promise.all([runUnderWay(run, session, store).then(planUnderWay), briefUnder(name, run.run, store)]);
  const task = taskOfStart({ brief: readBrief(text ?? ""), name, plan });
  return { task, hasBrief: text !== null, kind: (task === null ? undefined : plan.tasks.get(task)?.kind) ?? null };
}

interface PlaceOfOne {
  readonly id: WorktreeId;
  readonly path: string;
  readonly at: OwnedPath;
}
/**
 * Where a worktree is put: under the last part of its branch's name, in a folder that holds worktrees and nothing else. That name is the id
 * it is known by, so a sign no id has becomes a dash. A folder the call names gets such a folder in it, unless it is one.
 */
function placeFor({ branch, parent }: ToMake, { main }: Checkout): Result<PlaceOfOne, NotOwned> {
  const holder = parent === null ? main : known(resolved(namedPath(parent, { folder: main, home: readEnvironment().home })));
  const above = worktreesFolder(folderOf(holder));
  const owner = above.ok && above.value.path === holder ? above : worktreesFolder(holder);
  if (!owner.ok) return owner;
  const id = parseId("worktree", nameIn(branch).replace(/[^A-Za-z0-9_-]/g, "-").slice(0, 128));
  if (!id.ok) throw new Error(`the branch ${branch} gives a worktree no name`);
  return succeeded({ id: id.value, path: pathIn(owner.value.path, id.value), at: { owner: owner.value, names: [id.value] } });
}
/** What stands where it is to be. A worktree of the same name in another folder is in its way too, for the two would have one record. */
async function takenBy({ id, path }: PlaceOfOne, store: Store): Promise<Input<typeof noWorktreeOverWhatStands>> {
  const other = (await recordAt(worktreeOwner, { worktree: id }, store, failsOnUnread)).at(-1)?.path ?? path;
  const taken = [path, other].find((one) => known(standing(one)) !== null);
  return { path: taken ?? path, isTaken: taken !== undefined };
}
async function branchStanding(branch: string, main: string): Promise<Input<typeof noWorktreeOnExistingBranch>["standing"]> {
  const head = await saidByGit(COMMANDS.commitAt(main, { name: `refs/heads/${branch}` }));
  return head === null ? null : { head, subject: maskCommand(await saidByGit(COMMANDS.subjectOf(main, { commit: head }))) };
}

/** The longest the worktrees that stand are measured. What was counted by then is the least they take. */
const MEASURING_MS = 10_000;
/** The room there is, and what the largest worktree beside the main checkout takes. */
async function roomFor(main: string): Promise<Input<typeof noWorktreeWithoutRoom>> {
  const [freeKb, all] = await Promise.all([freeDiskAt(main), saidByGit(COMMANDS.worktrees(main))]);
  const deadline = deadlineIn(MEASURING_MS);
  const taken = freeKb === null ? [] : await Promise.all(all.filter(({ path }) => path !== main).map(({ path }) => roomTakenBy(path, deadline)));
  const sizes = taken.flatMap((one) => one?.kilobytes ?? []);
  return { freeKb, largestKb: sizes.length === 0 ? null : Math.max(...sizes) };
}

type NewOwner = Pick<WorktreeOwner, "run" | "task" | "agentName" | "path" | "branch"> & { readonly id: WorktreeId; readonly base: Commit };
/** Records whose a worktree is that git has made. Where that fails it stands all the same, and the person is told how it goes. */
async function recorded(made: NewOwner, { main, gitFolder }: Checkout, called: Called): Promise<Made> {
  const { id, ...owner } = made;
  const fault = await keptOwner(id, owner, called);
  if (fault !== null) return { refused: [{ message: "worktree-not-recorded", facts: { path: owner.path, branch: owner.branch, why: fault } }] };
  return { made, beside: gitFolder === null ? [] : await hidden(folderOf(owner.path), main, gitFolder) };
}
/** Says anew whose a worktree is, and why that could not be kept where it could not. */
const keptOwner = async (worktree: WorktreeId, owner: Omit<NewOwner, "id">, called: Called): Promise<string | null> =>
  notKept(await byThisCore(called, (by) => addEntry(worktreeOwner, { worktree }, { ...owner, ...by, session: called.caller.session, call: called.call, override: null })));
/** git shows a folder with a worktree in it as a change of the checkout it lies in, unless it is told to pass over it. */
async function hidden(folder: string, main: string, gitFolder: string): Promise<Said> {
  if (!isUnder(main, folder)) return [];
  const own = folder.slice(main.length + 1);
  const shown = await tried(saidByGit(COMMANDS.status(main)));
  const isShown = !shown.ok || shown.value.some(({ path, state }) => state === "untracked" && (isWithin(own, withoutEnd(path)) || isWithin(withoutEnd(path), own)));
  const told = isShown ? await passOverWorktrees(gitFolder, own) : null;
  return told?.ok === false ? [{ message: "worktrees-not-passed-over", facts: { folder: own, list: told.error.path, why: told.error.code } }] : [];
}
const withoutEnd = (path: string): string => (path.endsWith("/") ? path.slice(0, -1) : path);

// ---- one that stands

const IS_ONE = [noChangeToWhatIsNoWorktree] as const;
const OF_THE_RUN = [noChangeToWorktreeOfAnotherRun] as const;
const SAVED = [noRemovalWithUncommittedWork] as const;

interface Standing {
  readonly id: WorktreeId;
  readonly path: string;
  readonly main: string;
  readonly owner: WorktreeOwner;
}
/** The worktree a call names, where it is one of the run of the call. */
async function standingOne(named: string, called: Called): Promise<Standing | { readonly refused: Said }> {
  const own = await openRunOf(called);
  if (!own.ok) return { refused: own.error.says };
  const { folder, store } = called;
  const { run: { run } } = own.value;
  const checkout = checkoutHere();
  const path = known(resolved(namedPath(named, { folder, home: readEnvironment().home })));
  const found = known(standing(path)) === null ? "nothing" : worktreeOf(path, checkout) === path ? "worktree" : "no-worktree";
  const none = consult(IS_ONE, { given: named, found }, openedIn(IS_ONE, called), "never");
  if (none.length > 0) return { refused: none };
  const id = parseId("worktree", nameIn(path));
  const last = id.ok ? (await recordAt(worktreeOwner, { worktree: id.value }, store, failsOnUnread)).at(-1) : undefined;
  // A record is of a name, and a worktree that somebody made elsewhere may have the same one.
  const owner = last !== undefined && known(resolved(last.path)) === path ? last : null;
  const anothers = consult(OF_THE_RUN, { worktree: path, madeFor: owner?.run ?? null, run }, openedIn(OF_THE_RUN, called), "never");
  return anothers.length > 0 || owner === null || !id.ok ? { refused: anothers } : { id: id.value, path, main: checkout.main, owner };
}

export async function assignWorktree({ given: { path: named, agent }, ...called }: Called & { readonly given: { readonly path: string; readonly agent: string } }): Promise<ToolAnswer> {
  const one = await standingOne(named, called);
  if ("refused" in one) return { did: false, says: one.refused };
  const { id, path, owner } = one;
  const fault = await keptOwner(id, { ...owner, agentName: agent }, called);
  if (fault !== null) return { did: false, says: [{ message: "worktree-not-assigned", facts: { path, agent, why: fault } }] };
  return { did: true, says: [{ message: "worktree-assigned", facts: { path, agent, before: owner.agentName ?? "" } }] };
}

export async function removeWorktree({ given: { path: named }, ...called }: Called & { readonly given: { readonly path: string } }): Promise<ToolAnswer> {
  const one = await standingOne(named, called);
  if ("refused" in one) return { did: false, says: one.refused };
  const { id, path, main } = one;
  const holder = worktreesFolder(folderOf(folderOf(path)));
  if (!holder.ok) return { did: false, says: [{ message: "worktree-not-removed", facts: { path, why: holder.error.why, said: holder.error.path } }] };

  const changes = await askInTime(COMMANDS.status(path));
  if (!changes.ok) return { did: false, says: [{ message: "worktree-not-removed", facts: { path, ...faultOfGit(changes.error) } }] };
  const branch = await saidByGit(COMMANDS.branchAt(path));
  const unsaved = consult(SAVED, { worktree: path, changed: changes.value.map(({ path: file }) => file) }, openedIn(SAVED, called), "never");
  if (unsaved.length > 0) return { did: false, says: unsaved };
  const removed = await askInTime(COMMANDS.removeWorktree(main, { at: { owner: holder.value, names: [id] } }));
  if (!removed.ok) return { did: false, says: [{ message: "worktree-not-removed", facts: { path, ...faultOfGit(removed.error) } }] };
  return { did: true, says: [{ message: "worktree-removed", facts: { path, branch: branch ?? "" } }] };
}
