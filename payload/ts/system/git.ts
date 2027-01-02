// git, by a closed list of commands. What a repository keeps for git to run is written by whoever can write in it, and git would run it
// outside any guard round the agent's shell. So its hooks and its file-system monitor are switched off, and where its own settings
// name a program nothing is started: a filter switched off would change what a checkout writes. The settings of the person's own, which
// stand outside the repository, are read as git reads them.
import { dirname, isAbsolute, join, resolve } from "node:path";
import type { RawText } from "../core/calls.ts";
import { type Id, type OwnedPath, parseId } from "../core/ids.ts";
import type { MaskedText } from "../core/mask.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { locate, type NotOwned } from "./owned.ts";
import { gitFolderOver, holds, holdsGit, resolved } from "./paths.ts";
import { type Deadline, type NoAnswer, type NotRun, start } from "./start.ts";

/** A commit by its whole id. */
export type Commit = Id<"commit">;

/** A change no commit holds. A conflict is one that a merge left for somebody to settle. */
export interface Change {
  /** From the top of the worktree. */
  readonly path: string;
  readonly state: "changed" | "untracked" | "conflict";
}
/** What a commit was made of. */
export interface MadeCommit {
  readonly commit: Commit;
  /** The id of the files it holds. Two commits with one tree hold the same. */
  readonly tree: string;
  /** In their order. A merge has more than one. */
  readonly parents: readonly Commit[];
}
/** One commit of a branch, with what it changed there. A merge changed what it brought to the branch. */
export interface ChangesOfCommit {
  readonly commit: Commit;
  /** From the top of the worktree. A file that was moved stands under both its names. */
  readonly paths: readonly string[];
}
export interface Worktree {
  readonly path: string;
  /** Null before the first commit, and in a repository without files of its own. */
  readonly commit: Commit | null;
  /** The branch checked out there, by its short name. */
  readonly branch: string | null;
}
export interface Setting {
  readonly name: string;
  readonly value: string;
  /** As git says it: from the top of the worktree, or a whole path. */
  readonly file: string;
  /** Whether git said that it is the repository's or the worktree's. Of some files it cannot say whose they are. */
  readonly scope: "repository" | "unknown";
}

export interface SizedFile {
  readonly path: string;
  readonly bytes: number;
}
export interface HeadOfABranch {
  readonly branch: string;
  readonly commit: Commit;
  /** The first line of its message. */
  readonly subject: RawText;
}
/** A tag that is on a commit, by its short name. */
export interface Tag {
  readonly tag: string;
  readonly commit: Commit;
  /** How many commits a head has since. Null where the head does not hold the tag's commit. */
  readonly behind: number | null;
}
/** One of the settings a push goes by. */
export interface PushSetting extends Pick<Setting, "name" | "value"> {}

// ---- the settings that name a program

/** What a setting names a program for. */
export type ProgramKind =
  | "filter" | "merge driver" | "outside diff" | "conversion to text" | "ssh" | "proxy" | "password prompt" | "editor" | "pager" | "signing"
  | "branches of another store" | "credential helper" | "remote's own program" | "submodule's update" | "hook";

/** The closed table. A name is as git prints it: in small letters, but for what stands between its first point and its last. */
const PROGRAMS: Readonly<Record<ProgramKind, { readonly name: RegExp; /** Where only some values name one. */ readonly value?: RegExp }>> = {
  filter: { name: /^filter\..*\.(?:clean|smudge|process)$/s },
  "merge driver": { name: /^merge\..*\.driver$/s },
  "outside diff": { name: /^diff\.(?:external|.*\.command)$/s },
  "conversion to text": { name: /^diff\..*\.textconv$/s },
  ssh: { name: /^core\.sshcommand$/ },
  proxy: { name: /^core\.gitproxy$/ },
  "password prompt": { name: /^core\.askpass$/ },
  editor: { name: /^(?:core|sequence)\.editor$/ },
  // For one command a yes or a no only says whether its output is paged.
  pager: { name: /^(?:core\.pager|pager\..*)$/s, value: /^(?!(?:true|yes|on|false|no|off|[0-9]+)$)/i },
  signing: { name: /^gpg\.(?:(?:.*\.)?program|ssh\.defaultkeycommand)$/s },
  // A fetch asks it what the stores hold that this repository borrows objects from.
  "branches of another store": { name: /^core\.alternaterefscommand$/ },
  "credential helper": { name: /^credential\.(?:.*\.)?helper$/s },
  "remote's own program": { name: /^remote\..*\.(?:uploadpack|receivepack|vcs)$/s },
  // Any other value is a way git itself updates one.
  "submodule's update": { name: /^submodule\..*\.update$/s, value: /^!/ },
  // The switch for the hooks folder leaves one that is named by a setting on.
  hook: { name: /^hook\..*\.command$/s },
};
const KINDS = Object.entries(PROGRAMS);
/** An empty value takes back what another file set. */
const namesProgram = ({ name, value }: Setting): boolean => value !== "" && KINDS.some(([, kind]) => kind.name.test(name) && (kind.value?.test(value) ?? true));
/** A file that is included where a condition holds, such as the name of the branch. */
const isConditional = ({ name }: Setting): boolean => name.startsWith("includeif.");

