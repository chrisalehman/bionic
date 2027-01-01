// What the merge of a release brings with it: its tag, the tasks that end with the merge, and the branches of tasks that are over.
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import type { TaskKind } from "../plan/types.ts";
import type { TaskState } from "../run/types.ts";

type Commit = Id<"commit">;

// ---- the tag

/** What was seen of the release's newest pull request. */
export type NewestMerge =
  | { readonly is: "merged"; readonly commit: Commit }
  | { readonly is: "not-merged"; readonly request: string }
  | { readonly is: "not-read"; readonly cause: string };
export interface TagToSet {
  /** As the plan writes it. Null where the plan names none. */
  readonly version: string | null;
  /** Whether git takes the tag's name for one. */
  readonly isAName: boolean;
  /** The version the principal approved for release. Null where they approved none. */
  readonly approved: string | null;
  /** Null where no merge was read, as of a run that was put off. */
  readonly merge: NewestMerge | null;
  /** The commits the tag stands at, in this repository and on the remote. */
  readonly here: Commit | null;
  readonly there: Commit | "not-read" | null;
  readonly hasRemote: boolean;
  /** Whether the principal said yes to this push, as by their yes to the merge of it. */
  readonly isPermitted: boolean;
}
type WaitsFor = "not-merged" | "merge-not-read" | "not-approved" | "other-version-approved" | "tags-not-read" | "not-permitted";
export type ReleaseTag =
  | { readonly is: "none"; readonly why: "no-merge" | "no-version" | "not-a-name" }
  | { readonly is: "waits"; readonly tag: string; readonly why: WaitsFor; readonly cause: string }
  /** It stands at another commit than the merge. Nothing moves a tag. */
  | { readonly is: "left"; readonly tag: string; readonly at: Commit; readonly where: "here" | "remote" }
  | { readonly is: "stands"; readonly tag: string }
  | { readonly is: "set"; readonly tag: string; readonly commit: Commit; /** So that only the push is left. */ readonly isHere: boolean; readonly isPushed: boolean };

/** A version may be written with its `v` or without. The tag has one. */
const tagOf = (version: string): string => `v${version.replace(/^v/, "")}`;
export const tagOfARelease = chooses({
  name: "tag-of-a-release",
  decides: "A release is tagged at the commit its newest pull request was merged as, under the version the principal approved, and the tag is pushed by their yes. One that stands elsewhere is left there. What could not be read is waited for.",
  appliesTo: "tool",
  decide: ({ version, isAName, approved, merge, here, there, hasRemote, isPermitted }: TagToSet): ReleaseTag => {
    if (merge === null) return { is: "none", why: "no-merge" };
    if (merge.is === "not-merged") return { is: "waits", tag: "", why: "not-merged", cause: merge.request };
    if (merge.is === "not-read") return { is: "waits", tag: "", why: "merge-not-read", cause: merge.cause };
    if (version === null) return { is: "none", why: "no-version" };
    if (!isAName) return { is: "none", why: "not-a-name" };
    const [tag, { commit }] = [tagOf(version), merge];
    if (approved === null) return { is: "waits", tag, why: "not-approved", cause: "" };
    if (tagOf(approved) !== tag) return { is: "waits", tag, why: "other-version-approved", cause: approved };
    if (there === "not-read") return { is: "waits", tag, why: "tags-not-read", cause: "" };
    if (here !== null && here !== commit) return { is: "left", tag, at: here, where: "here" };
    if (there !== null && there !== commit) return { is: "left", tag, at: there, where: "remote" };
    if (there === commit || (here === commit && !hasRemote)) return { is: "stands", tag };
    return hasRemote && !isPermitted ? { is: "waits", tag, why: "not-permitted", cause: "" } : { is: "set", tag, commit, isHere: here !== null, isPushed: hasRemote };
  },
});

interface TriedTag {
  readonly tag: ReleaseTag;
  /** What went wrong as it was set or pushed. Null where nothing did. */
  readonly failed: { readonly at: "set" | "push"; readonly cause: string } | null;
}
export const closeOutWaitsForItsTag = refuses({
  name: "close-out-waits-for-its-tag",
  decides: "A close-out goes no further while the tag of its release waits for something, or could not be set or pushed. A release that gets no tag, or whose tag stands elsewhere, is closed out all the same.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ tag, failed }: TriedTag): { readonly tag: string; readonly why: WaitsFor | "not-set" | "not-pushed"; readonly cause: string } | null => {
    if (tag.is === "waits") return { tag: tag.tag, why: tag.why, cause: tag.cause };
    return failed === null || tag.is !== "set" ? null : { tag: tag.tag, why: failed.at === "set" ? "not-set" : "not-pushed", cause: failed.cause };
  },
});

// ---- the tasks and their branches

interface TaskAtTheMerge {
  readonly task: TaskId;
  readonly kind: TaskKind;
  readonly is: TaskState["is"];
  /** The file the plan names as what shows the task was done. */
  readonly record: "stands" | "missing" | "none-named";
}
export const tasksTheMergeEnds = chooses({
  name: "tasks-the-merge-ends",
  decides: "The open tasks that bring the release together or close the run out land at the commit the release was merged as, for the merge is their work. One of the close-out whose record is not there stays open.",
  appliesTo: "tool",
  decide: (tasks: readonly TaskAtTheMerge[]): { readonly ends: readonly TaskId[]; readonly waits: readonly TaskId[] } => {
    const open = tasks.filter(({ kind, is }) => (kind === "integrate" || kind === "close-out") && is !== "landed" && is !== "dropped");
    const waits = (one: TaskAtTheMerge): boolean => one.kind === "close-out" && one.record === "missing";
    return { ends: open.filter((one) => !waits(one)).map(({ task }) => task), waits: open.filter(waits).map(({ task }) => task) };
  },
});

interface TaskBranches {
  readonly working: string;
  /** Each branch a task of the run was done on, and whether the working branch holds its every commit. */
  readonly branches: readonly { readonly branch: string; readonly isMerged: boolean }[];
}
export const branchesOfEndedTasks = chooses({
  name: "branches-of-ended-tasks",
  decides: "A task's branch is removed where the working branch holds all of it. One with a commit that is nowhere else is kept and named.",
  appliesTo: "tool",
  decide: ({ working, branches }: TaskBranches): { readonly remove: readonly string[]; readonly keep: readonly string[] } => {
    const named = (isMerged: boolean): readonly string[] => [...new Set(branches.filter((one) => one.branch !== working && one.isMerged === isMerged).map(({ branch }) => branch))];
    return { remove: named(true), keep: named(false) };
  },
});

export const endingRules = [tagOfARelease, closeOutWaitsForItsTag, tasksTheMergeEnds, branchesOfEndedTasks] as const;
