// The release check: the project's own command over everything a version brings since the last release. Which commits it is over, its
// command to the letter with each name it reads written in it, and what was seen of it. bionic starts none.
import type { Id } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { Digest } from "../../core/text/digest.ts";
import { isUnder } from "../../core/text/paths.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import { type MadeTestRun, testRunAt, typedAs } from "../evidence/test-runs.ts";
import type { TestRunEvidence } from "../evidence/types.ts";
import type { ReleaseCheck } from "./types.ts";

type Commit = Id<"commit">;

// ---- what it is over

export interface ReleaseHistory {
  readonly head: Commit;
  /** The tags that the branch the release goes into holds, in git's order. `behind`: how many commits the head has since, and null where the head does not hold the tag's commit. */
  readonly tags: readonly { readonly tag: string; readonly commit: Commit; readonly behind: number | null }[];
  /** The commit the run began from. Null where the plan names none that is there. */
  readonly began: Commit | null;
  /** The commit the principal named, from which the checks are taken from then on, where the head holds it. */
  readonly checksFrom: Commit | null;
}
export interface ReleaseRange {
  /** What is checked is after this commit, and the check is the one this commit holds. */
  readonly base: Commit;
  readonly from: { readonly is: "tag"; readonly tag: string } | { readonly is: "run-start" | "named-commit" };
  /** The last release, whatever the principal named. Null where there is none and the run's first commit is not known. */
  readonly release: Commit | null;
}
export const startOfTheReleaseRange = chooses({
  name: "start-of-the-release-range",
  decides: "A release is checked from the last one: the nearest tag before the head that the branch it goes into holds, or the commit the run began from where there is none. A commit the principal named for the checks goes before both.",
  appliesTo: "tool",
  decide: ({ head, tags, began, checksFrom }: ReleaseHistory): ReleaseRange | null => {
    const before = tags.flatMap(({ tag, commit, behind }) => (behind === null || commit === head ? [] : [{ tag, commit, behind }]));
    const nearest = before.reduce<(typeof before)[number] | null>((best, one) => (best === null || one.behind < best.behind ? one : best), null);
    const release = nearest?.commit ?? began;
    if (checksFrom !== null && checksFrom !== head) return { base: checksFrom, from: { is: "named-commit" }, release };
    if (release === null) return null;
    return { base: release, from: nearest === null ? { is: "run-start" } : { is: "tag", tag: nearest.tag }, release };
  },
});

export const releaseRangeHoldsCommits = refuses({
  name: "release-range-holds-commits",
  decides: "A release is checked only where its first commit is known and something was committed since.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ into, head, range, commits }: { readonly into: string | null; readonly head: Commit; readonly range: ReleaseRange | null; /** How many it holds. */ readonly commits: number }): { readonly into: string; readonly base: string; readonly head: string } | null =>
    (range !== null && commits > 0 ? null : { into: into ?? "", base: range?.base ?? "", head }),
});

export const releaseCheckReadsOneCommit = refuses({
  name: "release-check-reads-one-commit",
  decides: "A release is checked in the folder that has the working branch checked out, and only where nothing in it waits to be committed, for what the check reads there has to be the version itself.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, folder, uncommitted }: { readonly branch: string | null; /** Null where no folder has it checked out. */ readonly folder: string | null; readonly uncommitted: readonly string[] }): { readonly branch: string; readonly folder: string; readonly uncommitted: readonly string[] } | null =>
    (folder !== null && uncommitted.length === 0 ? null : { branch: branch ?? "", folder: folder ?? "", uncommitted }),
});

// ---- its command

/** What the project's release check is made of. The same names stand before it at a landing, where the range is the change that lands. */
export interface CheckedRange {
  /** The project's own folder. A file of it that a command names is taken from the folder the check is read from. */
  readonly project: string;
  /** What is checked: the commits after the one, up to the other. */
  readonly base: Commit;
  readonly head: Commit;
  /** The folder that has the head checked out. */
  readonly tree: string;
  readonly release: Commit | null;
  /** Null where the check is of no branch in particular. */
  readonly branch: string | null;
  /** A folder that has the commit checked out from which the range takes its checks. */
  readonly copy: string;
  /** The project's settings. Null where it has none. */
  readonly check: string | null;
  readonly limits: string | null;
}
/** The project's command is given whole to a shell of its own, for one that divides, comments out or joins would end the line it stands on. */
function typedIn(folder: string, command: string, { project, base, head, tree, release, branch }: CheckedRange): string {
  const names = [["PROJECT", project], ["BASE", base], ["HEAD", head], ["TREE", tree], ["RELEASE", release], ["BRANCH", branch]] as const;
  const given = names.flatMap(([name, value]) => (value === null ? [] : [`BIONIC_CHECK_${name}=${shellWord(value)} `]));
  const there = command.trim().replace(/[^ \t\n]+/g, (one) => (isUnder(project, one) ? shellWord(`${folder}/${one.slice(project.length + 1)}`) : one));
  return `(cd ${shellWord(folder)} && ${given.join("")}sh -c ${shellWord(there)})`;
}
/**
 * A version that changed its own check would pass by it, so the check is read from the copy. A project that keeps its limits in a command
 * of their own has those alone judged by the copy, and the rest by the version, whose check knows what the version brings.
 */