// ---- the closed list

const LISTED = Symbol("a command of the list");
/** A command of the list, for one repository. Only this file can make one. */
export interface GitCommand<Gives> {
  readonly [LISTED]: true;
  /** A folder of the worktree it is for. */
  readonly folder: string;
  /** What it makes, removes or empties. */
  readonly at: OwnedPath | null;
  /** What it reads on its standard input. Null where it reads nothing there. */
  readonly input: RawText | null;
  /** Of the words and the folder of `at`. */
  readonly words: (at: string) => readonly string[];
  /** What git prints where it ends well, as a value, or the first line that is not what the command prints. */
  readonly reads: (out: RawText) => Result<Gives, RawText>;
  /** The other codes that are answers. */
  readonly codes: ReadonlyMap<number, Gives>;
  /** It enters the nested repositories of the index, each under that one's settings. */
  readonly entersNested: boolean;
  /** It fills a new worktree, where git asks the conditions of the included files anew. */
  readonly fillsNew: boolean;
}
type Particular<Gives> = Partial<Pick<GitCommand<Gives>, "at" | "input" | "codes" | "entersNested" | "fillsNew">>;
function command<Gives>(folder: string, words: readonly string[] | ((at: string) => readonly string[]), reads: (out: RawText) => Result<Gives, RawText>, particular: Particular<Gives> = {}): GitCommand<Gives> {
  return { [LISTED]: true, folder, words: typeof words === "function" ? words : () => words, reads, at: null, input: null, codes: new Map(), entersNested: false, fillsNew: false, ...particular };
}

/** The remote a project's code host goes by, which is the name git gives it where a repository is cloned. */
export const REMOTE = "origin";
/** What git names the commit that is being merged by, as long as the merge is not finished. */
export const MERGED_IN = "MERGE_HEAD";

