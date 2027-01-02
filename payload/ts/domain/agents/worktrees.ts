// The rules on a worktree: how one is made for a task, whose it is, what may be written in it, and when it goes.
import type { AgentId, Id, RunName, TaskId } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import type { TaskKind } from "../plan/types.ts";
import { roleOf, isReadOnly } from "./roles.ts";
import type { JoinedAgentEntry, TaskWorktree } from "./types.ts";

type Commit = Id<"commit">;

// ---- making one

interface ForTask {
  /** The task the worktree is for. Null where it is for none. */
  readonly task: TaskId | null;
}
type BeforeBrief = { readonly task: string; readonly name: string };
export const noWorktreeBeforeBrief = refuses({
  name: "no-worktree-before-brief",
  decides: "A worktree for a task is made once the brief of the agent that will work in it is made.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, name, hasBrief }: ForTask & { readonly name: string; readonly hasBrief: boolean }): BeforeBrief | null => (task === null || hasBrief ? null : { task, name }),
});
type OfTask = { readonly task: string };
export const noWorktreeForIntegration = refuses({
  name: "no-worktree-for-integration",
  decides: "A task that brings the work of others together has no worktree: what it leaves is a record, and a worktree of its own would wait for ever to land.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, kind }: ForTask & { readonly kind: TaskKind | null }): OfTask | null => (task !== null && kind === "integrate" ? { task } : null),
});

type Base = { readonly base: string };
export const noWorktreeFromUnknownCommit = refuses({
  name: "no-worktree-from-unknown-commit",
  decides: "A worktree begins at a commit the project has.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ base, commit }: Base & { readonly commit: Commit | null }): Base | null => (commit === null ? { base } : null),
});
type Branch = { readonly branch: string };
export const noWorktreeOnUnfitBranchName = refuses({
  name: "no-worktree-on-unfit-branch-name",
  decides: "A worktree's branch has a name git takes.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, isTaken }: Branch & { /** Git's own answer. */ readonly isTaken: boolean }): Branch | null => (isTaken ? null : { branch }),
});
type Standing = { readonly branch: string; readonly head: string; readonly subject: string };
export const noWorktreeOnExistingBranch = refuses({
  name: "no-worktree-on-existing-branch",
  decides: "A worktree has a new branch: one that stands already may hold commits no other branch has.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, standing }: Branch & { readonly standing: { readonly head: Commit; readonly subject: string } | null }): Standing | null => (standing === null ? null : { branch, ...standing }),
});
type Room = { readonly freeKb: number; readonly neededKb: number };
export const noWorktreeWithoutRoom = refuses({
  name: "no-worktree-without-room",
  decides: "A worktree is made where the disk has as much room as the largest one there takes. A figure that could not be read refuses nothing.",
  appliesTo: "tool", override: "allowed", measuredAfresh: ["freeKb", "neededKb"],
  decide: ({ freeKb, largestKb }: { readonly freeKb: number | null; readonly largestKb: number | null }): Room | null => (freeKb === null || largestKb === null || freeKb >= largestKb ? null : { freeKb, neededKb: largestKb }),
});
type Path = { readonly path: string };
export const noWorktreeOverWhatStands = refuses({
  name: "no-worktree-over-what-stands",
  decides: "A worktree is made where nothing stands yet, not even a link that leads nowhere.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ path, isTaken }: Path & { readonly isTaken: boolean }): Path | null => (isTaken ? { path } : null),
});

// ---- whose it is, and what is written in it

/** Whether a worktree is this agent's. One that was given to another agent since is that one's, whatever this one's entry says. One whose record names no agent goes by the entry. */
export const isWorktreeOf = ({ worktree, name }: Pick<JoinedAgentEntry, "worktree" | "name">, { id, agentName }: Pick<TaskWorktree, "id" | "agentName">): boolean => worktree === id && (agentName === null || agentName === name);

