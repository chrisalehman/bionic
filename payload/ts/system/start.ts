// The one function that starts a process: a program of a closed list, by a list of arguments, in a named folder and under the
// deadline of the call it is for. A process of bionic's stands outside any guard round the agent's shell, so it is never a command
// of the project: no name of a program comes from its files, from a tool call or from a kept file, and no program that lies in the
// project or in one of its worktrees is started, wherever the path leads.
import { spawn } from "node:child_process";
import { accessSync, constants, stat, statSync } from "node:fs";
import { dirname, isAbsolute, join } from "node:path";
import { promisify } from "node:util";
import type { RawText } from "../core/calls.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { childEnvironment, readEnvironment } from "./environment.ts";
import { codeOf, gitFolderAt, gitFolderOver, holds, resolved, type Unread } from "./paths.ts";

/** gh from where the adapter says it is, so that a test hands in another. */
export interface GhProgram {
  readonly gh: string;
  /** The tokens of the environment, or this one and no other, or none. */
  readonly tokens: "environment" | { readonly only: string | null };
}
/** The host a token of the project's account is for, and the only one it is sent to. */
export const CODE_HOST = "github.com";

/** The closed list. `ps` is the system's list of processes, and `memory_pressure` says how much memory a Mac has to give. */
export type Program = "git" | "ps" | "memory_pressure" | GhProgram;

/** A program that runs. */
export interface Child {
  readonly hasEnded: () => boolean;
  readonly ended: Promise<void>;
  /** By the handle of its start, whose process no other can pass for: an id is given out again only once the end has been taken note of. */
  readonly kill: (signal: "SIGTERM" | "SIGKILL") => void;
}

/** The moment a call must be answered by, which ends whatever program was started for it. */
export interface Deadline {
  readonly passed: Promise<void>;
  readonly isPast: () => boolean;
  /** Settles only once the deadline has passed: whether the program has ended, of itself or because it was made to. */
  readonly holds: (child: Child) => Promise<boolean>;
}

/** What it printed may hold a secret, so it is raw until a reader has made values of it. A byte that is no text comes as U+FFFD. */
export interface Ran {
  readonly code: number;
  readonly out: RawText;
  readonly err: RawText;
}
export type NotRun =
  /** What is found under the program's name lies in the project, so an agent could have written it. */
  | { readonly why: "in-the-project"; readonly place: string }
  /** Nothing was started: what stands at this place keeps it from being told whether the program lies in the project. */
  | { readonly why: "project-unread"; readonly place: string; readonly code: string }
  | { readonly why: "no-program" | "no-folder" }
  | { readonly why: "not-started"; readonly code: string }
  /** Ended by a signal that is not bionic's. */
  | { readonly why: "killed"; readonly signal: string }
  | { readonly why: "deadline"; readonly ended: boolean };
/** It ran, and what it gave is no answer. */
export type NoAnswer =
  | { readonly why: "refused"; readonly code: number; readonly said: RawText }
  /** It ended well, and this is not what it prints. */
  | { readonly why: "not-understood"; readonly said: RawText };

/** That git may reach another repository for this one start, and the token of the code host it goes by. Without one the person's own sign-in answers. */
export interface Sends {
  readonly token: RawText | null;
}
/** What a program is started with beside its words. `sends` is git's alone, and every start of git without it reaches no other repository. */
interface How {
  readonly folder: string;
  readonly deadline: Deadline;
  readonly sends?: Sends | null;
}