export const commandOfTheReleaseCheck = chooses({
  name: "command-of-the-release-check",
  decides: "The release check is one command with each name it reads written in it. It is run as the last release holds it, and where the project sets its limits apart, those are run so and the check itself as the version holds it. A project without one has no release check.",
  appliesTo: "tool",
  decide: (range: CheckedRange): string | null => {
    const { check, limits, copy, tree } = range;
    if (check === null || isBlank(check)) return null;
    return limits === null || isBlank(limits) ? typedIn(copy, check, range) : `${typedIn(copy, limits, range)} && ${typedIn(tree, check, range)}`;
  },
});

export const releaseChangesItsOwnCheck = tells({
  name: "release-changes-its-own-check",
  decides: "Where a version changes a file the project names as a part of its release check, that is told beside the check's result, and holds nothing.",
  appliesTo: "tool",
  decide: ({ base, changed }: { readonly base: Commit; /** Those of the project's files for the check that the range changes. */ readonly changed: readonly string[] }): { readonly base: string; readonly files: readonly string[] } | null =>
    (changed.length === 0 ? null : { base, files: changed }),
});

// ---- what was seen of it

interface MadeReleaseCheck {
  readonly commit: Commit;
  /** As it is to be typed. A run counts only where it was typed so to the letter, for the range is named in it. */
  readonly command: string;
  /** Of the configuration as it is approved now. */
  readonly configuration: Digest;
  readonly made: readonly MadeTestRun[];
}
export const releaseCheckOfAVersion = chooses({
  name: "release-check-of-a-version",
  decides: "What the release check showed is read from the newest run of that very command on that very commit.",
  appliesTo: "tool",
  decide: ({ commit, command, configuration, made }: MadeReleaseCheck): ReleaseCheck => ({ commit, command, showed: testRunAt({ command: maskCommand({ raw: command }), configuration }, commit, typedAs(command, made)) }),
});

type NotPassed = "not-run" | "failed" | Extract<TestRunEvidence, { readonly shows: "nothing" }>["why"];
function foundOf(showed: TestRunEvidence | null): NotPassed | null {
  if (showed === null) return "not-run";
  if (showed.shows === "nothing") return showed.why;
  return showed.shows === "failed" ? "failed" : null;
}
/** A check that moved the branch or changed a file is evidence of nothing, for its run then ends in another state than it began in. */
export const releaseCheckPassed = refuses({
  name: "release-check-passed",
  decides: "A version counts as checked only where its release check, to the letter and under the configuration as it is approved, was seen to pass on its very commit and to leave everything as it was.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ commit, command, showed }: ReleaseCheck): { readonly commit: string; readonly command: string; readonly found: NotPassed } | null => {
    const found = foundOf(showed);
    return found === null ? null : { commit, command, found };
  },
});

export const releaseCheckLeavesItsCopy = refuses({
  name: "release-check-leaves-its-copy",
  decides: "A release check changes nothing in the folder it is read from either: one that did was not the check of the commit it is named for.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ folder, commit, now, changed }: { readonly folder: string; readonly commit: Commit; /** What it has checked out after the check. */ readonly now: Commit | null; readonly changed: readonly string[] }): { readonly folder: string; readonly moved: boolean; readonly changed: readonly string[] } | null =>
    (now === commit && changed.length === 0 ? null : { folder, moved: now !== commit, changed }),
});

export const resultOfAReleaseCheck = chooses({
  name: "result-of-a-release-check",
  decides: "A release check is recorded as passed where it was seen to pass and left the folder it is read from as it was, and as failed where it was seen to fail or changed that folder. Of any other nothing is recorded, for nobody knows yet how it ends.",
  appliesTo: "tool",
  decide: ({ check: { showed }, leavesItsCopy }: { readonly check: ReleaseCheck; readonly leavesItsCopy: boolean }): "passed" | "failed" | null => {
    const found = foundOf(showed);
    if (found === null) return leavesItsCopy ? "passed" : "failed";
    return found === "failed" ? "failed" : null;
  },
});

export const releaseCheckRules = [
  startOfTheReleaseRange, releaseRangeHoldsCommits, releaseCheckReadsOneCommit, commandOfTheReleaseCheck, releaseChangesItsOwnCheck,
  releaseCheckOfAVersion, releaseCheckPassed, releaseCheckLeavesItsCopy, resultOfAReleaseCheck,
] as const;
