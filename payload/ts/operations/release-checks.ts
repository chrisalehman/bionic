// What a check of the project's own is taken from: the last release with what stands before it, and a folder that holds the commit the
// check is read from. A landing is checked by it, and a release.
import { type OwnedPath, parseId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { ReleaseHistory } from "../domain/close-out/release-check.ts";
import type { PlanHeader } from "../domain/plan/types.ts";
import type { RunState } from "../domain/run/types.ts";
import { type Commit, COMMANDS, type NotAnswered } from "../system/git.ts";
import { locate, worktreesFolder } from "../system/owned.ts";
import { askInTime } from "./git-answers.ts";

/** The setting of a run that holds the commit the principal named for its checks to be taken from. */
export const CHECKS_FROM = "release-check-from";

interface AskedHistory {
  /** The main checkout. */
  readonly project: string;
  readonly header: Pick<PlanHeader, "integrationBranch" | "base">;
  readonly settings: readonly Pick<RunState["settings"][number], "setting" | "value">[];
  readonly head: Commit;
}
/** What a release is counted from at a head. It fails where git does not say, since an older release would be taken for the last one. */
export async function releaseHistoryOf({ project, header, settings, head }: AskedHistory): Promise<Result<ReleaseHistory, NotAnswered>> {
  const commitOf = async (name: string | null): Promise<Result<Commit | null, NotAnswered>> => (name === null ? succeeded(null) : askInTime(COMMANDS.commitAt(project, { name })));
  const branch = header.integrationBranch;
  const [standing, began] = await Promise.all([commitOf(branch === null ? null : `refs/heads/${branch}`), commitOf(header.base)]);
  if (!standing.ok) return standing;
  if (!began.ok) return began;
  const tags = branch === null || standing.value === null ? succeeded([]) : await askInTime(COMMANDS.tagsOf(project, { branch, head }));
  if (!tags.ok) return tags;
  const named = parseId("commit", settings.findLast(({ setting }) => setting === CHECKS_FROM)?.value ?? "");
  const isHeld = named.ok ? await askInTime(COMMANDS.isHeldBy(project, { commit: named.value, by: head })) : succeeded(false);
  if (!isHeld.ok) return isHeld;
  return succeeded({ head, tags: tags.value, began: began.value, checksFrom: named.ok && isHeld.value ? named.value : null });
}

/** A folder that holds a commit for a check to be read from, and how it stands now. */
export interface CopyOfChecks {
  readonly folder: string;
  readonly commit: Commit;
  /** What it has checked out. */
  readonly now: Commit | null;
  /** The files git keeps there that are not as they were committed. What a check leaves beside them is none of its own. */
  readonly changed: readonly string[];
}
/** Where the worktree of a commit's checks stands, or would. A command names it before it is made. */
export function placeOfTheChecks(project: string, commit: Commit): Result<{ readonly at: OwnedPath; readonly folder: string; readonly isThere: boolean }, NotAnswered> {
  const [owner, id] = [worktreesFolder(project), parseId("worktree", `checks-${commit}`)];
  if (!owner.ok) return owner;
  if (!id.ok) throw new Error(`no name for a folder can be made from the commit ${commit}`);
  const at = { owner: owner.value, names: [id.value] };
  const place = locate(at);
  return place.ok ? succeeded({ at, folder: place.value.path, isThere: place.value.facts !== null }) : place;
}
/**
 * The worktree that holds a commit for the checks read from it, which is made where there is none. Each commit has one, so it is the same
 * for every landing and for the release, and whoever closes the run removes it.
 */
export async function copyOfChecks(project: string, commit: Commit): Promise<Result<CopyOfChecks, NotAnswered>> {
  const place = placeOfTheChecks(project, commit);
  if (!place.ok) return place;
  const { at, folder, isThere } = place.value;
  if (!isThere) {
    const made = await askInTime(COMMANDS.addWorktree(project, { at, branch: null, commit }));
    if (!made.ok) return made;
  }
  const [top, now, status] = await Promise.all([askInTime(COMMANDS.top(folder)), askInTime(COMMANDS.commitAt(folder, { name: "HEAD" })), askInTime(COMMANDS.status(folder))]);
  if (!top.ok) return top;
  // In a folder that is no worktree git answers for the project round it.
  if (top.value !== folder) return failed({ why: "not-the-worktree", path: folder });
  if (!now.ok) return now;
  if (!status.ok) return status;
  return succeeded({ folder, commit, now: now.value, changed: status.value.flatMap(({ path, state }) => (state === "untracked" ? [] : [path])) });
}