export async function start(program: Program, words: readonly string[], how: How): Promise<Result<Ran, NotRun>> {
  const { folder, deadline, sends = null } = how;
  if (deadline.isPast()) return failed({ why: "deadline", ended: true });
  const { at, env } = prepared(program, sends);
  const found = outsideProject(at, env, folder);
  if (!found.ok) return found;
  let child: ReturnType<typeof begin>;
  try {
    child = begin(at, found.value, words, folder);
  } catch (error) {
    return failed({ why: "not-started", code: String(codeOf(error)) });
  }
  const { pid, stdout, stderr } = child;
  const out: Buffer[] = [];
  const err: Buffer[] = [];
  stdout.on("data", (bytes: Buffer) => { out.push(bytes); });
  stderr.on("data", (bytes: Buffer) => { err.push(bytes); });
  let hasEnded = false;
  const ended = new Promise<void>((resolve) => child.on("exit", () => { hasEnded = true; resolve(); }));
  // Its streams close after its end, when all it wrote has been read.
  const done = new Promise<Result<Ran, NotRun>>((resolve) => {
    // One that runs gives this too, where a signal could not be sent.
    child.on("error", (error) => { if (pid === undefined) void whyNot(error, folder).then((why) => resolve(failed(why))); });
    child.on("close", (code, signal) => {
      // After the deadline its end may be bionic's own doing, so it is no answer.
      if (pid === undefined || deadline.isPast()) return;
      resolve(code === null ? failed({ why: "killed", signal: String(signal) }) : succeeded({ code, out: textOf(out), err: textOf(err) }));
    });
  });
  if (pid === undefined) return done;

  const late = deadline.holds({ hasEnded: () => hasEnded, ended, kill: (signal) => { child.kill(signal); } }).then((gone): Result<Ran, NotRun> => {
    // What it started itself may still hold the other ends, and nobody waits for that, nor for one that no signal ended.
    stdout.destroy();
    stderr.destroy();
    child.unref();
    return failed({ why: "deadline", ended: gone });
  });
  return Promise.race([done, late]);
}

/** It is started by its whole path and told the name it was asked for by, since a program of many names goes by that. */
const begin = (argv0: string, { file, env }: Found, words: readonly string[], cwd: string) => spawn(file, words, { argv0, cwd, env, stdio: ["ignore", "pipe", "pipe"] });
const textOf = (bytes: readonly Buffer[]): RawText => ({ raw: Buffer.concat(bytes).toString() });

/**
 * git reaches no other repository, but by a push. It would fetch an object it lacks by itself, from where the repository's own settings say and by the
 * programs they name, and no command of the list needs that. So it is told to fetch nothing unasked, which git knows from 2.45 on, and
 * by no transport, which every git knows. No setting of a repository takes either back.
 */
const NO_FETCH = { GIT_NO_LAZY_FETCH: "1", GIT_ALLOW_PROTOCOL: "" } as const;

/** The transports git itself allows unless it is told otherwise. None of them runs a command that an address names. */
const TRANSPORTS = "file:git:http:https:ssh";
/**
 * What a push is started with. Nobody is at its terminal. The token is a header for the one host it is of, and stands in the environment
 * alone: the words of a command can be read by every program, and a helper that printed it would be one more program to start. With a token
 * the list of helpers is emptied, or one of the person's own would answer for another account. No option the settings name goes along.
 */
function sending({ token }: Sends): Readonly<Record<string, string>> {
  const settings: readonly (readonly [string, string])[] = [["push.pushOption", ""], ...(token === null ? [] : [
    ["credential.helper", ""], [`http.https://${CODE_HOST}/.extraHeader`, `AUTHORIZATION: basic ${Buffer.from(`x-access-token:${token.raw}`).toString("base64")}`],
  ] as const)];
  const given = Object.fromEntries(settings.flatMap(([name, value], i) => [[`GIT_CONFIG_KEY_${i}`, name], [`GIT_CONFIG_VALUE_${i}`, value]]));
  return { ...given, GIT_CONFIG_COUNT: `${settings.length}`, GIT_NO_LAZY_FETCH: "1", GIT_ALLOW_PROTOCOL: TRANSPORTS, GIT_TERMINAL_PROMPT: "0" };
}

/** A program of the system's own speaks as it always does, whatever language and time zone the principal set. */
const ofTheSystem = (): Readonly<Record<string, string>> => ({ ...childEnvironment("system"), LC_ALL: "C", TZ: "UTC0" });

