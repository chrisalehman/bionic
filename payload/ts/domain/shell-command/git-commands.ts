// The commands of git's in a text: which each is and where it works, what a push sends, and what a commit takes in.
import { nameOf, replaced } from "./command-text.ts";
import { has, type Options, optionsAt, textOf, type ToldApart, toldApart, valuesOf } from "./options.ts";
import { gone, nowhere, type State } from "./state.ts";
import type { Argument, Commit, CommandsRun, GitCommand, Push, PushedReference, RunCommand, Staging, Where } from "./types.ts";
import { doer, prefixName, setBy } from "./where.ts";

const GLOBAL: Options = {
  takes: "-C -c --namespace --git-dir --work-tree --config-env --super-prefix --attr-source",
  alone: "-p -P -h -v --bare --exec-path --glob-pathspecs --help --html-path --icase-pathspecs --info-path --literal-pathspecs --man-path --no-advice --no-lazy-fetch --no-optional-locks --no-pager --no-replace-objects --noglob-pathspecs --paginate --version",
};

/** The variables by which git takes another repository than the one of its folder. */
const NAMES_REPOSITORY = /^GIT_(?:DIR|WORK_TREE|COMMON_DIR)$/;

/** From one place by the folders git is told to go to, each from the last. */
function by(where: Where, folders: readonly Argument[]): Where {
  let at: State = { folders: where.folders, meant: where.meant === null ? null : [where.meant], variables: new Map() };
  for (const folder of folders) at = { ...at, ...(folder.is === "given" ? gone(at, folder.value) : nowhere(at)) };
  return { folders: at.folders, meant: at.meant?.[0] ?? null };
}

/**
 * The words of git itself, and those of the command it is told, with where that one works. The command's name is in small letters: where a
 * disk does not tell capitals apart, git runs one that is a program of its own, such as `subtree`, in any case.
 */
export function gitWords(words: readonly Argument[], where: Where): { readonly options: ToldApart; readonly where: Where; readonly name: string | null; readonly words: readonly Argument[] } {
  const options = toldApart(words, GLOBAL, "at-the-first-operand");
  const [name, ...own] = options.operands;
  return { options, where: by(where, valuesOf(options, "-C")), name: name?.is === "given" ? name.value.toLowerCase() : null, words: own };
}

/** Every command of git's that a text runs. A program that only calls itself git is taken for it. */
export function gitCommandsIn({ commands }: CommandsRun): readonly GitCommand[] {
  const named = commands.some(({ command }) => setBy(command).some((name = "") => NAMES_REPOSITORY.test(name)) || command.arguments.some(({ word }) => NAMES_REPOSITORY.test(word.read.text.replace(/=.*$/s, ""))));
  return commands.flatMap(({ command, where }: RunCommand) => {
    if (nameOf(command.program ?? undefined) !== "git") return [];
    const { options, where: works, name, words } = gitWords(doer(command).words, where);
    return [{
      from: command.from, to: command.to, where: works, name, arguments: words, settings: valuesOf(options, "-c --config-env"),
      repositoryNamed: named || valuesOf(options, "--git-dir --work-tree").length > 0,
      givenMore: command.prefixes.some((prefix) => prefixName(prefix) === "xargs" && replaced(prefix) === undefined),
    }];
  });
}

// ---- a push

const PUSHES: ReadonlySet<string> = new Set(["push", "send-pack", "http-push"]);
/** The long options of a push, which git takes cut short too. */
const LONG = [
  "all", "atomic", "branches", "delete", "dry-run", "exec", "follow-tags", "force", "force-if-includes", "force-with-lease", "help", "helper-status", "ipv4", "ipv6", "mirror", "porcelain", "progress", "prune", "push-option", "quiet",
  "receive-pack", "recurse-submodules", "remote", "repo", "set-upstream", "signed", "stateless-rpc", "stdin", "tags", "thin", "verbose", "verify",
] as const;
type Long = (typeof LONG)[number];
const TAKES: ReadonlySet<Long> = new Set(["exec", "push-option", "receive-pack", "recurse-submodules", "remote", "repo"]);

/** One option of a push, and what stands in its word as its value. Null for a word of which an option is not known. */
function longOption(word: string): { readonly name: Long; readonly no: boolean; readonly value: string | undefined } | null {
  const [, no = "", typed = "", value] = /^--(no-)?([^=]*)(?:=([^]*))?$/.exec(word) ?? [];
  const near = LONG.filter((name) => name.startsWith(typed));
  const name = LONG.find((one) => one === typed) ?? (near.length === 1 ? near[0] : undefined);
  return name === undefined ? null : { name, no: no !== "", value };
}

const SHORT: Options = { takes: "-o", alone: "-f -d -D -n -v -q -u -4 -6 -h" };
const isBranch = (name: string): boolean => /^(?:refs\/)?heads\//.test(name);
const isTag = (name: string): boolean => /^(?:refs\/)?tags\//.test(name);