export const COMMANDS = {
  /** What git says of its own version, the same in every folder. */
  version: (folder: string) => command(folder, ["version"], (out) => only(out, (line) => (line.startsWith("git version ") ? line : undefined))),

  /** The top of the worktree a folder lies in. */
  top: (folder: string) => command(folder, ["rev-parse", "--show-toplevel"], (out) => only(out, (line) => (isAbsolute(line) && isWhole(line) ? line : undefined))),

  /** The settings of the repository and of the worktree, with those of every file they include, and those git cannot say the scope of. */
  settings: (folder: string) => command(folder, ["config", "--list", "--includes", "--show-scope", "--show-origin", "-z"], settingsIn),

  /** The nested repositories that stand in the index, as submodules do, from the folder. */
  nested: (folder: string) =>
    command(folder, ["ls-files", "--stage", "-z"], (out) => {
      const entries = each(out, "\0", (line) => {
        const [, mode, path = ""] = /^(100644|100755|120000|160000) [0-9a-f]{40,64} [0-3]\t(.+)$/s.exec(line) ?? [];
        // A file's name is not used, so one that is no text does no harm.
        return mode === undefined || (mode === "160000" && !isWhole(path)) ? undefined : { mode, path };
      });
      return entries.ok ? succeeded(entries.value.filter(({ mode }) => mode === "160000").map(({ path }) => path)) : entries;
    }),

  /** Whether git tracks a file, by its name in the folder. */
  tracks: (folder: string, { file }: { readonly file: string }) =>
    command<boolean>(folder, ["--literal-pathspecs", "ls-files", "--error-unmatch", "-z", "--", file], (out) => (out.raw.endsWith("\0") ? succeeded(true) : failed(out)), { codes: new Map([[1, false]]) }),

  /** What the worktree holds that no commit does, an untracked file and a change inside a nested repository among it. It takes no lock, so it is in nobody's way. */
  status: (folder: string) =>
    command(folder, ["--no-optional-locks", "status", "--porcelain=v2", "-z", "--untracked-files=normal", "--no-renames"], (out) => each(out, "\0", changeOf), { entersNested: true }),

  /** The commit a name stands for, `HEAD` or `refs/heads/main` or an id, or null where there is none. */
  commitAt: (folder: string, { name }: { readonly name: string }) =>
    command<Commit | null>(folder, ["rev-parse", "--verify", "--quiet", "--end-of-options", `${name}^{commit}`], (out) => only(out, commitOf), { codes: new Map([[1, null]]) }),

  /** The commits of a branch that an older one does not hold, newest first, a merged branch by its merge alone. */
  commitsSince: (folder: string, { branch, since }: { readonly branch: string; readonly since: Commit }) =>
    command(folder, ["rev-list", "--first-parent", "--end-of-options", `refs/heads/${branch}`, `^${since}`], (out) => each(out, "\n", commitOf)),

  /** Every commit of a branch that an older one does not hold, in any order, those that came with a merged branch among them. */
  everyCommitSince: (folder: string, { branch, since }: { readonly branch: string; readonly since: Commit }) =>
    command(folder, ["rev-list", "--end-of-options", `refs/heads/${branch}`, `^${since}`], (out) => each(out, "\n", commitOf)),

  /**
   * The commits of a branch since an older one, by first parents, with what each changed, the oldest first. Every setting that would change how a commit is listed, or have its
   * signature looked at by a program, is answered here by an option.
   */
  changesSince: (folder: string, { branch, since }: { readonly branch: string; readonly since: Commit }) =>
    command(folder, [
      "log", "--first-parent", "--reverse", "--diff-merges=first-parent", "--name-only", "--no-renames", "--no-relative", "--no-ext-diff", "--no-show-signature", "-z", "--format=%x00%H",
      "--end-of-options", `refs/heads/${branch}`, `^${since}`,
    ], changesIn),

  /** How many commits the worktree stands past one. */
  commitsAhead: (folder: string, { of }: { readonly of: Commit }) =>
    command(folder, ["rev-list", "--count", "--end-of-options", "HEAD", `^${of}`], (out) => only(out, (line) => (/^\d+$/.test(line) ? Number(line) : undefined))),

  /**
   * The files the worktree's commits change since the one it has in common with another, from the top of the worktree. What was changed and
   * changed back is none, and a file that was moved stands under its new name alone.
   */
  filesAhead: (folder: string, { of }: { readonly of: Commit }) =>
    command(folder, ["diff", "--name-only", "--find-renames", "--no-relative", "--no-ext-diff", "--ignore-submodules=none", "-z", "--end-of-options", `${of}...HEAD`], (out) => each(out, "\0", pathOr)),

  /** The files a commit holds, from the top of the worktree, and the folder of each nested repository. */
  filesAt: (folder: string, { commit }: { readonly commit: Commit }) =>
    command(folder, ["ls-tree", "-r", "-z", "--name-only", "--full-tree", "--end-of-options", commit], (out) => each(out, "\0", pathOr)),

  /**
   * The commits that were made in a worktree, as the log git keeps of its head tells them, newest first. One it was only moved onto, by a
   * merge, a reset, a checkout or a fast-forward, stood already. None where git keeps no such log.
   */
  commitsMadeIn: (folder: string) =>
    command(folder, ["log", "--walk-reflogs", "--no-show-signature", "--format=%H %gs", "HEAD", "--"], (out) => {
      const all = each(out, "\n", movedTo);
      return all.ok ? succeeded(all.value.flatMap(({ commit, isMade }) => (isMade ? [commit] : []))) : all;
    }),

  /** The files a commit holds, each with its bytes there, from the top of the worktree. A nested repository has none. */
  sizesAt: (folder: string, { commit }: { readonly commit: Commit }) =>
    command(folder, ["ls-tree", "-r", "-l", "-z", "--full-tree", "--end-of-options", commit], (out) => sizesIn(out, /^\d{6} (?:blob|commit) [0-9a-f]{40,64} +(\d+|-)\t(.+)$/s)),

  /** The files as the next commit would hold them, from the folder. One that a merge left in conflict is not among them. */
  sizesInIndex: (folder: string) =>
    command(folder, ["ls-files", "-z", "--format=%(stage) %(objectsize) %(path)"], (out) => sizesIn(out, /^(?:0 (\d+|-)|[123] (?:\d+|-)) (.+)$/s)),

  /** What a file held at a commit, by its path from the top of the worktree. git refuses where the commit holds no such file. */
  fileAt: (folder: string, { commit, path }: { readonly commit: Commit; readonly path: string }) =>
    command(folder, ["cat-file", "blob", "--end-of-options", `${commit}:${path}`], (out) => succeeded(out)),

  /** Whether a commit is one of those another was made from, or that very one. */
  isHeldBy: (folder: string, { commit, by }: { readonly commit: Commit; readonly by: Commit }) =>
    command<boolean>(folder, ["merge-base", "--is-ancestor", "--end-of-options", commit, by], () => succeeded(true), { codes: new Map([[1, false]]) }),

  /** Whether one of the files a commit holds has a line that the pattern describes. The files are named from the top of the worktree, and a `*` takes in the folders below. */
  holdsLine: (folder: string, { commit, files, pattern }: { readonly commit: Commit; readonly files: string; readonly pattern: string }) =>
    command<boolean>(folder, ["grep", "-q", "-I", "-G", "--no-textconv", "--no-recurse-submodules", "-e", pattern, commit, "--", `:(top)${files}`], () => succeeded(true), { codes: new Map([[1, false]]) }),

  /** The address a push to a remote goes to, which may hold a password, or null where there is no such remote. */
  remoteAddress: (folder: string, { remote }: { readonly remote: string }) =>
    command<RawText | null>(folder, ["remote", "get-url", "--push", "--", remote], (out) => only(out, (line) => (line === "" ? undefined : { raw: line })), { codes: new Map([[2, null]]) }),

  /** The branch checked out in a worktree, whether it holds a commit yet or not. Null where none is. */
  branchAt: (folder: string) => command<string | null>(folder, ["symbolic-ref", "--quiet", "HEAD"], (out) => only(out, branchOf), { codes: new Map([[1, null]]) }),

  /** Every branch and every tag, by its whole name. */
  branchesAndTags: (folder: string) =>
    command(folder, ["for-each-ref", "--format=%(refname)", "refs/heads", "refs/tags"], (out) => each(out, "\n", (line) => (/^refs\/(?:heads|tags)\/./.test(line) ? line : undefined))),

  /** Whether git takes a name for a branch. It reads its own shorthand for another branch too, and prints that one: such a name is none. */
  takesForABranch: (folder: string, { name }: { readonly name: string }) =>
    command<boolean>(folder, ["check-ref-format", "--branch", name], (out) => only(out, (line) => line === name), { codes: new Map([[128, false]]) }),

  /** The commit a branch stands at, with the first line of its message. Null where there is no such branch: git tells of those below the name too. */
  headOf: (folder: string, { branch }: { readonly branch: string }) =>
    command<HeadOfABranch | null>(folder, ["for-each-ref", "--format=%(objectname) %(refname) %(contents:subject)", `refs/heads/${branch}`], (out) => {
      const all = each(out, "\n", headIn);
      return all.ok ? succeeded(all.value.find((one) => one.branch === branch) ?? null) : all;
    }),

  /** The tags whose commit a branch holds, in the order of their names, and how far a head has gone from each. git counts so from 2.41 on, and refuses before. */
  tagsOf: (folder: string, { branch, head }: { readonly branch: string; readonly head: Commit }) =>
    command(folder, ["for-each-ref", `--merged=refs/heads/${branch}`, `--format=%(objectname) %(*objectname) %(ahead-behind:${head}) %(refname:strip=2)`, "refs/tags"], (out) => each(out, "\n", tagOf)),

  /** The settings by which a push sends more than it names, or elsewhere, from every file git reads for the folder, the person's own among them. */
  pushSettings: (folder: string) =>
    command<readonly PushSetting[]>(folder, ["config", "--includes", "--show-scope", "-z", "--get-regexp", "^(push\\..*|submodule\\.recurse|remote\\..*\\.(push|mirror))$"], pushSettingsIn, { codes: new Map([[1, []]]) }),

  /** The commits that an older one does not hold, by first parents from one of them, newest first: what each was made from, and the files it holds as one tree. */
  lineage: (folder: string, { from, since }: { readonly from: Commit; readonly since: Commit }) =>
    command(folder, ["log", "--first-parent", "--no-show-signature", "--format=%H %T %P", "--end-of-options", from, `^${since}`], (out) => each(out, "\n", madeOf)),

  /** The files git's own merge of two commits would hold, as a tree, or null where they conflict. Nothing that is checked out changes. */
  mergedTree: (folder: string, { into, commit }: { readonly into: Commit; readonly commit: Commit }) =>
    command<string | null>(folder, ["merge-tree", "--write-tree", "--end-of-options", into, commit], (out) => only(out, treeOf), { codes: new Map([[1, null]]) }),

  worktrees: (folder: string) => command(folder, ["worktree", "list", "--porcelain", "-z"], worktreesIn),

  /** With a new branch, or on the commit alone. */
  addWorktree: (folder: string, { at, branch, commit }: { readonly at: OwnedPath; readonly branch: string | null; readonly commit: Commit }) =>
    command(folder, (place) => ["worktree", "add", "--quiet", ...(branch === null ? ["--detach"] : ["-b", branch]), place, commit], nothing, { at, fillsNew: true }),

  /** It is never forced: git refuses one that holds uncommitted work. */
  removeWorktree: (folder: string, { at }: { readonly at: OwnedPath }) => command(folder, (place) => ["worktree", "remove", place], nothing, { at }),

  /** Merges a commit into what is checked out, with a commit of its own, whose message goes to the host with the branch and so is masked. git gives one code for a merge that stopped on a conflict and for some it never began, so both are refusals: the first stays as it is, and its conflicts stand in the status. */
  merge: (folder: string, { commit, message }: { readonly commit: Commit; readonly message: MaskedText }) =>
    command(folder, ["merge", "--no-ff", "--quiet", "-m", message, commit], nothing),

  /** The files that differ from what a merge left where it stopped, be they in the index or not. A new one that git does not track yet is in the status alone. Of a nested repository it tells the commit alone and enters none. git refuses where no merge stopped. */
  changedSinceTheMerge: (folder: string) =>
    command(folder, ["diff", "--name-only", "--no-renames", "--no-relative", "--no-ext-diff", "--ignore-submodules=dirty", "-z", "--end-of-options", "AUTO_MERGE"], (out) => each(out, "\0", pathOr)),

  /** Commits a merge that stopped, with these files as they stand now. */
  commitMerge: (folder: string, { files }: { readonly files: readonly [string, ...(readonly string[])] }) =>
    command(folder, ["--literal-pathspecs", "commit", "--quiet", "--no-edit", "--cleanup=strip", "--include", "--", ...files], nothing),

  /** Gives up a merge that stopped, with all that was done to settle it. */
  abandonMerge: (folder: string, { at }: { readonly at: OwnedPath }) => command(folder, (place) => ["-C", place, "merge", "--abort"], nothing, { at }),

  /** Moves a branch that is checked out nowhere, and only from the commit it is expected to stand at. git refuses where it stands elsewhere, and changes nothing. */
  moveBranch: (folder: string, { branch, from, to }: { readonly branch: string; readonly from: Commit; readonly to: Commit }) => command(folder, ["update-ref", `refs/heads/${branch}`, to, from], nothing),

  /** Moves the branch checked out here with its files, and only forwards. git refuses any other move, and changes nothing. */
  fastForward: (folder: string, { to }: { readonly to: Commit }) => command(folder, ["merge", "--ff-only", "--quiet", to], nothing),

  // ---- for whoever reads a change

  /** What the messages of the commits say that one commit holds and an older one does not, the oldest first. A merge has none of its own to say. */
  messagesSince: (folder: string, { head, since }: { readonly head: Commit; readonly since: Commit }) =>
    command(folder, ["log", "--no-merges", "--reverse", "--no-show-signature", "--format=%B", "--end-of-options", head, `^${since}`], (out) => succeeded(out)),

  /** The lines in which the files of one commit differ from those of another, as a patch. */
  linesBetween: (folder: string, { from, to }: { readonly from: Commit; readonly to: Commit }) =>
    command(folder, ["diff", "--no-color", "--no-ext-diff", "--no-relative", "--end-of-options", from, to], (out) => succeeded(out)),

  /** What stands at the top of a commit's files, each as git lists it. */
  topOf: (folder: string, { commit }: { readonly commit: Commit }) =>
    command(folder, ["ls-tree", "-z", "--full-tree", "--end-of-options", commit], (out) => each(out, "\0", listedOf)),
  /** Files as one tree, from such a list. No commit holds it and nothing points to it, so git clears it away in time. */
  makeTree: (folder: string, { listed }: { readonly listed: readonly Listed[] }) =>
    command(folder, ["mktree", "-z"], (out) => only(out, treeOf), { input: { raw: listed.map(({ line }) => `${line}\0`).join("") } }),
  /** A commit of such a tree, made from none. No branch holds it. */
  commitOfTree: (folder: string, { tree, message }: { readonly tree: string; readonly message: MaskedText }) =>
    command(folder, ["commit-tree", "-m", message, tree], (out) => only(out, commitOf)),
} as const;