/** Where the program is, and the whole environment it gets. */
function prepared(program: Program, sends: Sends | null): { readonly at: string; readonly env: Readonly<Record<string, string>> } {
  if (program === "ps") return { at: "/bin/ps", env: ofTheSystem() };
  if (program === "memory_pressure") return { at: "/usr/bin/memory_pressure", env: ofTheSystem() };
  if (program === "git") return { at: "git", env: { ...childEnvironment("git"), ...(sends === null ? NO_FETCH : sending(sends)) } };
  const { GH_TOKEN, GITHUB_TOKEN, ...others } = childEnvironment("gh");
  const given = { ...(GH_TOKEN === undefined ? {} : { GH_TOKEN }), ...(GITHUB_TOKEN === undefined ? {} : { GITHUB_TOKEN }) };
  const only = program.tokens === "environment" ? given : program.tokens.only === null ? {} : { GH_TOKEN: program.tokens.only };
  // It may ask nothing: there is nobody at its terminal.
  return { at: program.gh, env: { ...others, ...only, GH_PROMPT_DISABLED: "1" } };
}

// ---- where a program may lie

interface Found {
  readonly file: string;
  /** Its path holds no place of the project, for a program looks there for those it starts itself. */
  readonly env: Readonly<Record<string, string>>;
}

/**
 * The file a program is, every link followed, or the refusal that names it where it lies in the project. A place on the path that is
 * no whole path is passed over: it would be looked for in the folder a program stands in.
 */
function outsideProject(at: string, env: Readonly<Record<string, string>>, folder: string): Result<Found, NotRun> {
  const unread = ({ path, code }: Unread): Result<never, NotRun> => failed({ why: "project-unread", place: path, code });
  const asked = projectOf(folder);
  if (!asked.ok) return unread(asked.error);
  const isProjects = asked.value;
  const places = (env["PATH"] ?? "").split(":").filter((place) => isAbsolute(place));
  const file = isAbsolute(at) ? realOf(at) : places.map((place) => realOf(join(place, at))).find((one) => one !== null && canRun(one)) ?? null;
  if (file === null) return failed({ why: "no-program" });
  const inside = isProjects(dirname(file));
  if (!inside.ok) return unread(inside.error);
  if (inside.value) return failed({ why: "in-the-project", place: file });
  const theirs = places.filter((place) => {
    const real = realOf(place);
    const found = real === null ? null : isProjects(real);
    return found?.ok === true && !found.value;
  });
  return succeeded({ file, env: { ...env, PATH: theirs.join(":") } });
}

/** Asks whether a resolved folder lies in the project's folder, or in any worktree of its repository or of the one a program is to stand in. */
function projectOf(folder: string): Result<(place: string) => Result<boolean, Unread>, Unread> {
  const named = readEnvironment().project;
  const project = named.ok ? realOf(named.value) : null;
  const shared: string[] = [];
  for (const one of project === null ? [folder] : [project, folder]) {
    const git = gitFolderOver(one);
    if (!git.ok) return git;
    if (git.value !== null) shared.push(git.value);
  }
  return succeeded((place) => {
    if (project !== null && holds(project, place)) return succeeded(true);
    for (const one of upwards(place)) {
      const git = gitFolderAt(one);
      if (!git.ok) return git;
      if (git.value !== null && shared.includes(git.value)) return succeeded(true);
    }
    return succeeded(false);
  });
}

/** A path and every folder above it. */
const upwards = (path: string): readonly string[] => (path === dirname(path) ? [path] : [path, ...upwards(dirname(path))]);

/** Where a path leads, or null where the system would not say. */
function realOf(path: string): string | null {
  const real = resolved(path);
  return real.ok ? real.value : null;
}
function canRun(file: string): boolean {
  try {
    accessSync(file, constants.X_OK);
    return statSync(file).isFile();
  } catch {
    return false;
  }
}

/** The system says the same of a program that is not there and of a folder that is not. */
async function whyNot(error: Error, folder: string): Promise<NotRun> {
  const code = codeOf(error);
  if (code !== "ENOENT") return { why: "not-started", code: String(code) };
  const there = await promisify(stat)(folder).then((one) => one.isDirectory(), () => false);
  return { why: there ? "no-program" : "no-folder" };
}
