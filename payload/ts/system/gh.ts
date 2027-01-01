// gh, the code host's command line tool, by a closed list of commands. gh runs git itself when it stands in a repository, under
// settings an agent can write, so it is started in a folder of bionic's own that lies in none, and what it would have read from
// the repository goes to it as arguments.
import { lstat, mkdir, realpath } from "node:fs";
import { dirname, join } from "node:path";
import { promisify } from "node:util";
import type { RawText } from "../core/calls.ts";
import type { OwnedPath } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { codeOf } from "../kit/fs.ts";
import { type Deadline, type GhProgram, type NotRun, start } from "./start.ts";

/** The host a token of the project's account is for. gh is asked for one of this host, and sends it to no other. */
export const CODE_HOST = "github.com";

export interface Repository {
  readonly host: string;
  readonly owner: string;
  readonly name: string;
}

/** The repository an address of git's names, in any of its forms, or null where it names none, as the path of a folder does. */
export function repositoryAt(address: string): Repository | null {
  const [, byForm, byColon, owner, name] = /^(?:(?:https?|ssh|git):\/\/(?:[^/@\s]*@)?([\w.-]+)(?::\d+)?\/|(?:[\w.-]+@)?([\w.-]+):)\/?([\w.-]+)\/([\w.-]+?)(?:\.git)?\/?$/.exec(address) ?? [];
  const host = byForm ?? byColon;
  return host === undefined || owner === undefined || name === undefined ? null : { host: host.toLowerCase(), owner, name };
}

// ---- the closed list

const LISTED = Symbol("a command of the list");
/** A command of the list, for one repository. Only this file can make one. */
export interface GhCommand<Gives> {
  readonly [LISTED]: true;
  readonly repository: Repository;
  readonly words: readonly string[];
  /** What gh printed, as a value, or nothing where it is not what the command prints. */
  readonly reads: (out: string) => Gives | undefined;
}
/** The repository goes in last, so that no command can be listed without it. */
function command<Gives>({ host, owner, name }: Repository, words: readonly string[], reads: (out: string) => Gives | undefined): GhCommand<Gives> {
  return { [LISTED]: true, repository: { host, owner, name }, words: [...words, "--repo", `${host}/${owner}/${name}`], reads };
}

export interface PullRequest {
  readonly number: number;
  readonly url: string;
}
export interface PullRequestState {
  readonly state: "open" | "closed" | "merged";
  /** The host merges no draft. */
  readonly draft: boolean;
  /** The commit at its head, and the one its merge made. */
  readonly head: string;
  readonly mergeCommit: string | null;
}