interface Written {
  /** Null for the main thread. */
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  /** The entry the agent is joined to. */
  readonly entry: JoinedAgentEntry | null;
  /** The worktree the call writes or commits in. Null where it does neither in one. */
  readonly worktree: Pick<TaskWorktree, "id" | "path" | "agentName"> | null;
}
type Anothers = { readonly agent: string; readonly worktree: string; readonly of: string };
function anothers({ agent, agentType, entry, worktree }: Written): Anothers | null {
  // An agent with no entry has no worktree at all, which is for the rules on a recorded start to say.
  if (agent === null || entry === null || worktree === null || roleOf(agentType) === null || isReadOnly(agentType)) return null;
  return isWorktreeOf(entry, worktree) ? null : { agent, worktree: worktree.path, of: worktree.agentName ?? "" };
}
export const noWriteInAnothersWorktree = refuses({
  name: "no-write-in-anothers-worktree",
  decides: "An agent of a writing role writes no file in a worktree that is not its own.",
  appliesTo: "file-write", override: "never", measuredAfresh: [], decide: anothers,
});
export const noCommandInAnothersWorktree = refuses({
  name: "no-command-in-anothers-worktree",
  decides: "An agent of a writing role commits nothing, and writes nothing by a command, in a worktree that is not its own.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [], decide: anothers,
});

type NoWorktree = { readonly given: string; readonly found: "nothing" | "no-worktree" };
export const noChangeToWhatIsNoWorktree = refuses({
  name: "no-change-to-what-is-no-worktree",
  decides: "Only a worktree of the project is given to an agent or removed, and the main checkout is none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, found }: { readonly given: string; readonly found: "worktree" | NoWorktree["found"] }): NoWorktree | null => (found === "worktree" ? null : { given, found }),
});
type MadeForAnother = { readonly worktree: string; /** Empty where nothing says it. */ readonly madeFor: string; readonly run: string };
export const noChangeToWorktreeOfAnotherRun = refuses({
  name: "no-change-to-worktree-of-another-run",
  decides: "A worktree is given to an agent or removed by a call of the run it was made for. One that bionic did not make is left as it is, for nothing says whose work is in it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, madeFor, run }: { readonly worktree: string; /** As its record names it. Null where it has none. */ readonly madeFor: RunName | null; readonly run: RunName }): MadeForAnother | null =>
    (madeFor === run ? null : { worktree, madeFor: madeFor ?? "", run }),
});

// ---- when it goes

type Unsaved = { readonly worktree: string; readonly changed: readonly string[] };
export const noRemovalWithUncommittedWork = refuses({
  name: "no-removal-with-uncommitted-work",
  decides: "A worktree with changes that are in no commit is not removed. Nothing forces it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, changed }: Unsaved): Unsaved | null => (changed.length === 0 ? null : { worktree, changed }),
});
type Left = { readonly worktree: string; readonly head: string; readonly landed: string };
export const noRemovalBeforeLanding = refuses({
  name: "no-removal-before-landing",
  decides: "The worktree of a task that landed goes only where what landed holds its head: commits made after that are on no other branch.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ worktree, head, landed, isInLanded }: { readonly worktree: string; readonly head: Commit; readonly landed: Commit; readonly isInLanded: boolean }): Left | null =>
    (isInLanded ? null : { worktree, head, landed }),
});

/** A disk that ignores case takes each spelling for the same folder. */
const isStateFolder = (entry: string | undefined): boolean => entry?.toLowerCase() === ".bionic";
/** What a branch brings to the one it lands on: a file it adds, or the entry at the top of the project that it made another kind of thing. */
export interface Brought {
  readonly path: string;
  readonly how: "added" | "another-kind";
  /** The commit that did. Null for a file no commit of the branch added: the branch it lands on has dropped it since. */
  readonly commit: Commit | null;
}
type WithState = { readonly branch: string; readonly onto: string; readonly path: string; readonly commit: string };
export const noLandingWithStateFolder = refuses({
  name: "no-landing-with-state-folder",
  decides: "A branch that commits something in bionic's folder of the project does not land: merged, it would stand in the place of that folder.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, onto, brought }: { readonly branch: string; readonly onto: string; readonly brought: readonly Brought[] }): WithState | null => {
    const ours = brought.filter(({ path, how }) => isStateFolder(path.split("/")[0]) && (how === "another-kind" || path.includes("/")));
    const first = ours.find(({ how }) => how === "another-kind") ?? ours[0];
    return first === undefined ? null : { branch, onto, path: first.path, commit: first.commit ?? "" };
  },
});

export const worktreeRules = [
  noWorktreeBeforeBrief, noWorktreeForIntegration, noWorktreeFromUnknownCommit, noWorktreeOnUnfitBranchName, noWorktreeOnExistingBranch, noWorktreeWithoutRoom, noWorktreeOverWhatStands,
  noWriteInAnothersWorktree, noCommandInAnothersWorktree, noChangeToWhatIsNoWorktree, noChangeToWorktreeOfAnotherRun,
  noRemovalWithUncommittedWork, noRemovalBeforeLanding, noLandingWithStateFolder,
] as const;
