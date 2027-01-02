// The rules on the change that is to land: the branch it goes to, the worktree it is in, its commits, and the tests it takes out. What git
// and the files say is handed in.
import type { Id, TaskId, ToolCallId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { type Digest, digestOf } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import { isSameTest, type NamedTest } from "../evidence/criterion.ts";
import type { CutLine, WorkingBranch } from "../evidence/rules.ts";
import { testInWords } from "../plan/criteria.ts";
import type { RunState } from "../run/types.ts";
import { standingOpinion } from "../steps/opinions.ts";
import { opinionsOn } from "../steps/recorded-decisions.ts";

type Commit = Id<"commit">;
interface OfTask {
  readonly task: TaskId;
}

// ---- the branch it goes to

type NoBranch = { readonly task: string; readonly branch: string };
export const branchToLandOntoIsThere = refuses({
  name: "branch-to-land-onto-is-there",
  decides: "A task lands on the working branch the plan names, which has a commit.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, branch, commit }: OfTask & WorkingBranch): NoBranch | null => (branch === null || commit === null ? { task, branch: branch ?? "" } : null),
});
type Checkouts = { readonly branch: string; readonly checkouts: readonly string[] };
export const workingBranchHasOneCheckout = refuses({
  name: "working-branch-has-one-checkout",
  decides: "The working branch is checked out in one folder at most when a task lands: of two, one would be left with the files of the commit before.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, checkouts }: { readonly branch: string; /** Null where they could not be read. */ readonly checkouts: readonly string[] | null }): Checkouts | null =>
    (checkouts !== null && checkouts.length < 2 ? null : { branch, checkouts: checkouts ?? [] }),
});
type Protected = { readonly branch: string; readonly isKnown: boolean };
export const noLandingOntoProtectedBranch = refuses({
  name: "no-landing-onto-protected-branch",
  decides: "No task lands on a protected branch, nor on one of which it is not known whether it is protected.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, isProtected }: { readonly branch: string; /** Null where nobody can say. */ readonly isProtected: boolean | null }): Protected | null =>
    (isProtected === false ? null : { branch, isKnown: isProtected !== null }),
});

// ---- the worktree, and its commits

interface InWorktree {
  readonly worktree: string;
}
type Worktree = { readonly worktree: string };
export const noLandingFromNoBranch = refuses({
  name: "no-landing-from-no-branch",
  decides: "A worktree lands from its branch: commits made on none are lost with the worktree.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, branch }: InWorktree & { /** Null where a commit is checked out and no branch. */ readonly branch: string | null }): Worktree | null => (branch === null ? { worktree } : null),
});
type Uncommitted = { readonly worktree: string; readonly changed: readonly string[] };
export const noLandingOfUncommittedWork = refuses({
  name: "no-landing-of-uncommitted-work",
  decides: "A worktree with a change that is in no commit does not land, for that change would stay behind.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, changed }: Uncommitted): Uncommitted | null => (changed.length === 0 ? null : { worktree, changed }),
});
type Nothing = { readonly branch: string; readonly onto: string; readonly isKnown: boolean };
export const noLandingOfNothing = refuses({
  name: "no-landing-of-nothing",
  decides: "A branch lands where it has a commit the working branch has not.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, onto, commits }: { readonly branch: string; readonly onto: string; /** Null where git could not count them. */ readonly commits: number | null }): Nothing | null =>
    (commits === null || commits === 0 ? { branch, onto, isKnown: commits !== null } : null),
});

type Unadmitted = { readonly task: string; readonly commits: readonly string[] };
/** The principal may let such a commit through, as they may any action a rule refused. */
export const noLandingOfUnadmittedCommit = refuses({
  name: "no-landing-of-unadmitted-commit",
  decides: "A commit that was made with none of bionic's rules asked about it does not land.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, unadmitted }: OfTask & { /** Those the branch brings that no rule was asked about, the oldest first. */ readonly unadmitted: readonly Commit[] }): Unadmitted | null =>
    (unadmitted.length === 0 ? null : { task, commits: unadmitted }),
});

/** What the event before a call keeps under the call's id where it let a commit of the project through. */
export const COMMIT_LET_THROUGH = "commit";
interface CommitMade {
  /** The record of the session the call was made in. */
  readonly entries: readonly SessionEntry[];
  readonly call: ToolCallId;
}
export const commitWasAskedAbout = chooses({
  name: "commit-was-asked-about",
  decides: "bionic's rules were asked about a commit where the event before the call that made it let a commit through, by that call's id and by nothing else.",
  appliesTo: "tool-call-ended",
  decide: ({ entries, call }: CommitMade): boolean => entries.some((one) => one.call === call && one.entry.kind === "action-let-through" && one.entry.action === COMMIT_LET_THROUGH),
});
type OverUnadmitted = { readonly commits: readonly string[] };
/** The principal may let it through, as they may any action a rule refused. */
export const noCommitOverAnUnadmittedOne = refuses({
  name: "no-commit-over-an-unadmitted-one",
  decides: "No commit is made over one that none of bionic's rules was asked about, until that one is made again, or is named with a reason in an action by hand.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ unadmitted }: { /** Those the branch holds and the working branch does not, the first found first. */ readonly unadmitted: readonly Commit[] }): OverUnadmitted | null =>
    (unadmitted.length === 0 ? null : { commits: unadmitted }),
});

/** What an opinion on a change is held by: the commit its task was said ready with, so that a merge that is made again asks nothing. */
export const documentsOfAChange = (ready: Commit): readonly Digest[] => [digestOf(ready)];
type Again = { readonly task: string; readonly stands: string; readonly reason: string };
/** An objection that names no code is read by the orchestrator and stops nothing. */
export const changeIsNotOfWhatStandsAlready = refuses({
  name: "change-is-not-of-what-stands-already",
  decides: "A change does not land while a second opinion on it names the code that does the same already.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, opinion }: OfTask & { /** The objection to the change as it is committed now. Null where there is none. */ readonly opinion: { readonly stands: string | null; readonly reason: string } | null }): Again | null =>
    (opinion === null || opinion.stands === null || isBlank(opinion.stands) ? null : { task, stands: opinion.stands, reason: opinion.reason }),
});
export const objectionIsToldOnceItLanded = tells({
  name: "objection-is-told-once-it-landed",
  decides: "Of a change that landed while a second opinion objects to it, the objection is told with the landing, for the orchestrator to settle.",
  appliesTo: "tool",
  decide: ({ task, opinion }: OfTask & { /** Null where none was asked for, as of a change that writes no code. */ readonly opinion: { readonly result: string; readonly reason: string } | null }): { readonly task: string; readonly reason: string } | null =>
    (opinion?.result === "objects" ? { task, reason: opinion.reason } : null),
});
interface Landings {
  readonly run: Pick<RunState, "tasks" | "opinions" | "landingObjections">;
  /** The commit each task was said ready with the last time. */
  readonly ready: ReadonlyMap<TaskId, Commit>;
}
/** The program may end once a landing has its entry and before this one, so it is asked of every task that landed and not of one landing alone. */
export const landingOverAnObjectionGetsItsEntry = chooses({
  name: "landing-over-an-objection-gets-its-entry",
  decides: "A task that landed while a second opinion objects to the commit it was said ready with gets an entry that says so after the one of its landing. Whoever works on a landing next adds it where it is not there yet.",
  appliesTo: "tool",
  decide: ({ run, ready }: Landings): readonly Extract<RunEntry["entry"], { readonly kind: "landing-objected-to" }>[] => [...run.tasks].flatMap(([task, state]) => {
    const commit = ready.get(task);
    if (state.is !== "landed" || commit === undefined || run.landingObjections.some((one) => one.task === task)) return [];
    const opinion = standingOpinion(opinionsOn("change", run), documentsOfAChange(commit));
    return opinion?.result === "objects" ? [{ kind: "landing-objected-to", task, commit: state.landed.commit, opinion: opinion.opinion }] : [];
  }),
});

// ---- the tests it takes out

const count = (tests: readonly NamedTest[], is: (test: NamedTest) => boolean): number => tests.filter(is).length;

/**
 * The tests the working branch has and the merged tree has not, in the order of their files and titles. A test that went to another file
 * under its title is none of them. One whose title was changed where it stands is, for nothing says it still tests the same.
 */
export function cutTestsOf(base: readonly NamedTest[], merged: readonly NamedTest[]): readonly NamedTest[] {
  const cut = base.filter((one, index) =>
    base.findIndex((other) => isSameTest(one, other)) === index
    && count(merged, (other) => isSameTest(one, other)) < count(base, (other) => isSameTest(one, other))
    && count(merged, ({ title }) => title === one.title) < count(base, ({ title }) => title === one.title));
  return cut.toSorted((a, b) => byBytes(testInWords(a), testInWords(b)));
}

interface CutTest {
  readonly test: NamedTest;
  /** The lines of the record of cut tests, in their order. */
  readonly lines: readonly CutLine[];
}
/** The newest line that says the test was cut. */
const lineOf = ({ test, lines }: CutTest): CutLine | null => lines.findLast((line) => line.is === "cut" && line.test !== null && isSameTest(line.test, test)) ?? null;

type NoLine = { readonly file: string; readonly title: string; readonly record: string };
export const cutTestHasItsLine = refuses({
  name: "cut-test-has-its-line",
  decides: "A change that takes out a test lands once the record of cut tests has a line for it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ record, ...cut }: CutTest & { readonly record: string }): NoLine | null => (lineOf(cut) === null ? { ...cut.test, record } : null),
});

type DoesNotHold = { readonly file: string; readonly title: string; readonly fault: "code-stands" | "code-was-not-there" | "catching-test-is-missing"; readonly names: string };
interface InTheChange extends CutTest {
  /** Each piece of code a line says its test went with, as the line names it. */
  readonly code: readonly { readonly code: string; readonly inBase: boolean; readonly inMerged: boolean }[];
  /** The tests of the merged tree. */
  readonly tests: readonly NamedTest[];
}
export const cutTestHoldsInTheChange = refuses({
  name: "cut-test-holds-in-the-change",
  decides: "What the record of cut tests says of a test holds in the change: the code it went with is taken out by it, or the test that catches the fault now is there.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ code, tests, ...cut }: InTheChange): DoesNotHold | null => {
    const line = lineOf(cut);
    if (line === null) return null;
    const fault = (what: DoesNotHold["fault"], names: string): DoesNotHold => ({ ...cut.test, fault: what, names });
    const { goneWith, caughtBy } = line;
    if (goneWith !== null) {
      const found = code.find((one) => one.code === goneWith);
      if (found?.inMerged === true) return fault("code-stands", goneWith);
      return found?.inBase === true ? null : fault("code-was-not-there", goneWith);
    }
    if (caughtBy !== null && tests.some((one) => isSameTest(one, caughtBy))) return null;
    return fault("catching-test-is-missing", caughtBy === null ? "" : testInWords(caughtBy));
  },
});