export const COMMANDS = {
  /** The open pull request that carries one branch to another, or null where there is none. */
  findPullRequest: (repository: Repository, { head, base }: { readonly head: string; readonly base: string }) =>
    command(repository, ["pr", "list", "--head", head, "--base", base, "--state", "open", "--limit", "1", "--json", "url"], (out): PullRequest | null | undefined => {
      const list = parsed(out);
      if (!Array.isArray(list)) return undefined;
      const [first]: readonly unknown[] = list;
      return first === undefined ? null : pullRequestAt(member(first, "url"));
    }),

  openPullRequest: (repository: Repository, { head, base, title, body, draft }: { readonly head: string; readonly base: string; readonly title: string; readonly body: string; readonly draft: boolean }) =>
    command(repository, ["pr", "create", "--head", head, "--base", base, "--title", title, "--body", body, ...(draft ? ["--draft"] : [])], (out) =>
      pullRequestAt(out.split("\n").findLast((line) => /^https?:\/\//.test(line)))),

  /** One recorded pull request. It is asked by its number, since another may have carried the same branch since. */
  readPullRequest: (repository: Repository, { number }: { readonly number: number }) =>
    command(repository, ["pr", "view", String(number), "--json", "state,isDraft,headRefOid,mergeCommit"], (out): PullRequestState | undefined => {
      const said = parsed(out);
      const [state, draft, head, merge] = [STATES.get(member(said, "state")), member(said, "isDraft"), member(said, "headRefOid"), member(said, "mergeCommit")];
      const mergeCommit = merge === null ? null : member(merge, "oid");
      return state === undefined || typeof draft !== "boolean" || typeof head !== "string" || (mergeCommit !== null && typeof mergeCommit !== "string") ? undefined : { state, draft, head, mergeCommit };
    }),
} as const;

const STATES: ReadonlyMap<unknown, PullRequestState["state"]> = new Map([["OPEN", "open"], ["CLOSED", "closed"], ["MERGED", "merged"]]);

function pullRequestAt(url: unknown): PullRequest | undefined {
  const number = typeof url === "string" ? /^https?:\/\/\S+\/pull\/(\d+)$/.exec(url)?.[1] : undefined;
  return typeof url !== "string" || number === undefined ? undefined : { number: Number(number), url };
}
function parsed(text: string): unknown {
  try {
    return JSON.parse(text) as unknown;
  } catch {
    return undefined;
  }
}
const member = (of: unknown, name: string): unknown => (typeof of === "object" && of !== null ? Object.entries(of).find(([key]) => key === name)?.[1] : undefined);

// ---- starting one

/** What the adapter and the project's configuration say of gh. */
export interface Gh {
  readonly program: string;
  /** An empty folder of the home store. */
  readonly folder: OwnedPath;
  /** The account of the host the project names, which alone may reach it; null where it names none, and gh goes as whoever is signed in. */
  readonly account: string | null;
}

export type NotAnswered =
  | NotRun
  /** Nothing was started: this folder, or one above it, holds a git directory. */
  | { readonly why: "in-a-repository"; readonly folder: string }
  | { readonly why: "folder-unread"; readonly folder: string; readonly code: string }
  | { readonly why: "refused"; readonly code: number; readonly said: string }
  /** It ended well, and what it printed is not what the command prints. */
  | { readonly why: "not-understood"; readonly said: string }
  /** The project names an account, and nothing was started in its name: gh has no token for it, or its token is for no such host. */
  | { readonly why: "no-token"; readonly account: string; readonly said: string }
  | { readonly why: "not-the-accounts-host"; readonly account: string; readonly host: string };

export async function askHost<Gives>(gh: Gh, { repository, words, reads }: GhCommand<Gives>, deadline: Deadline): Promise<Result<Gives, NotAnswered>> {
  if (gh.account !== null && repository.host !== CODE_HOST) return failed({ why: "not-the-accounts-host", account: gh.account, host: repository.host });
  const token = await accountToken(gh, deadline);
  if (!token.ok) return token;
  const said = await run(gh, token.value === null ? "environment" : { only: token.value.raw }, words, deadline);
  if (!said.ok) return said;
  const value = reads(said.value);
  return value === undefined ? failed({ why: "not-understood", said: said.value }) : succeeded(value);
}

/**
 * What a push to this address needs so that it goes as the project's account: that account's token, or null where the project names
 * none. A token steers only a push to an https address of the host, so for any other address there is none to give.
 */
export async function tokenForPush(gh: Gh, address: string, deadline: Deadline): Promise<Result<RawText | null, NotAnswered>> {
  const host = repositoryAt(address)?.host;
  if (gh.account !== null && !(address.startsWith("https://") && host === CODE_HOST)) return failed({ why: "not-the-accounts-host", account: gh.account, host: host ?? "" });
  return accountToken(gh, deadline);
}

/** The token gh keeps for the project's account. Those of the environment are left out, or gh would answer with one of them. */
async function accountToken(gh: Gh, deadline: Deadline): Promise<Result<RawText | null, NotAnswered>> {
  const { account } = gh;
  if (account === null) return succeeded(null);
  const said = await run(gh, { only: null }, ["auth", "token", "--hostname", CODE_HOST, "--user", account], deadline);
  if (!said.ok) return said.error.why === "refused" ? failed({ why: "no-token", account, said: said.error.said }) : said;
  const raw = said.value.trim();
  return raw === "" ? failed({ why: "no-token", account, said: "" }) : succeeded({ raw });
}

/** The one start of gh. */
async function run(gh: Gh, tokens: GhProgram["tokens"], words: readonly string[], deadline: Deadline): Promise<Result<string, NotAnswered>> {
  const folder = await outsideRepositories(gh.folder);
  if (!folder.ok) return folder;
  const ran = await start({ gh: gh.program, tokens }, words, { folder: folder.value, deadline });
  if (!ran.ok) return ran;
  const { code, out, err } = ran.value;
  return code === 0 ? succeeded(out.toString()) : failed({ why: "refused", code, said: err.trim() });
}

/** The folder, made where it is not there, once it is known to lie in no repository. */
async function outsideRepositories({ owner, names }: OwnedPath): Promise<Result<string, NotAnswered>> {
  let folder = join(owner.path, ...names);
  try {
    await promisify(mkdir)(folder, { recursive: true, mode: 0o700 });
    const real = await promisify(realpath)(folder);
    for (folder = real; ; folder = dirname(folder)) {
      if (await holdsGit(folder)) return failed({ why: "in-a-repository", folder });
      if (folder === dirname(folder)) return succeeded(real);
    }
  } catch (error) {
    return failed({ why: "folder-unread", folder, code: String(codeOf(error)) });
  }
}

/** Whether git, standing here, would take this folder for a repository's: by its git directory, or as one itself, which needs no `.git`. */
async function holdsGit(folder: string): Promise<boolean> {
  if (await stands(join(folder, ".git"))) return true;
  return (await stands(join(folder, "HEAD"))) && (await stands(join(folder, "objects"))) && (await stands(join(folder, "refs")));
}
async function stands(path: string): Promise<boolean> {
  try {
    await promisify(lstat)(path);
    return true;
  } catch (error) {
    if (codeOf(error) === "ENOENT") return false;
    throw error;
  }
}
