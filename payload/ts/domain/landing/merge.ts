// The merge of a task's work, the move of the working branch to it, and the entry that says the task landed. What git did is handed in as
// git shows it afterwards, never as how its command ended, for a command that was cut off says nothing of what it had done by then.
import type { RawText } from "../../core/calls.ts";
import type { Id, TaskId } from "../../core/ids.ts";
import { maskCommand, type MaskedText } from "../../core/mask.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { workingBranchHasOneCheckout } from "./change.ts";
import type { LandingState } from "./check.ts";
import { madeFilesInConflict } from "./generated-files.ts";
import type { BranchMove, MergeEnding, MergeStatus, QueuedTask } from "./types.ts";

type Commit = Id<"commit">;
interface OfTask {
  readonly task: TaskId;
}

// ---- the merge

interface EndedMerge extends OfTask {
  readonly branch: string;
  /** The head of the working branch the merge was begun on. */
  readonly head: Commit;
  readonly ending: MergeEnding;
  /** What the merge left in its worktree. */
  readonly left: MergeStatus;
}
type NotMerged = { readonly task: string; readonly branch: string; readonly head: string; readonly files: readonly string[]; readonly printed: string };
/** Git's own words are given only where there is no file to name, and with what is secret in them covered: an address may hold a password. */
export const landingMergeIsMade = refuses({
  name: "landing-merge-is-made",
  decides: "A task lands only where its work and the head of the working branch merge. A conflict goes back to the task, unless every file in conflict is one a command makes from others.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, branch, head, ending, left }: EndedMerge): NotMerged | null => {
    if (ending.ending === "made" || madeFilesInConflict(left) !== null) return null;
    const conflicts = left.underWay ? left.conflicts : [];
    return { task, branch, head, files: conflicts.map(({ path }) => path), printed: conflicts.length > 0 ? "" : maskCommand(ending.printed) };
  },
});

// ---- the move of the working branch

interface ToMove {
  readonly state: LandingState;
  readonly branch: string;
  /** The folders that have the branch checked out. */
  readonly checkouts: readonly string[];
}
/** A folder that has the branch checked out is moved with it, or its files would stay those of the commit before. */
export const moveOfTheWorkingBranch = chooses({
  name: "working-branch-moves-from-the-checked-head",
  decides: "A landing moves the working branch to the one commit that was built and checked, and only from the head it was built on. Where the branch stands elsewhere, git moves nothing.",
  appliesTo: "tool",
  decide: ({ state, branch, checkouts }: ToMove): BranchMove & { readonly folder: string | null } | null =>
    (state.is === "prepared" && workingBranchHasOneCheckout.decide({ branch, checkouts }) === null ? { branch, from: state.base, to: state.check.commit, folder: checkouts[0] ?? null } : null),
});

type UnderTests = { readonly task: string; readonly branch: string; readonly folder: string; readonly running: readonly string[] };
export const noMoveUnderATestRun = refuses({
  name: "no-move-under-a-test-run",
  decides: "The working branch is not moved while tests run in the folder that has it checked out, since their files would change under them.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, branch, folder, running }: OfTask & { readonly branch: string; readonly folder: string | null; /** The commands of the test runs under way there. */ readonly running: readonly MaskedText[] }): UnderTests | null =>
    (folder === null || running.length === 0 ? null : { task, branch, folder, running }),
});

/** The commits of the branch since the head a landing was built on, in any order. Null where git could not list them. */
type Since = readonly Commit[] | null;

/** `lost`: the branch went on without it. `refused`: the branch stands as it stood. */
export type MoveEnd = "landed" | "lost" | "refused" | "not-known";
export const endOfAMove = chooses({
  name: "end-of-a-move",
  decides: "Whether a landing moved the working branch is read from the branch afterwards: it landed where the branch holds its commit, it lost where the branch went on without it, and git refused it where the branch stands as it stood.",
  appliesTo: "tool",
  decide: ({ move, since }: { readonly move: BranchMove; readonly since: Since }): MoveEnd => {
    if (since === null) return "not-known";
    if (since.includes(move.to)) return "landed";
    return since.length > 0 ? "lost" : "refused";
  },
});

