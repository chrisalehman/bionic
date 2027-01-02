// What a release rests on, gathered for the tools that publish one and for whoever has to know of it: the version as the working branch
// holds it, and the project's own check over all it brings. It judges nothing.
import { type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { isUnder } from "../core/text/paths.ts";
import { matching } from "../domain/plan/files.ts";
import { type Commit, COMMANDS, type NotAnswered } from "../system/git.ts";
import { askInTime } from "./git-answers.ts";
import { type ComposedCheck, composedReleaseCheck } from "./release-checks.ts";
import type { RunUnderWay } from "./run-read.ts";
import { planUnderWay } from "./step-facts.ts";

/** A run with its plan, as its release is made of it. */
export interface RunToRelease extends Awaited<ReturnType<typeof planUnderWay>> {
  readonly under: RunUnderWay;
}
export const toRelease = async (under: RunUnderWay): Promise<RunToRelease> => ({ under, ...await planUnderWay(under) });

/** The version as it stands on the working branch. */
export interface StandingVersion {
  /** Null where the plan names none. */
  readonly branch: string | null;
  /** Null where the branch has no commit. */
  readonly head: Commit | null;
  /** The folder that has the branch checked out. Null where none has. */
  readonly folder: string | null;
  /** The top of that folder where it is a worktree beside the main checkout, which git names first of all. */
  readonly worktree: string | null;
  /** What waits there to be committed. */
  readonly uncommitted: readonly string[];
}
export async function versionOf({ under: { begun: { project } }, plan: { header: { workingBranch: branch } } }: RunToRelease): Promise<Result<StandingVersion, NotAnswered>> {
  if (branch === null) return succeeded({ branch, head: null, folder: null, worktree: null, uncommitted: [] });
  const [head, worktrees] = await Promise.all([askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` })), askInTime(COMMANDS.worktrees(project))]);
  if (!head.ok) return head;
  if (!worktrees.ok) return worktrees;
  const folder = worktrees.value.find((one) => one.branch === branch)?.path ?? null;
  const changes = folder === null ? succeeded([]) : await askInTime(COMMANDS.status(folder));
  return changes.ok ? succeeded({ branch, head: head.value, folder, worktree: folder === worktrees.value[0]?.path ? null : folder, uncommitted: changes.value.map(({ path }) => path) }) : changes;
}

/** Whether the project has a release check. */
export const hasReleaseCheck = ({ under: { configuration: { values } } }: Pick<RunToRelease, "under">): boolean => !isBlank(values["release-check"] ?? "");

/** The release check of the version, over everything since the last release. Null where no folder holds the version. */
export async function checkOfTheVersion({ under, plan: { header } }: RunToRelease, { branch, head, folder }: StandingVersion): Promise<Result<ComposedCheck | null, NotAnswered>> {
  return head === null || folder === null ? succeeded(null) : composedReleaseCheck({ ...under, header, since: null, head, tree: folder, branch });
}
/** Those of some files that the project names for its release check: in its own list of them, or as a word of one of the commands. */
export function filesOfTheCheck({ under: { begun: { project }, configuration: { values } } }: Pick<RunToRelease, "under">, files: readonly string[]): readonly string[] {
  const words = [values["release-check"], values["release-limits"]].flatMap((command) => command?.split(/[ \t]+/) ?? []);
  const named = new Set(words.map((word) => (isUnder(project, word) ? word.slice(project.length + 1) : word.replace(/^\.\//, ""))));
  const patterns = (values["release-check-files"] ?? []).map(matching);
  return files.filter((file) => named.has(file) || patterns.some((one) => one.test(file)));
}