// ---- reading what git prints

/** What stands before each end. The first that is not what the command prints is the error, and so is a last one that was cut off. */
function each<T>({ raw }: RawText, end: string, read: (line: string) => T | undefined): Result<readonly T[], RawText> {
  const lines = raw.split(end);
  const rest = lines.pop() ?? "";
  const found: T[] = [];
  for (const line of lines) {
    const one = read(line);
    if (one === undefined) return failed({ raw: line });
    found.push(one);
  }
  return rest === "" ? succeeded(found) : failed({ raw: rest });
}
function only<T>(out: RawText, read: (line: string) => T | undefined): Result<T, RawText> {
  const all = each(out, "\n", read);
  if (!all.ok) return all;
  const [first, ...more] = all.value;
  return first === undefined || more.length > 0 ? failed(out) : succeeded(first);
}
const nothing = (): Result<null, never> => succeeded(null);
/** A path that is the whole piece. */
const pathOr = (piece: string): string | undefined => (piece === "" ? undefined : piece);

/** A name that held a byte that is no text has another letter in its place, and names nothing. */
const isWhole = (name: string): boolean => name !== "" && !name.includes("\uFFFD");

function commitOf(text: string): Commit | undefined {
  const id = parseId("commit", text);
  return id.ok ? id.value : undefined;
}

