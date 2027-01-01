// The one function that starts a process: a program of a closed list, by a list of arguments, in a named folder and under the
// deadline of the call it is for. A process of bionic's stands outside any guard round the agent's shell, so it is never a command
// of the project, and no name of a program comes from its files, from a tool call or from a kept file.
import { spawn } from "node:child_process";
import { stat } from "node:fs";
import { isAbsolute } from "node:path";
import { promisify } from "node:util";
import { failed, type Result, succeeded } from "../core/result.ts";
import { codeOf } from "../kit/fs.ts";
import { childEnvironment } from "./environment.ts";

/** gh from where the adapter says it is, so that a test hands in another. */
export interface GhProgram {
  readonly gh: string;
  /** The tokens of the environment, or this one and no other, or none. */
  readonly tokens: "environment" | { readonly only: string | null };
}
/** The closed list. `ps` is the system's list of processes. */
export type Program = "git" | "ps" | GhProgram;

/** A program that runs. */
export interface Child {
  readonly pid: number;
  readonly hasEnded: () => boolean;
  readonly ended: Promise<void>;
}

/** The moment a call must be answered by, which ends whatever program was started for it. */
export interface Deadline {
  readonly passed: Promise<void>;
  readonly isPast: () => boolean;
  /** Settles only once the deadline has passed: whether the program has ended, of itself or because it was made to. */
  readonly holds: (child: Child) => Promise<boolean>;
}

export interface Ran {
  readonly code: number;
  /** The bytes, since a name in them may be no text. */
  readonly out: Buffer;
  readonly err: string;
}
export type NotRun =
  | { readonly why: "no-program" | "no-folder" }
  | { readonly why: "not-started"; readonly code: string }
  /** Ended by a signal that is not bionic's. */
  | { readonly why: "killed"; readonly signal: string }
  | { readonly why: "deadline"; readonly ended: boolean };

export async function start(program: Program, words: readonly string[], how: { readonly folder: string; readonly deadline: Deadline }): Promise<Result<Ran, NotRun>> {
  const { folder, deadline } = how;
  if (deadline.isPast()) return failed({ why: "deadline", ended: true });
  const { at, env } = prepared(program);
  let child: ReturnType<typeof begin>;
  try {
    child = begin(at, words, folder, env);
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
    child.on("error", (error) => { void whyNot(error, folder).then((why) => resolve(failed(why))); });
    child.on("close", (code, signal) => {
      // After the deadline its end may be bionic's own doing, so it is no answer.
      if (pid === undefined || deadline.isPast()) return;
      resolve(code === null ? failed({ why: "killed", signal: String(signal) }) : succeeded({ code, out: Buffer.concat(out), err: Buffer.concat(err).toString() }));
    });
  });
  if (pid === undefined) return done;

  const late = deadline.holds({ pid, hasEnded: () => hasEnded, ended }).then((gone): Result<Ran, NotRun> => {
    // What it started itself may still hold the other ends, and nobody waits for that, nor for one that no signal ended.
    stdout.destroy();
    stderr.destroy();
    child.unref();
    return failed({ why: "deadline", ended: gone });
  });
  return Promise.race([done, late]);
}

const begin = (at: string, words: readonly string[], cwd: string, env: Readonly<Record<string, string>>) => spawn(at, words, { cwd, env, stdio: ["ignore", "pipe", "pipe"] });

/** Where the program is, and the whole environment it gets. */
function prepared(program: Program): { readonly at: string; readonly env: Readonly<Record<string, string>> } {
  if (program === "ps") return { at: "/bin/ps", env: { ...childEnvironment("system"), LC_ALL: "C", TZ: "UTC0" } };
  if (program === "git") return { at: "git", env: wholePaths(childEnvironment("git")) };
  const { GH_TOKEN, GITHUB_TOKEN, ...others } = childEnvironment("gh");
  const given = { ...(GH_TOKEN === undefined ? {} : { GH_TOKEN }), ...(GITHUB_TOKEN === undefined ? {} : { GITHUB_TOKEN }) };
  const only = program.tokens === "environment" ? given : program.tokens.only === null ? {} : { GH_TOKEN: program.tokens.only };
  // It may ask nothing: there is nobody at its terminal.
  return { at: program.gh, env: { ...wholePaths(others), ...only, GH_PROMPT_DISABLED: "1" } };
}

/** A place on the path that is no whole path is looked for in the folder a program stands in, which may be one an agent writes in. */
function wholePaths(env: Readonly<Record<string, string>>): Readonly<Record<string, string>> {
  return { ...env, PATH: (env["PATH"] ?? "").split(":").filter((place) => isAbsolute(place)).join(":") };
}

/** The system says the same of a program that is not there and of a folder that is not. */
async function whyNot(error: Error, folder: string): Promise<NotRun> {
  const code = codeOf(error);
  if (code !== "ENOENT") return { why: "not-started", code: String(code) };
  const there = await promisify(stat)(folder).then((one) => one.isDirectory(), () => false);
  return { why: there ? "no-program" : "no-folder" };
}
