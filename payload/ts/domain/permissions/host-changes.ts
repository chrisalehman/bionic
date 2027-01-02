// What the programs of a code host and of the package registries would change there, told by their words. Only what is known to read
// goes free: a command of theirs that nobody listed is taken for a change.
import type { Held } from "../../core/command-words.ts";
import { has, isListed, type Options, optionsAt, textOf, toldApart, valuesOf, written } from "../shell-command/options.ts";
import { inQuotes } from "../shell-command/state.ts";
import type { Argument } from "../shell-command/types.ts";

/** What such a command changes. The first four the host's own program alone does; the last stands for whatever has no name of its own. */
export type HostChange = "pull-request" | "issue" | "merge" | "merge-by-request" | "rewrite-or-delete" | "publish" | "change-protection" | "change-code-host";

/** The programs that act on machines and services elsewhere. */
export const INFRASTRUCTURE = ["terraform", "kubectl", "vercel", "aws", "gcloud", "az"] as const;
/** The programs that reach the world outside. The words of the last two kinds are not read here: they are only looked for where a text cannot be read. */
export const OUTWARD_PROGRAMS: ReadonlySet<string> = new Set([
  ...["gh"],
  ...["npm", "pnpm", "yarn", "cargo", "gem", "twine"],
  ...INFRASTRUCTURE,
  ...["security"],
]);

// ---- the code host's own program

/** What only reads by the program's release 2.97.0, whatever it is told. */
const ONLY_READS: ReadonlySet<string> = new Set(["", "attestation", "auth", "browse", "co", "completion", "help", "licenses", "search", "status"]);
/** The other commands, each with what it is told where it only reads. */
const READS: ReadonlyMap<string, readonly string[]> = new Map([
  ["agent-task", ["list", "view"]],
  ["alias", ["list"]],
  ["cache", ["list"]],
  ["codespace", ["list", "logs", "view"]],
  ["config", ["get", "list"]],
  ["discussion", ["list", "view"]],
  ["extension", ["browse", "list", "search"]],
  ["gist", ["clone", "list", "view"]],
  ["gpg-key", ["list"]],
  ["issue", ["list", "status", "view"]],
  ["label", ["list"]],
  ["org", ["list"]],
  ["pr", ["checkout", "checks", "diff", "list", "status", "view"]],
  ["project", ["field-list", "item-list", "list", "view"]],
  ["release", ["download", "list", "verify", "verify-asset", "view"]],
  ["repo", ["clone", "list", "read-dir", "read-file", "set-default", "view"]],
  ["ruleset", ["check", "list", "view"]],
  ["run", ["download", "list", "view", "watch"]],
  ["secret", ["list"]],
  ["skill", ["list", "preview", "search"]],
  ["ssh-key", ["list"]],
  ["variable", ["get", "list"]],
  ["workflow", ["list", "view"]],
]);
/** These read where the word after them says so. */
const READS_BY_THIRD: ReadonlySet<string> = new Set(["repo:autolink", "repo:deploy-key", "repo:gitignore", "repo:license"]);
/** What a pull request and an issue bear that leaves them as they were for everybody to see, and can be taken back. */
const OF_THE_ORCHESTRATOR: ReadonlySet<string> = new Set([
  ...["create", "new", "edit", "ready", "comment"],
  ...["close", "reopen", "lock", "unlock", "pin", "unpin"],
  ...["transfer", "develop"],
]);
const PUBLISHES: ReadonlySet<string> = new Set(["create", "new", "edit", "upload"]);
/** What of a repository decides who reaches it, and the commands that are of nothing else. */
const PROTECTS_A_REPOSITORY: ReadonlySet<string> = new Set(["edit", "rename", "archive", "unarchive", "deploy-key", "autolink"]);
const PROTECTS: ReadonlySet<string> = new Set(["secret", "variable", "ssh-key", "gpg-key"]);

