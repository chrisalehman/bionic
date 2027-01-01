// What a push does at the code host, as far as its words and git's own facts of the place say. The words alone do not tell a branch from a
// tag, nor which branch is checked out, so those facts are handed in.
import { filesTouched } from "../shell-command/files-touched.ts";
import { gitWords, pushOf } from "../shell-command/git-commands.ts";
import type { GitCommand, Push, RunCommand } from "../shell-command/types.ts";
import { doer } from "../shell-command/where.ts";
import { typed } from "./hidden-actions.ts";

/** One push of a command. */
export interface FoundPush {
  readonly git: GitCommand;
  readonly push: Push;
  /** Something that stands before it in the text, or around it, may change what it sends. */
  readonly mayBeMoved: boolean;
  /** It is what a program nobody knows is told, so whether it runs is not known either. */
  readonly isHandedOn: boolean;
}

/** What git says of the repository a push works on, which its words may name instead of standing in its folder. */
export interface PushPlace {
  /** The branch checked out there. Null where none is. */
  readonly branch: string | null;
  readonly branches: ReadonlySet<string>;
  readonly tags: ReadonlySet<string>;
  /** Those of git's settings that hold there, the person's own among them. */
  readonly settings: readonly { readonly name: string; readonly value: string }[];
}

/** What of it stands in no word, or is a pattern: only git finds out what such a push sends. */
export const isFilledIn = ({ git, push }: Pick<FoundPush, "git" | "push">): boolean =>
  git.givenMore || [...git.arguments, ...git.settings].some(({ is }) => is === "unread") || push.references.some(({ from, name }) => /[*?[{]/.test(`${from} ${name}`));

/** Whether what a push names is this branch, or is a pattern that takes it in. */
function takesIn(named: string, branch: string): boolean {
  const [before = "", ...after] = named.split("*");
  const end = after.at(-1);
  return end === undefined ? named === branch : branch.startsWith(before) && branch.endsWith(end) && branch.length >= before.length + end.length;
}
export const takesInProtected = (named: string): boolean => ["main", "master"].some((branch) => takesIn(named, branch));

const isHead = (name: string | null): boolean => name === "HEAD" || name === "@";
const branchName = (name: string): string => name.replace(/^refs\/heads\//, "");

/** Every branch of the code host the push names, the one checked out where it names none. */
export function branchesPushed({ references }: Push, { branch }: PushPlace): readonly string[] {
  return references.flatMap(({ kind, name }) => (kind === "every-branch" ? ["*"] : kind === "configured" || isHead(name) ? (branch ?? []) : kind === "tag" || kind === "every-tag" || name === null ? [] : [name]));
}

// ---- what may move it

/** The place they stand in may run again, or is run from elsewhere. */
const runsAgain = ({ command }: RunCommand): boolean => {
  for (let inside = command.inside; inside !== null; inside = inside.inside) if (inside.kind !== "subshell" && inside.kind !== "branch" && inside.kind !== "case") return true;
  return false;
};
/** Before a push these change nothing of it, unless a function has their name. */
const LEAVE_IT: ReadonlySet<string> = new Set(["cd", "cat", "echo"]);
const LEAVE_IT_OF_GIT: ReadonlySet<string> = new Set(["add", "commit", "status"]);
function leavesIt(one: RunCommand): boolean {
  const { command, where } = one;
  if (runsAgain(one) || command.prefixes.length > 0 || command.assignments.length > 0) return false;
  const { name, words } = doer(command);
  if (LEAVE_IT.has(name)) return true;
  if (name !== "git") return false;
  const git = gitWords(words, where);
  // Any other option of git's own may set what it does or runs.
  return git.options.unknown.length === 0 && git.options.options.every((option) => option.name === "-C") && LEAVE_IT_OF_GIT.has(git.name ?? "");
}
/** A variable by which git reads another repository or other settings. */
const MOVES_GIT = /GIT_(?:CONFIG|DIR)|HOME=/;

/** The push a command of git's makes, where it makes one. `before` is what stands in front of it in the text. */
export function pushIn(git: GitCommand, run: RunCommand, before: readonly RunCommand[], text: string, isHandedOn: boolean): FoundPush | null {
  const push = pushOf(git);
  if (push === null) return null;
  const mayBeMoved = isHandedOn || MOVES_GIT.test(text) || runsAgain(run) || !before.every(leavesIt) || filesTouched({ commands: before, unread: [] }).accesses.some(({ access, path }) => access !== "read" && path !== "/dev/null");
  return { git, push, mayBeMoved, isHandedOn };
}

/** Whether git is told to send a folder's own history to the code host, which `subtree` does by a push of its own. */
export const pushesSubtree = ({ name, arguments: words }: GitCommand): boolean => name === "subtree" && words.some((word) => typed(word) === "push");

/** A setting by which a push sends more than it names, or elsewhere. */
const MOVES_A_PUSH = /^(?:push\.(?:default|followtags|recursesubmodules)|submodule\.recurse|remote\.[^]*\.(?:push|mirror))$/i;
const moves = ({ name, value }: { readonly name: string; readonly value: string }): boolean => MOVES_A_PUSH.test(name) && !(/^push\.default$/i.test(name) && /^(?:simple|current)$/.test(value));
const settingsGiven = ({ settings }: GitCommand): PushPlace["settings"] => settings.map((one) => {
  const [name = "", ...value] = typed(one).split("=");
  return { name, value: value.join("=") };
});

// ---- what it is

/** What a push is: the gravest of what it does. */
export type PushAction = "rewrite-or-delete" | "push-to-integration-branch" | "push-tag" | "change-code-host" | "push";

/** What the words of a push leave open: on which branch it stands, and that it may send more than they name. */
export type PushNote = `on:${string}` | "may-send-more";

/** What the push does and to what, where git said how things stand in its place. Null where it only shows what it would do. */
export function pushAction({ git, push, mayBeMoved }: FoundPush, place: PushPlace, integrationBranch: string | null): { readonly name: PushAction; readonly command: readonly string[]; readonly notes: readonly PushNote[] } | null {
  if (push.dryRun) return null;
  const { references } = push;
  const branches = branchesPushed(push, place);
  const named = references.filter(({ kind }) => kind === "named" || kind === "branch");
  /** What a name is here: git's own word for a branch stands before the one for a tag. */
  const is = (source: string | null): "branch" | "tag" | "other" => {
    const name = isHead(source) ? place.branch : branchName(source ?? "");
    return name === null ? "other" : name === place.branch || place.branches.has(name) ? "branch" : place.tags.has(name) ? "tag" : "other";
  };
  const isIntegration = (name: string): boolean => takesInProtected(name) || (integrationBranch !== null && takesIn(name, integrationBranch));
  const sources = named.filter(({ name }) => name !== null && !isIntegration(isHead(name) ? (place.branch ?? "") : name)).map(({ from }) => is(from));
  const isNowhere = place.branch === null && references.some(({ kind }) => kind === "configured");
  const sendsMore = push.more || isNowhere || sources.includes("other") || mayBeMoved || [...place.settings, ...settingsGiven(git)].some(moves);
  const name: PushAction = references.some(({ does }) => does !== "add") ? "rewrite-or-delete"
    : branches.some(isIntegration) ? "push-to-integration-branch"
    : references.some(({ kind }) => kind === "tag" || kind === "every-tag") || sources.includes("tag") ? "push-tag"
    : sendsMore ? "change-code-host"
    : "push";
  const standsOn = references.some(({ kind, name: one }) => kind === "configured" || isHead(one)) ? place.branch : null;
  return { name, command: ["git", git.name ?? "", ...git.arguments.map(typed)], notes: [...(standsOn === null ? [] : [`on:${standsOn}` as const]), ...(push.more ? ["may-send-more" as const] : [])] };
}
