// The action table, and which of its actions a command would do. An action that is in neither list here is free. A tool of bionic's own
// that asks says so in the table of tools, where it is asked each time and no permission given beforehand covers it.
import type { RawText } from "../../core/calls.ts";
import { type MaskedText, maskCommand } from "../../core/mask.ts";
import { short } from "../../core/text/commit.ts";
import type { ConfigurationFault, ConfigurationValues } from "../../formats/documents/configuration.ts";
import { readCommand } from "../shell-command/command-text.ts";
import { gitCommandsIn } from "../shell-command/git-commands.ts";
import { FEEDS, IN_THIS_SHELL, SHELLS } from "../shell-command/programs.ts";
import type { CommandsRun, FilesTouched, GitCommand, RunCommand, ShellCommand, Unread } from "../shell-command/types.ts";
import { commandsRun, doer, prefixName } from "../shell-command/where.ts";
import { actionNamedIn, handedOn, type Hidden, hiddenInForeign, naming, type ProjectAction, programOf, projectAction, projectsOwn, typed } from "./hidden-actions.ts";
import { hostChange } from "./host-changes.ts";
import { type FoundPush, pushAction, pushesSubtree, pushIn, type PushNote, type PushPlace } from "./pushes.ts";
import type { ActionTable } from "./types.ts";

// ---- the table

/** Each may be permitted beforehand for one named thing. */
export const ACTION_TABLE = [
  { name: "merge", class: "permanent", standing: true },
  { name: "push-to-integration-branch", class: "permanent", standing: true },
  { name: "rewrite-or-delete", class: "permanent", standing: true },
  { name: "change-code-host", class: "permanent", standing: true },
  { name: "push-tag", class: "public", standing: true },
  { name: "publish", class: "public", standing: true },
  { name: "change-protection", class: "protection", standing: true },
  { name: "change-permission-settings", class: "protection", standing: true },
] as const satisfies ActionTable;
export type ListedName = (typeof ACTION_TABLE)[number]["name"];

/** What the orchestrator does unasked and no agent does: others see it, and it can be taken back. */
const OF_THE_ORCHESTRATOR = ["push", "tag", "pull-request", "issue"] as const;
type OrchestratorsName = (typeof OF_THE_ORCHESTRATOR)[number];

/** What an action needs before it is done. */
export const needOf = (name: string): "the-principal" | "the-orchestrator" | "nothing" =>
  ACTION_TABLE.some((one) => one.name === name) ? "the-principal" : OF_THE_ORCHESTRATOR.some((one) => one === name) ? "the-orchestrator" : "nothing";

/** The project's own commands that ask. One that is stated wrong comes first, so that no other stands for it. */
export const projectActions = (commands: ConfigurationValues["screen-commands"], faults: readonly ConfigurationFault[]): readonly ProjectAction[] => [
  ...faults.flatMap((fault) => (fault.how === "not-a-value" && fault.key === "screen-commands" && fault.part !== "" ? [projectAction(fault.part, null)] : [])),
  ...(commands ?? []).map(({ command, question }) => projectAction(command, question)),
];

// ---- what a command does

/** What its command does not say by itself: how a merge is made and at which commit, which branch a push stands on, and that it may send more. */
export type Note = "squashed" | "rebased" | "branch-deleted" | `at:${string}` | PushNote;

/** One action of a command that is not free. */
export interface FoundAction {
  /** Of one of the two lists, or a command of the project's own. */
  readonly name: string;
  readonly needs: "the-principal" | "the-orchestrator";
  /** The command that does it. Empty for one that no command alone does. */
  readonly command: MaskedText;
  readonly notes: readonly Note[];
  /** The project's question. Empty where the table's own is asked. */
  readonly question: string;
  readonly merge: Merge | null;
}
export interface Merge {
  /** As the command names it. Null where it means the one of the branch it stands on. */
  readonly request: string | null;
  /** The one commit it is held to. Null where a later one could be merged as well. */
  readonly commit: string | null;
  /** The command that merges it, without a commit. */
  readonly command: MaskedText;
}

/** What the words of a command say of its actions. What its pushes do is known once git was asked about their places. */
export interface ActionsNamed {
  readonly actions: readonly FoundAction[];
  readonly pushes: readonly FoundPush[];
  /** What a part nobody can read may hide. Null where there is none that may. */
  readonly unread: Hidden | null;
  /** A command of the project's own that is stated wrong and would be asked about here. */
  readonly misstated: string | null;
}

