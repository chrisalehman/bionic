// What no grant covers, wherever it is done: what leaves this machine, credentials, what runs for others, and what costs money.
import { isRooted, isUnder } from "../../core/text/paths.ts";
import { gitCommandsIn, pushOf } from "../shell-command/git-commands.ts";
import type { CommandsRun, FileAccess, RunCommand } from "../shell-command/types.ts";
import { doer } from "../shell-command/where.ts";
import { programOf, typed } from "./hidden-actions.ts";
import { hostChange, hostWords, INFRASTRUCTURE, registryCommand } from "./host-changes.ts";
import { pushesSubtree } from "./pushes.ts";

export type ReservedCategory = "leaves-the-machine" | "credentials" | "production-infrastructure" | "billing";

// ---- credentials

/** Where a common program keeps a secret, under a person's home or in a project. A `/` at the end is a folder, with all that is in it. */
const STORES = [
  ...[".ssh/", ".aws/", ".config/gh/", ".gnupg/", ".config/gcloud/", ".azure/"],
  ...[".kube/config", ".docker/config.json", ".cargo/credentials.toml"],
  ...[".netrc", ".npmrc", ".pypirc", ".git-credentials"],
  ...[".env", ".env.*"],
];
const IS_STORE = new RegExp(`(?:^|/)(?:${STORES.map((store) => `${store.replace(/\/$/, "").replaceAll(".", "\\.").replaceAll("*", "[^/]*")}${store.endsWith("/") ? "(?:/|$)" : "$"}`).join("|")})`, "i");
/** Whether a word has the form of such a place. One that an option is given stands after its `=`. */
const namesStore = (word: string): boolean => IS_STORE.test(word.replace(/^-[^=]*=/, "").replace(/(?<=[^/])\/+$/, ""));

/**
 * Whether a folder that is read with all under it may hold such a place of the person's. Where their home is not known, it may. One that
 * goes up is judged by where it really lies: where that was not found a folder on the way is missing, and nothing of it is read.
 */
const mayHoldStore = (path: string, home: string | null): boolean =>
  home === null || !isRooted(path) || STORES.some((store) => path === `${home}/${store.replace(/\/$/, "")}` || isUnder(path, `${home}/${store}`));

/** A file that is touched, as it was named and where it really lies. */
export interface TouchedFile extends FileAccess {
  /** Null where nobody could say. */
  readonly lies: string | null;
}
const touchesStore = (touched: readonly TouchedFile[], home: string | null): boolean => touched.some(({ access, path, whole, lies }) =>
  [path, lies ?? path].some((one) => namesStore(one) || (access === "read" && whole && mayHoldStore(one, home))));

// ---- what a command does elsewhere

/** What of the code host is asked for over the network, so that even a look at it leaves this machine. */
const ASKS_THE_HOST: ReadonlySet<string> = new Set(["pr", "issue", "release", "repo", "api"]);
const SIGNS_IN: ReadonlySet<string> = new Set(["login", "logout", "adduser", "token", "signin"]);
const BILLS: ReadonlySet<string> = new Set(["billing", "ce", "budgets", "consumption"]);

function categoryOf(one: RunCommand): ReservedCategory | null {
  const { command } = one;
  const [git] = gitCommandsIn({ commands: [one], unread: [] });
  if (git !== undefined && (pushOf(git) !== null || pushesSubtree(git))) return "leaves-the-machine";
  const given = [
    ...command.assignments.map(({ value }) => value), ...command.prefixes.flatMap(({ program, arguments: words }) => [program, ...words]),
    ...(command.program === null ? [] : [command.program]), ...command.arguments,
  ];
  if (given.some((word) => namesStore(typed(word)))) return "credentials";
  const { name: program, words } = programOf(command);
  if (program === "security") return "credentials";
  if (program === "gh") {
    const told = hostWords(words).command;
    if (told === "auth") return "credentials";
    return ASKS_THE_HOST.has(told) || hostChange(program, words, doer(command).words) !== null ? "leaves-the-machine" : null;
  }
  if (INFRASTRUCTURE.some((each) => each === program)) return words.some((word) => BILLS.has(word.toLowerCase())) ? "billing" : "production-infrastructure";
  const registry = registryCommand(program, words);
  if (registry === null) return null;
  if (SIGNS_IN.has(registry.command)) return "credentials";
  return registry.change === null ? null : "leaves-the-machine";
}

/** What an action does that no grant covers. Null where it does nothing of the kind. The command is null for an action that is none. */
export function reservedIn(command: CommandsRun | null, touched: readonly TouchedFile[], home: string | null): ReservedCategory | null {
  return command?.commands.map(categoryOf).find((category) => category !== null) ?? (touchesStore(touched, home) ? "credentials" : null);
}