/** What a push sends. Null for any other command. */
export function pushOf({ name: command, arguments: words, givenMore }: GitCommand): Push | null {
  if (command === null || !PUSHES.has(command)) return null;
  let [force, removes, tags, every, more, dryRun, asTag] = [false, false, false, false, givenMore, false, false];
  let remote: string | null | undefined;
  const named: PushedReference[] = [];
  for (let at = 0; at < words.length; at++) {
    const word = words[at];
    const text = textOf(word);
    if (word === undefined || word.is === "unread") {
      more = true;
      if (remote === undefined) remote = null;
    } else if (text === "" || text === "--") continue;
    else if (text.startsWith("--")) {
      const option = longOption(text);
      if (option === null) more = true;
      // A `--no-` takes back a dry run alone, so that none hides a force.
      else if (option.no) dryRun &&= option.name !== "dry-run";
      else {
        const value = option.value ?? (TAKES.has(option.name) ? textOf(words[++at]) : undefined);
        dryRun ||= option.name === "dry-run";
        force ||= option.name.startsWith("force") || option.name === "mirror";
        every ||= ["all", "branches", "mirror", "stdin"].includes(option.name);
        removes ||= option.name === "delete" || option.name === "prune";
        tags ||= option.name.endsWith("tags");
        more ||= option.name === "recurse-submodules" && !/^(?:check|no)$/.test(value ?? "");
      }
    } else if (/^-./.test(text)) {
      const told = optionsAt(words, at, SHORT);
      more ||= told === undefined;
      force ||= told === undefined ? text.includes("f") : has(told, "-f");
      removes ||= told !== undefined && has(told, "-d -D");
      dryRun ||= told !== undefined && has(told, "-n");
      at += (told?.words ?? 1) - 1;
    } else if (remote === undefined) remote = text;
    else if (text === "tag" && !asTag) asTag = true;
    else {
      const [whole, forced] = text.startsWith("+") ? [text.slice(1), true] : [text, false];
      if (whole === ":") every = true;
      else {
        const [source = "", ...target] = whole.split(":");
        const to = target.at(-1) || source;
        const kind = asTag || isTag(to) ? "tag" : isBranch(to) ? "branch" : "named";
        named.push({ kind, from: source === "" ? null : asTag ? `refs/tags/${source}` : source, name: to.replace(/^(?:refs\/)?(?:heads|tags)\//, ""), does: source === "" ? "delete" : forced ? "rewrite" : "add" });
      }
      asTag = false;
    }
  }
  if (more) dryRun = false;
  const does: PushedReference["does"] = removes ? "delete" : force ? "rewrite" : "add";
  const all = (kind: PushedReference["kind"]): PushedReference => ({ kind, from: null, name: null, does });
  const references = [
    // Only `push` itself keeps to what git's settings say where nothing is named.
    ...(every || (named.length === 0 && command !== "push") ? [all("every-branch")] : named.length === 0 ? [all("configured")] : []),
    ...named.map((one) => (does === "add" || one.does === "delete" ? one : { ...one, does })),
    ...(tags ? [all("every-tag")] : []),
  ];
  return { remote: remote ?? null, references, more, dryRun };
}

// ---- a commit

const COMMITS: Options = {
  takes: "-m -F -C -c -t --message --file --reuse-message --reedit-message --fixup --squash --author --date --template --cleanup --trailer --pathspec-from-file",
  alone: "-a -p -e -i -n -o -q -s -v -z --all --allow-empty --allow-empty-message --amend --branch --dry-run --edit --gpg-sign --include --interactive --long --no-edit --no-gpg-sign --no-post-rewrite --no-signoff --no-status --no-verify --null --only --patch --pathspec-file-nul --porcelain --quiet --reset-author --short --signoff --status --untracked-files --verbose --verify",
  attached: "-u -S",
};

/** What a commit takes in by itself, beside what was added before. */
function ownStages({ where, arguments: words }: GitCommand): readonly Staging[] {
  const told = toldApart(words, COMMITS);
  // Where a person is asked what goes in, or git refuses the two together, the text does not say.
  if (has(told, "-p --patch --interactive")) return [];
  const listed = told.options.flatMap(({ name, value }) => (/^--pathspec-f/.test(name) ? [written(name), ...(value === null ? [] : [value])] : []));
  const named = [...listed, ...(told.operands.length === 0 ? [] : [written("--"), ...told.operands])];
  if (has(told, "-a --all")) return named.length === 0 ? [{ where, takes: "tracked" }] : [];
  return named.length === 0 ? [] : [{ where, takes: named }];
}
const PLACE = { from: 0, to: 0 } as const;
/** A word that stands for an option, and at no place of the text. */
const written = (value: string): Argument => ({ is: "given", ...PLACE, value, word: { ...PLACE, text: value, read: { text: value, places: [...value].map(() => 0) }, holds: [], closed: true } });

/**
 * The one command whose commit is held to what its step asks, to the text every session is given and to the instructions that were not read.
 * git makes a commit with each of the others too, or sets a branch to one. Of those it counts only who the caller is and where it works.
 */
const HELD_TO_ITS_STEP = "commit";
const COMMITTING: ReadonlySet<string> = new Set([HELD_TO_ITS_STEP, "merge", "revert", "cherry-pick", "am", "rebase", "commit-tree", "update-ref"]);
export const makesACommit = ({ name }: GitCommand): boolean => name !== null && COMMITTING.has(name);

/** Every commit a text makes that is held to its step, each with what the text put into it: what was added since the last one, and what it takes in itself. */
export function commitsIn(run: CommandsRun): readonly Commit[] {
  const commits: Commit[] = [];
  let added: readonly Staging[] = [];
  for (const git of gitCommandsIn(run)) {
    if (git.name === "add" || git.name === "stage") added = [...added, { where: git.where, takes: git.arguments }];
    else if (git.name === HELD_TO_ITS_STEP) {
      commits.push({ git, stages: [...added, ...ownStages(git)] });
      added = [];
    }
  }
  return commits;
}