const masked = (words: string): MaskedText => maskCommand({ raw: words });
const made = (name: ListedName | OrchestratorsName, command: readonly string[], notes: readonly Note[] = [], merge: Merge | null = null): FoundAction =>
  ({ name, needs: needOf(name) === "the-principal" ? "the-principal" : "the-orchestrator", command: masked(command.join(" ")), notes, question: "", merge });

const TAKES_A_WORD_TO_MERGE = /^(?:--body|--body-file|--subject|--author-email|--repo|-[dmrs]*[AbFtR])$/;
/** A merge by the code host's own program. */
function mergeOf(one: ShellCommand): FoundAction {
  const words = doer(one).words.map((word) => ({ said: typed(word), typedAs: word.word.text }));
  const [commits, kept, operands, notes]: [string[], string[], string[], Note[]] = [[], [], [], []];
  let waits = false;
  for (let at = 0; at < words.length; at++) {
    const { said, typedAs } = words[at] ?? { said: "", typedAs: "" };
    if (said === "--match-head-commit") commits.push(words[++at]?.said ?? "");
    else if (said.startsWith("--match-head-commit=")) commits.push(said.slice("--match-head-commit=".length));
    else if (said.startsWith("--auto")) waits = true;
    else {
      kept.push(typedAs);
      if (TAKES_A_WORD_TO_MERGE.test(said)) kept.push(words[++at]?.typedAs ?? "");
      else if (!said.startsWith("-")) operands.push(said);
      else if (/^-(?:-squash$|[a-z]*s)/.test(said)) notes.push("squashed");
      else if (/^-(?:-rebase$|[a-z]*r)/.test(said)) notes.push("rebased");
      if (/^-(?:-delete-branch$|[a-z]*d)/.test(said)) notes.push("branch-deleted");
    }
  }
  const [request = null] = operands.slice(2);
  const [commit = ""] = commits;
  const isHeld = !waits && commits.length === 1 && /^[0-9a-f]{40}$/.test(commit);
  const command = ["gh", ...kept];
  // The commit is a long number, as a secret may be, and stands in the note as its first figures, which no mask covers.
  return made("merge", command, [...(isHeld ? [`at:${short(commit)}` as const] : []), ...notes], { request, commit: isHeld ? commit : null, command: masked(command.join(" ")) });
}
/** A merge by a free request to the code host, which holds it to no commit. */
function mergeByRequest(words: readonly string[]): FoundAction {
  const number = words.map((word) => /\/pulls\/([0-9]+)\/merge/i.exec(word)?.[1]).find((one) => one !== undefined) ?? null;
  return made("merge", ["gh", ...words], [], { request: number, commit: null, command: masked(`gh pr merge ${number ?? "<number>"} --merge`) });
}

/** What of `git tag` only shows. */
const SHOWS_TAGS = /^(?:-l|--list|-n.*|--contains.*|--no-contains.*|--merged.*|--no-merged.*|--points-at.*|-v|--verify|--sort.*|--format.*|--column.*|-i|--ignore-case)$/;

/** A text handed on by a program nobody knows may hold another such text, and that one a third. */
const DEEPEST = 3;

interface Reading {
  readonly text: string;
  readonly run: CommandsRun;
  readonly listed: readonly ProjectAction[];
  /** How many programs nobody knows handed this text on. */
  readonly depth: number;
}