interface EndedMove extends OfTask {
  readonly move: BranchMove;
  readonly end: MoveEnd;
}
type Lost = { readonly task: string; readonly branch: string; readonly from: string };
export const lostLandingIsDecidedAgain = tells({
  name: "lost-landing-is-decided-again",
  decides: "A landing that found the working branch past the head it was built on changed nothing. It is merged and checked again on the head as it now is.",
  appliesTo: "tool",
  decide: ({ task, move: { branch, from }, end }: EndedMove): Lost | null => (end === "lost" ? { task, branch, from } : null),
});

type NotMoved = { readonly task: string; readonly branch: string; readonly commit: string; readonly isKnown: boolean; readonly printed: string };
export const landingIsRecordedOnceTheBranchMoved = refuses({
  name: "landing-is-recorded-once-the-branch-moved",
  decides: "A task is recorded as landed only once the working branch is seen to hold its commit, so a move that git refused, or of which git does not say how it ended, records nothing.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, move: { branch, to }, end, printed }: EndedMove & { readonly printed: RawText }): NotMoved | null =>
    (end === "refused" || end === "not-known" ? { task, branch, commit: to, isKnown: end === "refused", printed: maskCommand(printed) } : null),
});

// ---- the entry after the move

interface PreparedLanding {
  readonly waiting: QueuedTask;
  /** Since the head its landing was prepared on. */
  readonly since: Since;
  /** Whether its landing check was seen to pass on the prepared commit. True too where the project has none. */
  readonly passed: boolean;
}
/**
 * Every reader of a run asks it before anything else about the landings, and the landing tool after its own move. Between the move and the
 * entry the program may end, and then the next reader adds it, with the way it was prepared to go. A second entry for a task that landed
 * counts for nothing.
 */
export const landingGetsItsEntry = chooses({
  name: "landing-gets-its-entry",
  decides: "A task that waits to land has landed once the working branch holds the commit that was prepared for it and that its landing check passed on. Whoever reads that first adds the entry.",
  appliesTo: "tool",
  decide: ({ waiting: { task, prepared }, since, passed }: PreparedLanding): Extract<RunEntry["entry"], { readonly kind: "landed" }> | null =>
    (passed && prepared !== null && since?.includes(prepared.commit) === true ? { kind: "landed", task, commit: prepared.commit, how: prepared.how } : null),
});

// ---- the numbers of the release

interface PastTheRelease extends OfTask {
  /** Whether this task writes the release's documents itself. */
  readonly isReleaseTask: boolean;
  /** Whether such a task of the run has landed. */
  readonly releaseLanded: boolean;
  /** The version the plan releases. */
  readonly release: string | null;
  /** Whether the release's entry has a part for the landing numbers. */
  readonly entryHoldsNumbers: boolean;
  /** The merged commit. */
  readonly commit: Commit;
  /** Why the numbers could not be made for that commit. Null where they were. */
  readonly notMade: string | null;
}
type NoNumbers = { readonly task: string; readonly release: string; readonly commit: string; readonly why: string };
/** The numbers are counted from the work of the run, so each landing after they were written makes them wrong. */
export const landingPastTheReleaseHasItsNumbers = refuses({
  name: "landing-past-the-release-has-its-numbers",
  decides: "A task that lands after the release's documents brings the landing numbers of the release's entry with it, made again for what the working branch then holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, isReleaseTask, releaseLanded, release, entryHoldsNumbers, commit, notMade }: PastTheRelease): NoNumbers | null =>
    (isReleaseTask || !releaseLanded || release === null || !entryHoldsNumbers || notMade === null ? null : { task, release, commit, why: notMade }),
});

export const mergeRules = [
  landingMergeIsMade, moveOfTheWorkingBranch, noMoveUnderATestRun, endOfAMove, lostLandingIsDecidedAgain, landingIsRecordedOnceTheBranchMoved, landingGetsItsEntry, landingPastTheReleaseHasItsNumbers,
] as const;
