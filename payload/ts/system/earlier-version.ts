// All the program knows of bionic 2.x, by name: the signs of a run it left open, the marks round its text in two of the
// principal's files, and the places it keeps its own files in. Nothing of 2.x is written or removed, and of its files one line
// is read.
import { lstat, readdir, readFile } from "node:fs";
import { join } from "node:path";
import { promisify } from "node:util";
import { failed, type Result, succeeded } from "../core/result.ts";
import { codeOf } from "../kit/fs.ts";

/** How each place 2.x writes begins, below the folder its key names. One that is a folder ends in `/`; `logs/` may hold others' files too. */
export const EARLIER_PLACES = {
  project: [".bionic/tmp/", ".bionic/docs-root-told"],
  gitFolder: ["bionic-seal/"],
  worktreeGitFolder: ["bionic-stamps", "bionic-agent", "bionic-tree"],
  claudeHome: ["bionic/", "logs/"],
  temp: ["bionic-scratch-", "bionic-held-"],
} as const;

/**
 * The marks round bionic's text, each a whole line. This version writes the first two pairs to the byte, so that it finds 2.x's text
 * and puts its own in its place.
 */
export const MARKS = {
  /** In the file the principal's shell reads as it starts. */
  shellStart: { start: "# ─── bionic:rc:start ───", end: "# ─── bionic:rc:end ───" },
  /** In the `CLAUDE.md` of Claude's home. */
  instructions: { start: "<!-- bionic:principles:start -->", end: "<!-- bionic:principles:end -->" },
  /** In the shell's file too, round an export. */
  exports: { start: "# ─── bionic:env:start ───", end: "# ─── bionic:env:end ───" },
} as const;

/** A file of 2.x that could not be read. It is no answer, and not that there is no run. */
export interface Unread {
  readonly path: string;
  readonly code: string;
}

/**
 * The plans with an open run of 2.x in a project's git directory, by name and in order. A run is open where its file of the step and
 * the state says so, or where its log has no such file beside it, as while 2.x writes that file again.
 */
export async function earlierRunsIn(gitFolder: string): Promise<Result<readonly string[], Unread>> {
  const home = join(gitFolder, EARLIER_PLACES.gitFolder[0]);
  const listed = await read(home, (path) => promisify(readdir)(path));
  if (!listed.ok) return listed;
  const open = new Set<string>();
  for (const run of new Set((listed.value ?? []).flatMap((name) => /^(.+)\.(?:log|keys)$/s.exec(name)?.[1] ?? []))) {
    const state = await read(join(home, `${run}.keys`), (path) => promisify(readFile)(path, "utf8"));
    if (!state.ok) return state;
    if (state.value?.split("\n").includes("state=open") ?? true) open.add(planOf(run));
  }
  return succeeded([...open].sort());
}

/** Whether a plan's record folder holds the log of a run of 2.x, which 2.x keeps there where the project has no git directory. */
export async function earlierLogIn(recordFolder: string): Promise<Result<boolean, Unread>> {
  const log = await read(join(recordFolder, "run.log"), promisify(lstat));
  return log.ok ? succeeded(log.value !== null) : log;
}

/**
 * The plan of a run's files, whose names are `<plan>.<the record folder's path>`. The path has `%` and `/` escaped and ends in the
 * plan, so the plan is read there, where no dot of its own can cut it. A name of another form stands for itself.
 */
function planOf(run: string): string {
  return (/^.*%2F(.+)$/s.exec(run)?.[1] ?? run).replaceAll("%25", "%");
}

/** What a read gives, or nothing where nothing stands at the path. Each read is waited for and blocks nothing, since a guardrail may be asked meanwhile. */
async function read<T>(path: string, how: (path: string) => Promise<T>): Promise<Result<T | null, Unread>> {
  try {
    return succeeded(await how(path));
  } catch (error) {
    const code = codeOf(error);
    return code === "ENOENT" ? succeeded(null) : failed({ path, code: String(code) });
  }
}