/** What runs the lines it is given to read, and gets them from a program. */
const isFed = (name: string): boolean => SHELLS.has(name) || FEEDS.has(name) || IN_THIS_SHELL.has(name);
/** The words that are a caller's, handed on as they are. */
const IS_THE_CALLERS = /^["']?\$(?:[@*1-9]|\{[@*1-9]\})["']?$/;

/** What a place that nobody can read may hide. */
function hiddenInUnread({ from, to }: Unread, { text, run, listed }: Reading): Hidden | null {
  const words = text.slice(from, to);
  const started = run.commands.find(({ command: { program } }) => program?.is === "given" && program.from === from && program.to === to)?.command;
  if (started !== undefined) {
    const { name } = programOf(started);
    if (!isFed(name)) return null;
    // The lines of a file are its own, as those of a script that is started by its name are. Beside a text that names an action they
    // may be the rest of it.
    const readsAFile = started.redirections.some(({ does }) => does === "read");
    return readsAFile && actionNamedIn(text, listed, "anywhere") === null ? null : { why: "is-fed", named: name };
  }
  // What a program writes is run here as it comes, and no word of it is in the text.
  if (/^["'\s]*(?:\$\((?!\()|`|<\()/.test(words)) return { why: "is-made", named: "" };
  // Where the commands of such a text were read, each of them says itself what nobody knows of it.
  return run.commands.some(({ command }) => command.from >= from && command.to <= to) ? null : naming(actionNamedIn(words, listed, "beside-git"));
}

/** What one command may hide, where only the shell knows its program or its command of git's. */
function hiddenInCommand({ command }: RunCommand, git: GitCommand | undefined, before: ShellCommand | undefined, { text, listed }: Reading): Hidden | null {
  const { program } = command;
  if (program?.is === "unread") return IS_THE_CALLERS.test(program.word.text) && command.arguments.length === 0 ? null : naming(actionNamedIn(text, listed, "anywhere"));
  if (git !== undefined) {
    const { words } = doer(command);
    const isUnread = git.name === null && (git.givenMore || words.some(({ is }) => is === "unread"));
    const isAlias = (git.name === "config" && git.arguments.some((one) => typed(one).startsWith("alias."))) || git.settings.some((one) => typed(one).startsWith("alias."));
    return isUnread || isAlias ? naming(actionNamedIn(text, listed, "beside-git")) : null;
  }
  return hiddenInForeign(command, before, listed);
}

const isSame = (one: FoundAction, other: FoundAction): boolean => one.name === other.name && one.command === other.command && one.notes.every((note, at) => note === other.notes[at]);

/** One thing that a text says of its actions. */
type Said = { readonly is: "action"; readonly action: FoundAction } | { readonly is: "push"; readonly push: FoundPush } | { readonly is: "hides"; readonly hidden: Hidden } | { readonly is: "misstated"; readonly command: string };

/** What a text says of its actions, in the order it stands there. */
function read(reading: Reading): readonly Said[] {
  const { text, run, listed, depth } = reading;
  const said: Said[] = [];
  const hides = (hidden: Hidden | null): void => { if (hidden !== null) said.push({ is: "hides", hidden }); };
  for (const place of run.unread) hides(hiddenInUnread(place, reading));
  for (const [at, one] of run.commands.entries()) {
    const { command } = one;
    const program = programOf(command);
    // What `xargs` adds stands in no word, so nobody knows it.
    const words = [...program.words, ...(command.prefixes.some((prefix) => prefixName(prefix) === "xargs") ? ["{}"] : [])];
    const [git] = gitCommandsIn({ commands: [one], unread: [] });
    const push = git === undefined ? null : pushIn(git, one, run.commands.slice(0, at), text, depth > 0);
    const found = push === null ? actionOf(program.name, words, git, command) : null;
    if (push !== null) said.push({ is: "push", push });
    if (found !== null) said.push({ is: "action", action: found });
    if (push !== null || found?.needs === "the-principal") continue;
    const hidden = found === null ? hiddenInCommand(one, git, run.commands[at - 1]?.command, reading) : null;
    hides(hidden);
    if (hidden !== null) continue;
    const own = projectsOwn(program.name, words, listed);
    if (own?.question === null) said.push({ is: "misstated", command: own.command });
    else if (own !== undefined) said.push({ is: "action", action: { name: own.command, needs: "the-principal", command: masked([program.name, ...words].join(" ")), notes: [], question: own.question, merge: null } });
    if (own !== undefined || found !== null || depth >= DEEPEST) continue;
    for (const handed of handedOn(command, git?.name ?? null, listed)) {
      if (handed.is === "word" && actionNamedIn(handed.text, listed, "beside-git") === null) continue;
      const inner = read({ ...reading, text: handed.text, run: commandsRun(readCommand({ raw: handed.text }), { folder: one.where.meant ?? "/", variables: {} }), depth: handed.is === "word" ? DEEPEST : depth + 1 });
      const names = inner.filter(({ is }) => is === "action" || is === "push");
      // Where the command's own folder is not known, neither is that of what it hands on.
      said.push(...(handed.is === "tail" ? inner : names).map((each): Said => (each.is === "push" && one.where.meant === null ? { is: "push", push: { ...each.push, git: { ...each.push.git, where: one.where } } } : each)));
      if (names.length > 0) break;
    }
  }
  return said;
}

function actionOf(program: string, words: readonly string[], git: GitCommand | undefined, command: ShellCommand): FoundAction | null {
  const told = git?.arguments.map(typed) ?? [];
  if (git?.name === "tag" && told.length > 0 && !told.some((word) => SHOWS_TAGS.test(word))) return made("tag", ["git", ...words]);
  if (git !== undefined && pushesSubtree(git)) return made("change-code-host", ["git", ...words]);
  const change = hostChange(program, words);
  if (change === null) return null;
  if (change === "merge") return mergeOf(command);
  return change === "merge-by-request" ? mergeByRequest(words) : made(change, [program, ...words]);
}

/** A command as it was typed, with what is known of it. */
export interface CommandRead {
  readonly text: RawText;
  readonly run: CommandsRun;
  readonly files: FilesTouched;
}

/** What the words of a command say of its actions. */
export function actionsNamed({ text: { raw: text }, run, files }: CommandRead, listed: readonly ProjectAction[]): ActionsNamed {
  const said = read({ text, run, listed, depth: 0 });
  const actions = said.flatMap((one) => (one.is === "action" ? [one.action] : []));
  return {
    actions: actions.filter((one, at) => actions.findIndex((other) => isSame(one, other)) === at),
    pushes: said.flatMap((one) => (one.is === "push" ? [one.push] : [])),
    unread: said.find((one) => one.is === "hides")?.hidden ?? naming(settingsNamed(text, run, files)),
    misstated: said.find((one) => one.is === "misstated")?.command ?? null,
  };
}

// ---- the settings of the table itself

/** The configuration file, as a folder that tells no capitals apart reads its name, and its folder, bare or with a pattern in it. */
const CONFIGURATION = /\.bionic(?:[/.]*(?:[^/a-z0-9_.-]|$)|\/[^\s/]*[*?[{])|con(?:fi|\ufb01)g\.yaml/i;
const namesConfiguration = (text: string): boolean => CONFIGURATION.test(text) || text.split(/\s/).some((word) => {
  const from = word.search(/\.bionic\//i);
  return from >= 0 && word.includes("/..", from);
});
const TELLS_OF_IT = /^(?:git (?:commit|log|show|diff|grep|blame|add|status)|gh (?:pr|issue))(?: |$)/;

/** Whether a command that may write anything names the configuration file or its folder, or stands in that folder. */
function settingsNamed(text: string, run: CommandsRun, { doubts }: FilesTouched): string | null {
  const isInDoubt = doubts.some(({ from, to, why }) => why !== "folder-not-known" && why !== "link-may-stand-there" && run.commands.some(({ command, where }) => {
    if (from < command.from || to > command.to) return false;
    const said = text.slice(command.from, command.to).replace(/["'\\]/g, "");
    if (TELLS_OF_IT.test(said) && !/ --output[ =]/.test(said)) return false;
    return [said, ...(where.folders ?? [])].some(namesConfiguration);
  }));
  return isInDoubt ? ".bionic/config.yaml" : null;
}

/** What only the disk and git say of a command. */
export interface AskedOfTheDisk {
  /** Of each push in its order. Null where the folder it runs in is not there, or the text does not say which it is. */
  readonly places: readonly (PushPlace | null)[];
  readonly integrationBranch: string | null;
  /** It writes or deletes the configuration file, or the folder that holds it. */
  readonly changesSettings: boolean;
}

/** Every action of a command that is not free. */
export function actionsOf({ actions, pushes }: ActionsNamed, { places, integrationBranch, changesSettings }: AskedOfTheDisk): readonly FoundAction[] {
  const pushed = pushes.flatMap((push, at): readonly FoundAction[] => {
    const place = places[at] ?? { branch: null, branches: new Set<string>(), tags: new Set<string>(), settings: [] };
    const found = pushAction(push, place, integrationBranch);
    return found === null ? [] : [made(found.name, found.command, found.notes)];
  });
  return [...actions, ...pushed, ...(changesSettings ? [made("change-permission-settings", [])] : [])];
}
