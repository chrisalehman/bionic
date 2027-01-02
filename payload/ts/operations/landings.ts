// What the landings of a run rest on: where its working branch stands, the command of the check each needs, and what was seen of that check.
// A tool that lands a task reads it here, and so does the event before a shell call, which knows the check again by its text.
import { type OwnedPath, parseId, type WorktreeId } from "../core/ids.ts";
import { maskCommand } from "../core/mask.ts";
import { type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { digestOf } from "../core/text/digest.ts";
import { commandOfTheReleaseCheck, startOfTheReleaseRange } from "../domain/close-out/release-check.ts";
import { type MadeTestRun, shownFailure, testRunsOf } from "../domain/evidence/test-runs.ts";
import { commandOfALandingCheck, type NeededCheck } from "../domain/landing/check.ts";
import type { PlanHeader } from "../domain/plan/types.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { type Commit, COMMANDS, type NotAnswered } from "../system/git.ts";
import { locate, worktreesFolder } from "../system/owned.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, recordAt, valuesOf } from "./kept.ts";
import { placeOfTheChecks, releaseHistoryOf } from "./release-checks.ts";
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
}
/** What is joined gives the folder its name, so a landing that was cut off finds what it had made, and two landings never share one. */
export function placeOfALanding(project: string, { base, joins }: { readonly base: Commit; readonly joins: Commit }): Result<LandingPlace, NotAnswered> {
  const [owner, id] = [worktreesFolder(project), parseId("worktree", `landing-${base.slice(0, 16)}-${joins.slice(0, 16)}`)];
  if (!owner.ok) return owner;
  if (!id.ok) throw new Error("two commits give a landing's folder no name");
  const at = { owner: owner.value, names: [id.value] };
  const place = locate(at);
  return place.ok ? succeeded({ id: id.value, at, folder: place.value.path }) : place;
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
export async function checkOfALanding({ run, begun: { project }, configuration: { values }, header, joined: { base, commit }, folder }: AskedCheck): Promise<Result<CommandOfACheck, NotAnswered>> {
  const [check, limits, command] = [values["release-check"] ?? null, values["release-limits"] ?? null, values["landing-command"] ?? null];
  if (check === null || isBlank(check)) return succeeded({ command: commandOfALandingCheck.decide({ base, commit, releaseCheck: null, command }), from: null });
  const history = await releaseHistoryOf({ project, header, settings: run.settings, head: commit });
  if (!history.ok) return history;
  const range = startOfTheReleaseRange.decide(history.value);
  // With no release and no first commit known, what lands is judged by the branch as it stands.
  const from = range?.base ?? base;
  const copy = placeOfTheChecks(project, from);
  if (!copy.ok) return copy;
  const releaseCheck = commandOfTheReleaseCheck.decide({ project, base, head: commit, tree: folder, release: range?.release ?? null, branch: null, copy: copy.value.folder, check, limits });
  return succeeded({ command: commandOfALandingCheck.decide({ base, commit, releaseCheck, command }), from });
}

/** The test runs made in a worktree, in the order of their results, each with whether its session's shell has shown a failure. */
export async function testRunsMadeIn(worktree: WorktreeId, { session, store }: Pick<RunUnderWay, "session" | "store">): Promise<readonly MadeTestRun[]> {
  const runs = testRunsOf(worktree, await recordAt(testRuns, { worktree }, store, failsOnUnread));
  const shown = await valuesOf(runs.map((run) => run.session), async (id) => shownFailure(id === session.session ? session : await sessionOf(id, store)));
  return runs.flatMap((run) => { const by = shown.get(run.session); return by === undefined ? [] : [{ run, shown: by }]; });
}
/** What a landing needs of its check, for the rule on it. */
export const neededCheck = async (joined: Pick<Joined, "task" | "commit">, { id, folder }: LandingPlace, command: string, under: RunUnderWay): Promise<NeededCheck> => ({
  check: { task: joined.task, worktree: id, commit: joined.commit, command: maskCommand({ raw: command }) }, folder, configuration: digestOf(under.configuration.bytes), made: await testRunsMadeIn(id, under),
});

/** The commit of the task's that a merge joins. Null where git says of it what no landing's merge is. */
export async function joinedBy(project: string, { commit, base }: Pick<Joined, "commit" | "base">): Promise<Commit | null> {
  const [merge] = (await ask(COMMANDS.lineage(project, { from: commit, since: base }))) ?? [];
  return merge?.parents.length === 2 && merge.parents[0] === base ? merge.parents[1] ?? null : null;
}

// ---- the working branch

/** Where a branch stands. Null where it has no commit. It fails where git does not say. */
export const headOfBranch = async (project: string, branch: string | null): Promise<Result<Commit | null, NotAnswered>> =>
  (branch === null ? succeeded(null) : askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` })));