/** The words after the program's name. */
interface HostWords {
  readonly command: string;
  /** What it is told to do. */
  readonly told: string;
  readonly rest: readonly string[];
}
/**
 * The options a free request is known to have, by the program's release 2.97.0. A short one may stand behind others in one word, and one
 * that takes a value takes the rest of that word, or else the next one.
 */
const REQUEST: Options = {
  takes: "-X -x --method -F -f --field --raw-field --input -H --header -q --jq -t --template -p --preview --cache --hostname -R --repo",
  alone: "-i --include --paginate --slurp --silent --verbose --allow-escape-sequences --help",
};
/** What may stand before the command, and before what it is told: the options of a request, which the program takes there too, and `-r` for the repository. */
const BEFORE_IT_IS_TOLD: Options = { ...REQUEST, takes: `-r ${REQUEST.takes}` };
const METHOD = "-X -x --method";
const SENDS = "-F -f --field --raw-field --input";

/** An option before the command, or before what it is told, is stepped over with the value it takes. */
export function hostWords(words: readonly string[]): HostWords {
  const given = words.map(written);
  const past = (from: number): number => {
    let at = from;
    while (words[at]?.startsWith("-") === true) at += optionsAt(given, at, BEFORE_IT_IS_TOLD)?.words ?? 1;
    return at;
  };
  const first = past(0);
  const second = past(first + 1);
  return { command: (words[first] ?? "").toLowerCase(), told: (words[second] ?? "").toLowerCase(), rest: words.slice(second + 1) };
}

// ---- a free request to the host