/** What stands at the top of a commit's files, by its name, and the line git lists it by. */
export interface Listed {
  readonly name: string;
  readonly line: string;
}
function listedOf(line: string): Listed | undefined {
  const name = /^\d{6} (?:blob|tree|commit) [0-9a-f]{40,64}\t(.+)$/s.exec(line)?.[1];
  return name === undefined || !isWhole(line) ? undefined : { name, line };
}

/** What git says where it made the commit, and did not go to one that stood. */
const MAKES = /^(?:commit(?: \((?!merge\))[^)]*\))?|cherry-pick|revert|am|.* \((?:pick|squash|fixup|reword|continue)\)):/;
function movedTo(line: string): { readonly commit: Commit; readonly isMade: boolean } | undefined {
  const [, id = "", how = ""] = /^(\S+) (.*)$/.exec(line) ?? [];
  const commit = commitOf(id);
  return commit === undefined ? undefined : { commit, isMade: MAKES.test(how) && !/: [Ff]ast-forward$/.test(how) };
}

/** The short name of a branch, from its whole one. */
const branchOf = (text: string): string | undefined => /^refs\/heads\/(.+)$/s.exec(text)?.[1];
const treeOf = (text: string): string | undefined => (/^(?:[0-9a-f]{40}|[0-9a-f]{64})$/.test(text) ? text : undefined);
function madeOf(line: string): MadeCommit | undefined {
  const [commit = "", tree = "", ...parents] = line.split(" ");
  // The first commit of all was made from none, and its line ends on a blank.
  const [id, files, all] = [commitOf(commit), treeOf(tree), (parents.length === 1 && parents[0] === "" ? [] : parents).map(commitOf)];
  return id === undefined || files === undefined || parents.length === 0 || all.includes(undefined) ? undefined : { commit: id, tree: files, parents: all.flatMap((one) => one ?? []) };
}