type Untested = { readonly task: string; readonly criterion: string; readonly file: string; readonly title: string };
interface OfCriterion extends OfTask {
  readonly cut: readonly NamedTest[];
  readonly criterion: string;
  readonly test: NamedTest | null;
  readonly isWaived: boolean;
}
/** It holds too where the design was given other words since the task began: a new wording that names this test still is shown by it. */
export const criterionKeepsItsTest = refuses({
  name: "criterion-keeps-its-test",
  decides: "A change does not land that takes out the test the design names for a criterion, for then nothing shows the criterion.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, cut, criterion, test, isWaived }: OfCriterion): Untested | null =>
    (test === null || isWaived || !cut.some((one) => isSameTest(one, test)) ? null : { task, criterion, ...test }),
});

export const changeRules = [
  branchToLandOntoIsThere, workingBranchHasOneCheckout, noLandingOntoProtectedBranch, noLandingFromNoBranch, noLandingOfUncommittedWork, noLandingOfNothing, noLandingOfUnadmittedCommit,
  commitWasAskedAbout, noCommitOverAnUnadmittedOne,
  changeIsNotOfWhatStandsAlready, objectionIsToldOnceItLanded, landingOverAnObjectionGetsItsEntry, cutTestHasItsLine, cutTestHoldsInTheChange, criterionKeepsItsTest,
] as const;