/** What the shell parts into words, where no quotes hold it together. */
const PARTED: ReadonlySet<Held["by"]> = new Set(["$", "${", "$(", "`"]);
const isParted = ({ by, holds }: Held): boolean => PARTED.has(by) || holds.some(isParted);
/** What comes to several words even in quotes: the arguments, each of an array, the names that begin alike. */
const SEVERAL = /\$@|\[@\]|\$\{[@!]/;

/**
 * Whether a word may be an option that nobody can read, or bring one with it. Without one given it was added by a program in front,
 * and one that holds nothing of the shell's is filled in by such a program or was never closed. The value of an option is no option,
 * where it stays one word.
 */
function mayBeAnOption(one: Argument | undefined, isValue: boolean): boolean {
  if (one === undefined) return true;
  if (one.is === "given") return false;
  const { holds, read, text } = one.word;
  if (holds.length === 0 || (holds.some(isParted) && (!inQuotes(one.word) || SEVERAL.test(text)))) return true;
  return !isValue && read.places[0] === holds[0]?.from;
}

/** A free request to the host. */
interface FreeRequest {
  /** Each method it is given reads, it sends nothing, and nothing in it is an option that nobody knows or can read. */
  readonly reads: boolean;
  /** A method it is given deletes. */
  readonly deletes: boolean;
}
/** What the words of a free request ask for. */
function requestOf(words: readonly string[], given: readonly Argument[]): FreeRequest {
  // A word the shell fills in is read with its quotes off, so that the option it opens on is still one.
  const read = words.map((word, at) => {
    const one = given[at];
    return written(one?.is === "unread" ? one.word.read.text : word);
  });
  const told = toldApart(read, REQUEST);
  const values: ReadonlySet<Argument | null> = new Set(told.options.map(({ value }) => value));
  const methods = valuesOf(told, METHOD).map(textOf);
  const mayHide = read.some((one, at) => mayBeAnOption(given[at], values.has(one)));
  return {
    reads: !mayHide && told.unknown.length === 0 && !has(told, SENDS) && methods.every((method) => /^(?:get|head)?$/i.test(method)),
    deletes: methods.some((method) => /^=?delete$/i.test(method)),
  };
}

/** A request that merges, or has the host merge as soon as it may. */
function asksForMerge(word: string): boolean {
  const pulls = word.search(/\/pulls\//i);
  return (pulls >= 0 && /\/merge/i.test(word.slice(pulls + "/pulls/".length))) || /mergePullRequest|enablePullRequestAutoMerge/i.test(word);
}

function codeHostChange(words: readonly string[], given: readonly Argument[]): HostChange | null {
  const { command, told, rest } = hostWords(words);
  const named = `${command}:${told}`;
  if (ONLY_READS.has(command) || READS.get(command)?.includes(told) === true) return null;
  const request = command === "api" ? requestOf(words, given) : null;
  // A request that deletes is no merge, whatever else its words say.
  if (request?.deletes === true) return "rewrite-or-delete";
  if (request?.reads === true) return null;
  if (READS_BY_THIRD.has(named) && /^(?:list|view)$/i.test(rest[0] ?? "")) return null;
  if (command === "api" && words.some(asksForMerge)) return "merge-by-request";
  if (command === "pr" || command === "issue") {
    if (named === "pr:merge") return words.includes("--disable-auto") ? "pull-request" : "merge";
    if (named === "issue:delete" || (named === "pr:close" && words.some((word) => /^--?d/.test(word)))) return "rewrite-or-delete";
    return OF_THE_ORCHESTRATOR.has(told) ? (command === "pr" ? "pull-request" : "issue") : "change-code-host";
  }
  if (/^delete|-delete$/.test(told) || words.includes("delete") || (command === "api" && words.some((word) => word.includes("DELETE")))) return "rewrite-or-delete";
  if (command === "release" && PUBLISHES.has(told)) return "publish";
  if ((command === "repo" && PROTECTS_A_REPOSITORY.has(told)) || PROTECTS.has(command)) return "change-protection";
  return "change-code-host";
}

// ---- the package registries

/** What writes nothing to a registry, for the three programs with a closed set of commands. Of these each other word asks. */
const PASSES: Readonly<Record<string, ReadonlySet<string>>> = {
  npm: new Set([
    ...["install", "i", "in", "it", "add", "ci", "ic", "cit", "clean-install", "install-ci-test", "clean-install-test", "install-test", "install-scripts", "approve-scripts", "deny-scripts"],
    ...["update", "up", "upgrade", "u", "dedupe", "ddp", "prune", "rebuild", "rb", "link", "ln"],
    ...["run", "run-script", "exec", "x", "start", "stop", "restart", "test", "tst", "t", "create", "c", "init"],
    ...["ls", "list", "la", "ll", "outdated", "explain", "why", "explore", "find-dupes", "fund", "query", "sbom", "audit", "doctor", "diff", "pack"],
    ...["view", "v", "info", "show", "s", "se", "find", "search", "issues", "bugs", "docs", "home", "repo", "stars", "ping", "whoami"],
    ...["config", "get", "set", "cache", "completion", "edit", "help", "help-search", "pkg", "prefix", "root", "version", "shrinkwrap"],
  ]),
  gem: new Set([
    ...["install", "i", "uninstall", "update", "up", "lock", "pristine", "cleanup", "fetch", "unpack", "build", "rebuild", "cert"],
    ...["list", "query", "search", "info", "specification", "contents", "dependency", "which", "outdated", "stale", "check"],
    ...["env", "environment", "exec", "help", "open", "rdoc", "server", "mirror", "sources", "signout", "generate_index"],
  ]),
  twine: new Set(["check"]),
};
/** These two take a command that is cut short, as `pub` is. */
const CUT_SHORT: ReadonlySet<string> = new Set(["npm", "gem"]);
/** How npm takes a package out of the project, which no registry learns of. */
const TAKES_OUT = /^(?:uninstall|unlink|un|remove|rm|r)$/;
const WRITES_OF_NPM = [
  ...["publish", "stage", "unpublish", "deprecate", "undeprecate"],
  ...["dist-tag", "dist-tags", "tag"],
  ...["owner", "author", "access", "team", "org", "ogr", "hook"],
  ...["star", "unstar"],
  ...["profile", "token", "trust", "login", "logout", "adduser", "add-user"],
];
/** What writes. A project's script may have any other name for the three programs that run it by its name alone. */
const WRITES: ReadonlyMap<string, readonly string[]> = new Map([
  ...["npm", "pnpm", "yarn"].map((program) => [program, WRITES_OF_NPM] as const),
  ["gem", ["push", "yank", "signin", ...WRITES_OF_NPM]],
  ["twine", ["upload", "register", ...WRITES_OF_NPM]],
  ["cargo", ["publish", "yank", "owner"]],
]);
/** The forms of a writing command that only read. Nothing after a command is the form with the empty name. */
const WRITES_THAT_READ = [
  "access:list access:get access:ls-packages access:ls-collaborators owner:ls owner:list team:ls org:ls",
  "dist-tag: dist-tag:ls dist-tag:list tag:ls tag:list stage:list stage:view stage:download",
  "profile:get trust:list hook:ls token:list",
].join(" ");
/** These take the name of a project's script for a command. */
const RUN_SCRIPTS: ReadonlySet<string> = new Set(["npm", "pnpm", "yarn"]);
const BEFORE_THE_COMMAND = "yarn:npm yarn:workspaces yarn:foreach pnpm:recursive pnpm:multi pnpm:m";
const TAKES_A_WORD = "--prefix -c --cwd --dir --workspace -w --filter --manifest-path -z --config --registry";
/** An option that takes no word for npm, and for the others may have taken the command. */
const ALONE = "-g -d -s -e -o -f -q --global --save-dev --force";
const KINDS: readonly (readonly [HostChange, readonly string[]])[] = [
  ["publish", ["publish", "stage", "push", "upload", "register"]],
  ["change-protection", ["access", "owner", "author", "team", "org", "ogr", "hook", "profile", "token", "trust"]],
  ["rewrite-or-delete", ["unpublish", "yank"]],
];

interface RegistryCommand {
  readonly command: string;
  /** What it would change at the registry. Null where it changes nothing there. */
  readonly change: HostChange | null;
}
/** The command a registry's program is given. Null where the program is none, or is given no command. */
export function registryCommand(program: string, typed: readonly string[]): RegistryCommand | null {
  if (!WRITES.has(program)) return null;
  const words = typed.map((word) => word.toLowerCase());
  const [writes = [], passes] = [WRITES.get(program), PASSES[program]];
  const bare = (word: string): string => word.replaceAll("-", "");
  const isWrite = (word: string): boolean => writes.includes(word) || (CUT_SHORT.has(program) && word !== "" && writes.some((one) => bare(one).startsWith(bare(word))));
  const passing = (word: string): boolean => passes?.has(word) === true || (program === "npm" && TAKES_OUT.test(word));
  let [command, told, mayBeTaken] = ["", "", false];
  for (let at = 0; at < words.length; at++) {
    const [word = "", next] = [words[at], words[at + 1]];
    if (isListed(TAKES_A_WORD, word)) at += next === undefined || writes.includes(next) ? 0 : 1;
    else if (/^-[^]*=|^\+/.test(word)) continue;
    else if (isListed(ALONE, word)) mayBeTaken ||= program !== "npm" && command === "";
    else if (word.startsWith("-")) mayBeTaken ||= command === "";
    else if (program === "yarn" && word === "workspace") at += 1;
    else if (isListed(BEFORE_THE_COMMAND, `${program}:${word}`)) continue;
    else if (command === "" || (mayBeTaken && !isWrite(command) && (isWrite(word) || (!passing(command) && passing(word))))) [command, told] = [word, ""];
    else if (told === "") told = word;
  }
  if (command === "") return null;
  const goesFree = (!(mayBeTaken && isWrite(command)) && (passes === undefined ? !writes.includes(command) : passing(command)))
    || (RUN_SCRIPTS.has(program) && isListed(WRITES_THAT_READ, `${command}:${told}`));
  return { command, change: goesFree ? null : KINDS.find(([, listed]) => listed.includes(command))?.[0] ?? "change-code-host" };
}

/** What a program would change at a code host or a registry, told by its words and by what each was given as. Null where it only reads there, or is none of theirs. */
export function hostChange(program: string, words: readonly string[], given: readonly Argument[]): HostChange | null {
  if (program === "gh") return codeHostChange(words, given);
  return registryCommand(program, words)?.change ?? null;
}