function headIn(line: string): HeadOfABranch | undefined {
  const [, id = "", branch, subject = ""] = /^(\S+) refs\/heads\/(\S+) (.*)$/.exec(line) ?? [];
  const commit = commitOf(id);
  return commit === undefined || branch === undefined ? undefined : { branch, commit, subject: { raw: subject } };
}

/** Its own id, the commit it is a note on where it is one, how many commits it is ahead of the head and behind it, and its name. */
function tagOf(line: string): Tag | undefined {
  const [, own = "", on = "", ahead, behind, tag] = /^(\S+) (\S*) (\d+) (\d+) (.+)$/.exec(line) ?? [];
  const commit = commitOf(on === "" ? own : on);
  return commit === undefined || tag === undefined ? undefined : { tag, commit, behind: ahead === "0" ? Number(behind) : null };
}

/** The bytes are the first thing the form holds, and the path the second. What has no bytes of its own is left out. */
function sizesIn(out: RawText, form: RegExp): Result<readonly SizedFile[], RawText> {
  const all = each(out, "\0", (line) => {
    const [, bytes = "-", path] = form.exec(line) ?? [];
    return path === undefined ? undefined : { path, bytes: bytes === "-" ? null : Number(bytes) };
  });
  return all.ok ? succeeded(all.value.flatMap(({ path, bytes }) => (bytes === null ? [] : [{ path, bytes }]))) : all;
}

/** For each commit an empty piece, its id, and its paths, of which the first has a line feed before it. */
function changesIn(out: RawText): Result<readonly ChangesOfCommit[], RawText> {
  const pieces = each(out, "\0", (piece) => piece);
  if (!pieces.ok) return pieces;
  const found: { readonly commit: Commit; readonly paths: string[] }[] = [];
  let before: "path" | "empty" | "commit" = "path";
  for (const piece of pieces.value) {
    const last = found.at(-1);
    if (before === "empty") {
      const commit = commitOf(piece);
      if (commit === undefined) return failed({ raw: piece });
      found.push({ commit, paths: [] });
      before = "commit";
    } else if (piece === "") before = "empty";
    else {
      const path = before === "commit" ? /^\n(.+)$/s.exec(piece)?.[1] : piece;
      if (last === undefined || path === undefined) return failed({ raw: piece });
      last.paths.push(path);
      before = "path";
    }
  }
  return before === "empty" ? failed({ raw: "" }) : succeeded(found);
}

