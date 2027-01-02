// The landing check: the one shell call of the orchestrator's that a landing rests on. Which commit it is made on, its command to the
// letter, and what the harness has to have reported of it. bionic starts none.
import type { Id, TaskId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { Digest } from "../../core/text/digest.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import { type MadeTestRun, testRunAt, typedAs } from "../evidence/test-runs.ts";
import type { Halt } from "../run/types.ts";
import { tasksBefore } from "./queue.ts";
import type { LandingCheck, LandingQueue } from "./types.ts";

type Commit = Id<"commit">;

export type LandingState =
  | { readonly is: "not-queued" }
  | { readonly is: "waits"; readonly behind: readonly TaskId[] }
  /** The merge is to be made: there is none yet, or what it was made of has another commit now. */
  | { readonly is: "to-prepare"; readonly because: "first" | "task-moved" | "branch-moved" }
  /** `base`: the head of the working branch it was made on. */
  | { readonly is: "prepared"; readonly check: Omit<LandingCheck, "command">; readonly base: Commit };

interface AtHead {
  readonly queue: LandingQueue;
  readonly task: TaskId;
  /** Where the working branch stands now. */
  readonly head: Commit;
  /** The commit of the task's that the prepared merge joins, as git says it. Null where there is no merge, or git does not say. */
  readonly joins: Commit | null;
}
export const stateOfALanding = chooses({
  name: "state-of-a-landing",
  decides: "The first task that waits is merged with the working branch as both stand, and is checked on that merge. Once either has another commit, the merge is made again.",
  appliesTo: "tool",
  decide: ({ queue, task, head, joins }: AtHead): LandingState => {
    const own = queue.find((one) => one.task === task);
    if (own === undefined) return { is: "not-queued" };
    const behind = tasksBefore(queue, task);
    if (behind.length > 0) return { is: "waits", behind };
    const { prepared, ready, worktree } = own;
    if (prepared === null) return { is: "to-prepare", because: "first" };
    if (joins !== ready.commit) return { is: "to-prepare", because: "task-moved" };
    if (prepared.base !== head) return { is: "to-prepare", because: "branch-moved" };
    return { is: "prepared", check: { task, worktree, commit: prepared.commit }, base: prepared.base };
  },
});

interface Commands {
  /** The head of the working branch, and the merged commit. What lies between them is the change of this landing alone. */
  readonly base: Commit;
  readonly commit: Commit;
  /** The release check of that range, with every name it reads written before it. Null where the project has none. */
  readonly releaseCheck: string | null;
  /** The project's own command for a landing, as its configuration has it. */
  readonly command: string | null;
}
/** What the project's own command for a landing begins with. */
export const OF_A_LANDING = "BIONIC_LANDING_BASE=";
/**
 * The project's command may end well though the release check before it did not, so the second is started only where the first passed. Each is
 * given whole to a shell of its own, for one that divides, comments out or joins would end the line both stand on.
 */
export const commandOfALandingCheck = chooses({
  name: "command-of-a-landing-check",
  decides: "The landing check is one command: the project's release check, and where that passed its command for a landing, with the two ends of the change written before it. A project that sets neither has no landing check.",
  appliesTo: "tool",
  decide: ({ base, commit, releaseCheck, command }: Commands): string | null => {
    const parts = [
      ...(releaseCheck === null || isBlank(releaseCheck) ? [] : [`sh -c ${shellWord(releaseCheck)}`]),
      ...(command === null || isBlank(command) ? [] : [`${OF_A_LANDING}${base} BIONIC_LANDING_HEAD=${commit} sh -c ${shellWord(command)}`]),
    ];
    return parts.length === 0 ? null : parts.join(" && ");
  },
});

type Halted = { readonly task: string; readonly words: string; readonly at: string };
export const noLandingCheckUnderAHalt = refuses({
  name: "no-landing-check-under-a-halt",
  decides: "While a halt of the principal's stands, no landing check is asked for, so a task that needs one does not land.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, halt, command }: { readonly task: TaskId; readonly halt: Halt | null; readonly command: string | null }): Halted | null =>
    (halt === null || command === null ? null : { task, words: halt.words, at: halt.at }),
});

/** A landing that needs a check, and the runs of the project's tests there were, in the order of their results. */
export interface NeededCheck {
  readonly check: LandingCheck;
  /** Where it is typed: the folder that holds the merged commit. */
  readonly folder: string;
  /** Of the configuration as it is approved now. */
  readonly configuration: Digest;
  readonly made: readonly MadeTestRun[];
}
type Found = "no-run" | "failed" | "another-commit" | "another-configuration" | "no-evidence";
type NotPassed = { readonly task: string; readonly commit: string; readonly folder: string; readonly command: string; readonly found: Found };

function foundOf({ check: { commit, command }, configuration, made }: NeededCheck): Found | null {
  // The command names both ends of the change, which the text kept of it covers, so only what was typed tells it from that of another landing.
  const own = typedAs(command, made);
  const there = testRunAt({ command: maskCommand({ raw: command }), configuration }, commit, own);
  if (there === null) {
    if (own.length === 0) return "no-run";
    return own.some(({ run }) => run.intended.state !== null) ? "another-commit" : "no-evidence";
  }
  if (there.shows !== "nothing") return there.shows === "passed" ? null : "failed";
  return there.why === "other-configuration" ? "another-configuration" : "no-evidence";
}
/** Why a run is evidence of nothing is said by the rules on test runs. Here it is enough that it does not let the work land. */
export const landingCheckPassed = refuses({
  name: "landing-check-passed",
  decides: "A task lands only where its landing check, to the letter and under the configuration as it is approved, was seen to pass on the very commit the working branch would move to.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (needed: NeededCheck): NotPassed | null => {
    const found = foundOf(needed);
    const { check: { task, commit, command }, folder } = needed;
    return found === null ? null : { task, commit, folder, command, found };
  },
});

interface NamedForTheReleaseCheck {
  /** Null where the plan names none. */
  readonly branch: string | null;
  /** As the call names it. A call that names none means the head. */
  readonly named: string;
  /** Where the working branch stands. Null where it has no commit. */
  readonly head: Commit | null;
  /** Whether the branch holds the commit of that name, which is no where the name is that of none. Null where git did not say. */
  readonly isHeld: boolean | null;
}
type NotOnTheBranch = { readonly branch: string; readonly named: string; /** Empty where there is none. */ readonly head: string; readonly isKnown: boolean };
/** From then on the release check is the one that commit holds, so a commit from elsewhere would have a check nobody landed judge what lands. */
export const releaseCheckIsTakenFromTheWorkingBranch = refuses({
  name: "release-check-is-taken-from-the-working-branch",
  decides: "The commit from which the release check is taken from now on is one the working branch holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, named, head, isHeld }: NamedForTheReleaseCheck):NotOnTheBranch | null =>
    (branch !== null && head !== null && isHeld === true ? null : { branch: branch ?? "", named, head: head ?? "", isKnown: head === null || isHeld !== null }),
});

export const checkRules = [stateOfALanding, releaseCheckIsTakenFromTheWorkingBranch,commandOfALandingCheck, noLandingCheckUnderAHalt, landingCheckPassed] as const;
