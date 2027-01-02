// What the landings of a run rest on: where its working branch stands, the command of the check each needs, and what was seen of that check.
// A tool that lands a task reads it here, and so does the event before a shell call, which knows the check again by its text.
import { type OwnedPath, parseId, type WorktreeId } from "../core/ids.ts";
import { type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { digestOf } from "../core/text/digest.ts";
import { nameIn } from "../core/text/paths.ts";
import { type MadeTestRun, shownFailure, testRunsOf } from "../domain/evidence/test-runs.ts";
import { commandOfALandingCheck, type NeededCheck } from "../domain/landing/check.ts";
import type { CodeHostCopy, MergeStatus } from "../domain/landing/types.ts";
import type { PlanHeader } from "../domain/plan/types.ts";
import type { Configuration } from "../formats/documents/configuration.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { type Commit, COMMANDS, type GitCommand, type NotAnswered } from "../system/git.ts";
import { locate, worktreesFolder } from "../system/owned.ts";
import { holds } from "../system/paths.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, recordAt, valuesOf } from "./kept.ts";
import { composedReleaseCheck } from "./release-checks.ts";
import type { RunUnderWay } from "./run-read.ts";
import { sessionOf } from "./sessions.ts";

/** A commit that joins a task's work and a head of the working branch, and that head. */
export interface Joined extends Pick<Extract<RunEntry["entry"], { readonly kind: "landing-prepared" }>, "task" | "commit" | "base"> {}

// ---- its worktree

/** The worktree of a landing, by what is joined in it. It has no entry of whose it is, for no agent works there. */
export interface LandingPlace {
  readonly id: WorktreeId;
  readonly at: OwnedPath;
  readonly folder: string;
  readonly isThere: boolean;
}
/** What is joined gives the folder its name, so a landing that was cut off finds what it had made, and two landings never share one. */
export function placeOfALanding(project: string, { base, joins }: { readonly base: Commit; readonly joins: Commit }): Result<LandingPlace, NotAnswered> {
  const [owner, id] = [worktreesFolder(project), parseId("worktree", `landing-${base.slice(0, 16)}-${joins.slice(0, 16)}`)];
  if (!owner.ok) return owner;
  if (!id.ok) throw new Error("two commits give a landing's folder no name");
  return placeUnder(owner.value, id.value);
}
function placeUnder(owner: OwnedPath["owner"], id: WorktreeId): Result<LandingPlace, NotAnswered> {
  const at = { owner, names: [id] };
  const place = locate(at);
  return place.ok ? succeeded({ id, at, folder: place.value.path, isThere: place.value.facts !== null }) : place;
}
const OF_A_LANDING = /^landing-[0-9a-f]{16}-([0-9a-f]{16})$/;
/**
 * Removes the worktrees in which these commits of a task were joined, but the one that is kept, and gives the folders that stay. A merge that
 * was left there unfinished is given up first. None is forced, so one that somebody changed stays for them to look at. Null where nobody can
 * say which there are.
 */
export async function clearLandings(project: string, joined: readonly Commit[], keep: WorktreeId | null): Promise<readonly string[] | null> {
  const owner = worktreesFolder(project);
  const standing = owner.ok ? await ask(COMMANDS.worktrees(project)) : null;
  if (!owner.ok || standing === null) return null;
  const own = standing.flatMap(({ path }): readonly LandingPlace[] => {
    const [id, joins] = [parseId("worktree", nameIn(path)), OF_A_LANDING.exec(nameIn(path))?.[1]];
    if (!id.ok || id.value === keep || joins === undefined || !joined.some((commit) => commit.startsWith(joins))) return [];
    const place = placeUnder(owner.value, id.value);
    return place.ok && place.value.isThere && holds(place.value.folder, path) ? [place.value] : [];
  });
  const left: string[] = [];
  for (const { at, folder } of own) {
    if ((await ask(COMMANDS.commitAt(folder, { name: UNFINISHED }))) !== null) await ask(COMMANDS.abandonMerge(project, { at }));
    if (!(await askInTime(COMMANDS.removeWorktree(project, { at }))).ok) left.push(folder);
  }
  return left;
}

// ---- its merge

/** What git keeps while a merge waits to be finished: the commit that is being merged. */
const UNFINISHED = "MERGE_HEAD";
/** What the worktree of a landing holds. */
export type StandsThere =
  | { readonly is: "nothing" | "at-the-head" | "something-else" }
  | { readonly is: "merged"; readonly commit: Commit }
  | { readonly is: "unfinished"; readonly left: MergeStatus; readonly of: { readonly base: Commit; readonly joins: Commit } };
interface ToJoin {
  readonly project: string;
  /** The head of the working branch. */
  readonly head: Commit;
  /** The commit the task was said ready with. */
  readonly ready: Commit;
  /** The files that a command makes from others, as the configuration names them. */
  readonly generated: Configuration["generated"];
}
export async function standsAt({ folder, isThere }: LandingPlace, { project, head, ready, generated }: ToJoin): Promise<Result<StandsThere, NotAnswered>> {
  if (!isThere) return succeeded({ is: "nothing" });
  const [now, joins, status] = await Promise.all([askInTime(COMMANDS.commitAt(folder, { name: "HEAD" })), askInTime(COMMANDS.commitAt(folder, { name: UNFINISHED })), askInTime(COMMANDS.status(folder))]);
  if (!now.ok) return now;
  if (!joins.ok) return joins;
  if (!status.ok) return status;
  const commit = now.value;
  if (commit !== null && joins.value !== null) {
    const conflicts = status.value.flatMap(({ path, state }) => (state === "conflict" ? [{ path, madeBy: generated.find(({ file }) => file === path)?.command ?? null }] : []));
    return succeeded({ is: "unfinished", left: { underWay: true, conflicts }, of: { base: commit, joins: joins.value } });
  }
  if (commit === head) return succeeded({ is: "at-the-head" });
  const joined = commit === null ? succeeded(null) : await joinedBy(project, { commit, base: head });
  if (!joined.ok) return joined;
  return succeeded(commit !== null && joined.value === ready ? { is: "merged", commit } : { is: "something-else" });
}
/** Every file that differs from what a merge left where it stopped, a new one too. Null where git could not compare them. */
export async function changedSince(folder: string): Promise<readonly string[] | null> {
  const [changed, status] = await Promise.all([ask(COMMANDS.changedSinceTheMerge(folder)), ask(COMMANDS.status(folder))]);
  return changed === null || status === null ? null : [...new Set([...changed, ...status.flatMap(({ path, state }) => (state === "untracked" ? [path] : []))])];
}

// ---- its check

interface AskedCheck extends Pick<RunUnderWay, "run" | "begun" | "configuration"> {
  readonly header: Pick<PlanHeader, "integrationBranch" | "base">;
  readonly joined: Pick<Joined, "base" | "commit">;
  /** The folder of its worktree. */
  readonly folder: string;
}
export interface CommandOfACheck {
  /** Null where the project has neither a release check nor a command for a landing. */
  readonly command: string | null;
  /** The commit the release check is read from. Null where there is no such check. */
  readonly from: Commit | null;
}
/** The one text of a landing's check. It is worked out the same each time, for what was typed is known again by nothing else. */
export async function checkOfALanding({ run, begun, configuration, header, joined: { base, commit }, folder }: AskedCheck): Promise<Result<CommandOfACheck, NotAnswered>> {
  const { "release-check": check = null, "landing-command": command = null } = configuration.values;
  if (check === null || isBlank(check)) return succeeded({ command: commandOfALandingCheck.decide({ base, commit, releaseCheck: null, command }), from: null });
  const composed = await composedReleaseCheck({ run, begun, configuration, header, since: base, head: commit, tree: folder, branch: null });
  if (!composed.ok) return composed;
  const { from, command: releaseCheck } = composed.value;
  return succeeded({ command: commandOfALandingCheck.decide({ base, commit, releaseCheck, command }), from });
}

/** Whether a landing has a check, by the first part of its command that the project has set. */
export const checkIsSet = ({ values }: RunUnderWay["configuration"]): string | null => [values["release-check"], values["landing-command"]].find((command) => command != null && !isBlank(command)) ?? null;

/** The test runs made in a worktree, in the order of their results, each with whether its session's shell has shown a failure. */
export async function testRunsMadeIn(worktree: WorktreeId, { session, store }: Pick<RunUnderWay, "session" | "store">): Promise<readonly MadeTestRun[]> {
  const runs = testRunsOf(worktree, await recordAt(testRuns, { worktree }, store, failsOnUnread));
  const shown = await valuesOf(runs.map((run) => run.session), async (id) => shownFailure(id === session.session ? session : await sessionOf(id, store)));
  return runs.flatMap((run) => { const by = shown.get(run.session); return by === undefined ? [] : [{ run, shown: by }]; });
}
/** What a landing needs of its check, for the rule on it. */
export const neededCheck = async (joined: Pick<Joined, "task" | "commit">, { id, folder }: LandingPlace, command: string, under: RunUnderWay): Promise<NeededCheck> => ({
  check: { task: joined.task, worktree: id, commit: joined.commit, command }, folder, configuration: digestOf(under.configuration.bytes), made: await testRunsMadeIn(id, under),
});

/** What git says of commits an entry names, which may be gone since: null where it refused. It fails where git could not be asked. */
export async function askOfKept<Gives>(command: GitCommand<Gives>): Promise<Result<Gives | null, NotAnswered>> {
  const answer = await askInTime(command);
  return !answer.ok && "said" in answer.error ? succeeded(null) : answer;
}
/** The commit of the task's that a merge joins. Null where git says of it what no landing's merge is. */
export async function joinedBy(project: string, { commit, base }: Pick<Joined, "commit" | "base">): Promise<Result<Commit | null, NotAnswered>> {
  const made = await askOfKept(COMMANDS.lineage(project, { from: commit, since: base }));
  if (!made.ok) return made;
  const [merge] = made.value ?? [];
  return succeeded(merge?.parents.length === 2 && merge.parents[0] === base ? merge.parents[1] ?? null : null);
}

// ---- the working branch

/** Where a branch stands. Null where it has no commit. It fails where git does not say. */
export const headOfBranch = async (project: string, branch: string | null): Promise<Result<Commit | null, NotAnswered>> =>
  (branch === null ? succeeded(null) : askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` })));
/** The folders that have a branch checked out. Null where git does not say. */
export const checkoutsOf = async (project: string, branch: string): Promise<readonly string[] | null> => (await ask(COMMANDS.worktrees(project)))?.filter((one) => one.branch === branch).map(({ path }) => path) ?? null;

/** The name git gives the code host of a project. */
export const CODE_HOST = "origin";
/**
 * The branch here and at the code host, as git saw that one last: every push and every fetch has git note where it stands, so nobody is
 * asked over the network. Null where the project has no code host.
 */
export async function copyAtTheCodeHost(project: string, { branch, here, readAt }: Omit<CodeHostCopy, "there">): Promise<CodeHostCopy | "not-read" | null> {
  const [address, there] = await Promise.all([askInTime(COMMANDS.remoteAddress(project, { remote: CODE_HOST })), askInTime(COMMANDS.commitAt(project, { name: `refs/remotes/${CODE_HOST}/${branch}` }))]);
  if (!address.ok || !there.ok) return "not-read";
  return address.value === null ? null : { branch, here, there: there.value, readAt };
}