const STATES: ReadonlyMap<string | undefined, Change["state"]> = new Map([["1", "changed"], ["u", "conflict"], ["?", "untracked"]]);
function changeOf(line: string): Change | undefined {
  const [, known, other, path = ""] = /^(?:(1|u) [.MTADRCU]{2} (?:N\.\.\.|S[.C][.M][.U])(?: [0-7]{6}){3,4}(?: [0-9a-f]{40,64}){2,3}|(\?)) (.+)$/s.exec(line) ?? [];
  const state = STATES.get(known ?? other);
  return state === undefined || !isWhole(path) ? undefined : { path, state };
}

const SCOPE = /^(?:system|global|local|worktree|command|unknown)$/;
/** Three pieces for each setting: its scope, its file, and its name and value with a line's end between them. */
function settingsIn(out: RawText): Result<readonly Setting[], RawText> {
  const pieces = each(out, "\0", (piece) => piece);
  if (!pieces.ok) return pieces;
  const found: Setting[] = [];
  for (let i = 0; i < pieces.value.length; i += 3) {
    const [scope = "", origin = "", setting = ""] = pieces.value.slice(i, i + 3);
    if (!SCOPE.test(scope)) return failed({ raw: scope });
    if (scope !== "local" && scope !== "worktree" && scope !== "unknown") continue;
    const [, name, value = ""] = /^([a-z0-9-]+\.(?:[^\n]*\.)?[a-z0-9-]+)(?:\n(.*))?$/s.exec(setting) ?? [];
    if (!origin.startsWith("file:")) return failed({ raw: origin });
    if (name === undefined) return failed({ raw: setting });
    found.push({ name, value, file: origin.slice("file:".length), scope: scope === "unknown" ? "unknown" : "repository" });
  }
  return succeeded(found);
}

/** Two pieces for each setting: its scope, and its name and value with a line's end between them. What is given on git's own command line is this program's. */
function pushSettingsIn(out: RawText): Result<readonly PushSetting[], RawText> {
  const pieces = each(out, "\0", (piece) => piece);
  if (!pieces.ok) return pieces;
  const found: PushSetting[] = [];
  for (let i = 0; i < pieces.value.length; i += 2) {
    const [scope = "", setting = ""] = pieces.value.slice(i, i + 2);
    if (!SCOPE.test(scope)) return failed({ raw: scope });
    const [, name, value = ""] = /^((?:push|submodule|remote)\.(?:[^\n]*\.)?[a-z0-9-]+)(?:\n(.*))?$/s.exec(setting) ?? [];
    if (name === undefined) return failed({ raw: setting });
    if (scope !== "command") found.push({ name, value });
  }
  return succeeded(found);
}

/** A worktree is its path, what is known of it, and an empty line. */
function worktreesIn(out: RawText): Result<readonly Worktree[], RawText> {
  const lines = each(out, "\0", (line) => line);
  if (!lines.ok) return lines;
  const found: Worktree[] = [];
  let open: { readonly path: string; commit: Commit | null; branch: string | null } | null = null;
  for (const line of lines.value) {
    const [, word = "", value = ""] = /^([A-Za-z]+)(?: (.+))?$/s.exec(line) ?? [];
    const commit = word === "HEAD" ? commitOf(value) : undefined;
    const branch = word === "branch" ? branchOf(value) : undefined;
    if (open === null) {
      if (word !== "worktree" || !isAbsolute(value) || !isWhole(value)) return failed({ raw: line });
      open = { path: value, commit: null, branch: null };
    } else if (line === "") {
      found.push(open);
      open = null;
    } else if (commit !== undefined) open.commit = /^0+$/.test(commit) ? null : commit;
    else if (branch !== undefined && isWhole(branch)) open.branch = branch;
    else if (!/^(?:bare|detached|locked|prunable)$/.test(word)) return failed({ raw: line });
  }
  return open === null ? succeeded(found) : failed({ raw: open.path });
}

// ---- starting one

/**
 * These belong to the repository and are switched off: its hooks folder, its monitor, its nested repositories, git's own later upkeep,
 * which would outlive the call, and the bundle a fetch reads first, for which no transport is asked.
 */
const SWITCHED_OFF = ["core.hooksPath=/dev/null", "core.fsmonitor=false", "submodule.recurse=false", "maintenance.auto=false", "fetch.bundleURI="].flatMap((setting) => ["-c", setting]);

export type NotAnswered =
  | NotRun | NoAnswer | NotOwned
  /** Nothing was started: git would work on other files than those of this place, since it is no worktree or its settings name another folder. */
  | { readonly why: "not-the-worktree"; readonly path: string }
  /** Nothing was started: these settings of the repository's own name a program for git to run. One the person wants belongs in their own configuration of git. */
  | { readonly why: "names-a-program"; readonly settings: readonly SettingPlace[] }
  /** Nothing was started: whether the files these name are included in the new worktree is known only once it stands. */
  | { readonly why: "on-a-condition"; readonly settings: readonly SettingPlace[] };
