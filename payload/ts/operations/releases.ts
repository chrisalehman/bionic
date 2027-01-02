// What a release rests on, gathered for the tools that publish one and for whoever has to know of it: the version as the working branch
// holds it, and the project's own check over all it brings. It judges nothing.
import { type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { isUnder } from "../core/text/paths.ts";
import { byBytes } from "../core/text/order.ts";
import { type PlacedBranch, reviewsToldWithARelease, type ToldReview } from "../domain/close-out/list-of-changes.ts";
import { questionState, type ReviewLink, type StandingCause, standingCauses, withEarlierDecisions } from "../domain/evidence/reviews.ts";
import type { ReleasedQuestion } from "../domain/evidence/rules.ts";
import { type CommitsSince, headState } from "../domain/evidence/test-runs.ts";
import { takesInProtected } from "../domain/permissions/pushes.ts";
import { matching } from "../domain/plan/files.ts";
import type { TaskState } from "../domain/run/types.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { type Commit, COMMANDS, type NotAnswered, type Worktree } from "../system/git.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import { type ComposedCheck, composedReleaseCheck } from "./release-checks.ts";
import type { RunUnderWay } from "./run-read.ts";
import { criteriaOfRun, planUnderWay } from "./step-facts.ts";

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

// ---- what the run shows of it

/** What the reviews and the tests of a run say of its release, beside its criteria. */
export interface ShownRelease extends Awaited<ReturnType<typeof criteriaOfRun>> {
  readonly under: RunUnderWay;
  /** Each question the plan asks for, as the release is judged by it. */
  readonly released: readonly ReleasedQuestion[];
  /** Of every question, in the order they were recorded. */
  readonly causes: readonly StandingCause[];
  /** What is told of the reviews, and of a test run the principal releases over. */
  readonly told: readonly ToldReview[];
}
export async function shownRelease(under: RunUnderWay): Promise<ShownRelease> {
  const shown = await criteriaOfRun(under);
  const { questions, head, said, branch } = shown;
  const released = questions.map((one): ReleasedQuestion => ({ question: one.question, state: questionState(one), causes: standingCauses(one), head }));
  const state = headState(said);
  const isProse = (since: CommitsSince): boolean => typeof since !== "string" && since.every(({ changes }) => changes === "prose");
  const testRuns = under.run.waivers.filter(({ of, commit }) => (of === "full-test-run" ? state.is === "released-over" && state.commit === commit : of === "timed-test-run" && isProse(branch.since(commit))));
  return {
    ...shown, under, released, causes: released.flatMap(({ causes }) => causes).toSorted((one, other) => byBytes(one.reading.at, other.reading.at)),
    told: reviewsToldWithARelease.decide({ links: inOneLine(questions.map(({ links }) => withEarlierDecisions(links))), testRuns }),
  };
}
/** The links of every question in the order of the record. A waiver of all the questions is a link of each, and is told once. */
function inOneLine(links: readonly (readonly ReviewLink[])[]): readonly ReviewLink[] {
  const once = new Map<unknown, ReviewLink>(links.flat().map((link) => [link.is === "reading" ? link.reading : link.by, link]));
  const at = (link: ReviewLink): string => (link.is === "reading" ? link.reading.at : link.by.at);
  return [...once.values()].toSorted((one, other) => byBytes(at(one), at(other)));
}

// ---- where a part of its entry is committed

interface AskedPlaces {
  readonly at: RunToRelease;
  readonly worktrees: readonly Worktree[];
  /** Of the task the part is written for. */
  readonly task: TaskState;
  /** The folder the call comes from. */
  readonly folder: string;
}
/** The branches a part of the entry may be committed on. */
export async function placesOfAPart({ at: { under: { begun: { project }, store }, plan: { header } }, worktrees, task, folder }: AskedPlaces): Promise<Result<Readonly<Record<"ofTheTask" | "ofTheCall" | "working", PlacedBranch | null>>, NotAnswered>> {
  const { workingBranch: working, integrationBranch } = header;
  const isProtected = (branch: string): boolean => takesInProtected(branch) || branch === integrationBranch;
  const placed = async (branch: string | null, at: string | null): Promise<Result<PlacedBranch | null, NotAnswered>> => {
    if (branch === null) return succeeded(null);
    const commit = await askInTime(COMMANDS.commitAt(project, { name: `refs/heads/${branch}` }));
    return commit.ok ? succeeded({ branch, commit: commit.value, folder: at ?? project }) : commit;
  };
  const branchIn = (path: string | null): Promise<Result<PlacedBranch | null, NotAnswered>> => {
    const branch = worktrees.find((one) => one.path === path)?.branch ?? null;
    return placed(branch === null || branch === working || isProtected(branch) ? null : branch, path);
  };
  // A task that waits to land, or has landed, lands as it was made ready, and a commit after that would be left behind.
  const worktree = task.is === "working" || task.is === "returned" ? task.started.worktree : null;
  const owner = worktree === null ? null : (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1)?.path ?? null;
  const [ofTheTask, ofTheCall, ofTheRun] = await Promise.all([branchIn(owner), ask(COMMANDS.top(folder)).then(branchIn), placed(working, worktrees.find(({ branch }) => branch === working)?.path ?? null)]);
  if (!ofTheTask.ok) return ofTheTask;
  if (!ofTheCall.ok) return ofTheCall;
  return ofTheRun.ok ? succeeded({ ofTheTask: ofTheTask.value, ofTheCall: ofTheCall.value, working: ofTheRun.value }) : ofTheRun;
}