export interface SettingPlace {
  readonly name: string;
  /** Its whole path. */
  readonly file: string;
}

/** Starts one command of the list, once the settings of every repository it reads are known to name no program. */
export async function askGit<Gives>(asked: GitCommand<Gives>, deadline: Deadline): Promise<Result<Gives, NotAnswered>> {
  const { at } = asked;
  const first = at === null ? null : locate(at);
  if (first?.ok === false) return first;
  // git reads the settings of the worktree it works on, which may not be those of the folder it starts in.
  for (const folder of [asked.folder, ...(first === null || first.value.facts === null ? [] : [first.value.path])]) {
    const clear = await namesNone(folder, asked, deadline, new Set());
    if (!clear.ok) return clear;
  }
  if (first !== null && first.value.facts !== null && !asked.fillsNew) {
    const { path } = first.value;
    const top = await run(COMMANDS.top(path), "", deadline);
    if (!top.ok) return top;
    if (top.value !== path) return failed({ why: "not-the-worktree", path });
  }
  // Looked at again as the last thing before the start: what stood there may be a link by now.
  const last = at === null ? null : locate(at);
  if (last?.ok === false) return last;
  return run(asked, last?.value.path ?? "", deadline);
}

/** Whether the settings a command reads in a folder name no program. A setting that is written after this is not seen. */
async function namesNone(folder: string, asked: Pick<GitCommand<unknown>, "entersNested" | "fillsNew">, deadline: Deadline, above: ReadonlySet<string>): Promise<Result<null, NotAnswered>> {
  const settings = await run(COMMANDS.settings(folder), "", deadline);
  if (!settings.ok) return settings;
  const stopping = settings.value.filter((one) => namesProgram(one) || (asked.fillsNew && isConditional(one)));
  if (stopping.length === 0 && !asked.entersNested) return succeeded(null);

  const top = await run(COMMANDS.top(folder), "", deadline);
  const own = stopping.filter((one) => one.scope === "repository" || !liesOutside(one.file, folder, top.ok ? top.value : null));
  if (own.length === 0 && !asked.entersNested) return succeeded(null);
  if (!top.ok) return top;
  const programs = own.filter(namesProgram);
  const conditions = own.filter(isConditional);
  const placed = (found: readonly Setting[]): readonly SettingPlace[] => found.map(({ name, file }) => ({ name, file: resolve(top.value, file) }));
  if (programs.length > 0) return failed({ why: "names-a-program", settings: placed(programs) });
  if (conditions.length > 0) return failed({ why: "on-a-condition", settings: placed(conditions) });

  // A nested one may lead back to a repository round it, which was asked already: by a link, or since git finds no git folder in it.
  if (above.has(top.value)) return succeeded(null);
  const nested = await run(COMMANDS.nested(top.value), "", deadline);
  if (!nested.ok) return nested;
  for (const path of nested.value.map((one) => join(top.value, one))) {
    // One that is not checked out has no git of its own. Where that cannot be told the start in it says so.
    const filled = holdsGit(path);
    if (filled.ok && !filled.value) continue;
    const clear = await namesNone(path, asked, deadline, new Set([...above, top.value]));
    if (!clear.ok) return clear;
  }
  return succeeded(null);
}

/**
 * Whether the place of a file proves that it is not the repository's. It lies, by its name and by where that leads, in no worktree that
 * is known here: the one at `top`, where there is one, and the one the git folder stands in, from which every other is made.
 */
function liesOutside(file: string, folder: string, top: string | null): boolean {
  if (!isAbsolute(file) || !isWhole(file)) return false;
  const [git, leads] = [gitFolderOver(folder), resolved(file)];
  if (!git.ok || !leads.ok) return false;
  const places = [...(top === null ? [] : [top]), ...(git.value === null ? [] : [git.value, dirname(git.value)])];
  return !places.some((place) => holds(place, resolve(file)) || holds(place, leads.value));
}

/** The one start of git. */
async function run<Gives>({ folder, words, reads, codes, input }: GitCommand<Gives>, at: string, deadline: Deadline): Promise<Result<Gives, NotRun | NoAnswer>> {
  const ran = await start("git", [...SWITCHED_OFF, ...words(at)], { folder, deadline, ...(input === null ? {} : { input }) });
  if (!ran.ok) return ran;
  const { code, out, err } = ran.value;
  const other = codes.get(code);
  if (other !== undefined) return succeeded(other);
  if (code !== 0) return failed({ why: "refused", code, said: { raw: err.raw.trim() } });
  const value = reads(out);
  return value.ok ? value : failed({ why: "not-understood", said: value.error });
}
