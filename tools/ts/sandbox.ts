// Starts a test run, a replay or a recording inside the sandbox, and nothing starts one any other way:
//   bun tools/ts/sandbox.ts <program> [argument …]      `bun` is the Bun that runs this file
// The sandbox is macOS's own, under the profile tests/fence.sb. Inside it nothing can be written, changed or removed but in the run's own folder,
// by this program or by any program it starts. The program runs in the repository's folder, with its home, Claude's
// configuration folder, bionic's gate store and the temp folder inside the run's folder; those go when it ends. What must
// outlive it, it writes in the folder $BIONIC_SANDBOX_KEEP names, and a plain `cp -R` takes it from there afterwards.
// The sandbox refuses a connection to another machine, but not the start of a program or a listener of this machine, so what the
// program is handed keeps it from a real code host too: of the caller's environment only what PASSES names, no configuration of git's but a repository's own, and no gh.
// A shell script of the repository is run from a copy of it inside the run's folder: macOS's bash makes the file behind a
// here-document in the system's temp folders or, where it can write in neither, in the folder it stands in, whatever TMPDIR
// says, and the repository's own folder cannot be written.
// Whoever puts the sandbox up, this file or a guard that starts it inside, makes the run's folder, hands it over as
// $BIONIC_FENCE_RUN, and makes the mark beside it. The name proves nothing, since anyone can set it: the mark and the
// trials do.
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { closeSync, lstatSync, mkdirSync, mkdtempSync, openSync, readdirSync, readFileSync, realpathSync, unlinkSync, writeFileSync } from "node:fs";
import { constants, homedir, tmpdir, userInfo } from "node:os";
import { dirname, isAbsolute, join, relative } from "node:path";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { SANDBOX_RUN, sandboxMark, sandboxStart } from "../../payload/ts/system/owned.ts";

export const SELF = realpathSync(import.meta.path);
export const ROOT = dirname(dirname(dirname(SELF)));
export const PROFILE = join(ROOT, "tests/fence.sb");
/** The home the account has, whatever $HOME says. */
export const HOME = userInfo().homedir;
/** The code of a run that was refused: nothing of it started. */
export const REFUSED = 77;

type Env = Readonly<Record<string, string | undefined>>;

// ---- is this the sandbox

/** Where the trials are made. */
export interface Places {
  /** There, and unreadable inside this profile and no other. */
  readonly mark: string;
  readonly repository: string;
  readonly home: string;
  /** The folder the run's folder stands in. */
  readonly beside: string;
  /** The one place that can be written. */
  readonly inside: string;
}
export function placesOf(run: string): Places {
  return { mark: sandboxMark(run), repository: ROOT, home: HOME, beside: dirname(run), inside: run };
}

/** Why the sandbox cannot be taken to be up, or undefined when it is. */
export function whyNoSandbox(run: string | undefined, places: Places = placesOf(run ?? "")): string | undefined {
  if (run === undefined || run === "") return "BIONIC_FENCE_RUN names no folder";
  if (!isAbsolute(run) || attempt(() => realpathSync.native(run)) !== run) return `BIONIC_FENCE_RUN is no folder's whole path with its links followed: ${run}`;
  for (const place of [places.repository, places.home]) if (isUnder(place, run)) return `the run's folder ${run} lies in ${place}`;

  if (attempt(() => lstatSync(places.mark).isFile()) !== true) return `the mark ${places.mark} is not there`;
  const read = attempt(() => readFileSync(places.mark).length);
  if (read !== "EPERM") return `the mark ${places.mark} can be read, or fails to be for another reason: ${String(read)}`;

  for (const place of [places.repository, places.home, places.beside]) {
    const made = tryToMake(place);
    if (made === "made") return `a file could be made in ${place}`;
    if (made !== "EPERM") return `the trial gave no answer in ${place}: ${made}`;
  }
  const own = tryToMake(places.inside);
  return own === "made" ? undefined : `a file cannot be made in the run's own folder ${places.inside}: ${own}`;
}

/** Why this process may not run a test, or undefined: the sandbox is up, and this file's start moved the home. */
export function whyNoTest(): string | undefined {
  const run = process.env["BIONIC_FENCE_RUN"];
  const why = whyNoSandbox(run);
  if (why !== undefined || run === undefined) return why;
  return isUnder(run, homedir()) ? undefined : `the home is not in the run's folder: ${homedir()}`;
}

/** What `act` gives, or the system's code for its refusal. */
function attempt<T>(act: () => T): T | string {
  try {
    return act();
  } catch (error) {
    return error instanceof Error && "code" in error ? String(error.code) : String(error);
  }
}
/** Makes a new file and removes that one file again. */
function tryToMake(folder: string): string {
  const path = join(folder, `.sandbox-trial-${randomUUID()}`);
  return attempt(() => {
    closeSync(openSync(path, "wx"));
    unlinkSync(path);
    return "made";
  });
}
function isUnder(folder: string, path: string): boolean {
  const way = relative(folder, path);
  return way !== ".." && !way.startsWith("../") && !isAbsolute(way);
}

// ---- the start

/** Starts a program in the repository's folder and gives its exit code as a shell does. */
export type Start = (program: string, words: readonly string[], env: Env) => number;
const really: Start = (program, words, env) => {
  const ran = spawnSync(program, words, { cwd: ROOT, env, stdio: "inherit" });
  if (ran.error !== undefined) return refuse(`${program} did not start: ${ran.error.message}`);
  return ran.status ?? 128 + (ran.signal === null ? 0 : constants.signals[ran.signal]);
};

function refuse(why: string): number {
  process.stderr.write(`sandbox: ${why}\n`);
  return REFUSED;
}

/** Puts the sandbox up and starts this file again inside it, so both ways in are one path from there on. */
export function putUp(words: readonly string[], start: Start = really, temp: string = tmpdir()): number {
  const run = realpathSync.native(mkdtempSync(join(temp, SANDBOX_RUN)));
  writeFileSync(sandboxMark(run), randomUUID(), { flag: "wx", mode: 0o600 });
  return start("/usr/bin/sandbox-exec", ["-f", PROFILE, "-D", `RUN=${run}`, process.execPath, SELF, ...words], { ...process.env, BIONIC_FENCE_RUN: run });
}

/**
 * The names of the caller's environment that the program sees: how it speaks, who runs it, and what a person sets for a run of
 * tests or a recording. It is a list of what passes, so that a token stays out under any name.
 */
const PASSES = /^(PATH|LANG|LC_\w+|TZ|TERM|NO_COLOR|FORCE_COLOR|USER|LOGNAME|SHELL|__CF_USER_TEXT_ENCODING|BIONIC_(EXPECT|TEST_JOBS_CEILING|WORKSHOP_BUN)|REC_KEEP_WORLD)$/;

/**
 * What git is told: to read no configuration of the person's or of this Mac's, which names a helper that holds the person's
 * passwords; never to ask at the terminal; and to reach another repository by its folder alone, so that no host is reached even
 * by a key that needs no password.
 */
const GIT: Env = { GIT_CONFIG_GLOBAL: "/dev/null", GIT_CONFIG_NOSYSTEM: "1", GIT_TERMINAL_PROMPT: "0", GIT_ALLOW_PROTOCOL: "file" };

// Stands before the real gh on the path: that one keeps the person's token in the keychain, and neither another home nor a clean
// environment is sure to keep it from there.
const GH = `#!/bin/sh
echo 'sandbox: no test starts gh: hand in the one of tests/support/gh-stand-in.ts' >&2
exit 1
`;

// macOS's mktemp, given no template, takes the system's temp folder whatever TMPDIR says, and the sandbox refuses that. This
// stands before it on the path and hands it the run's temp folder; a call with a template goes through as it came.
const MKTEMP = `#!/bin/sh
value=
for word; do
  if [ -n "$value" ]; then value=; continue; fi
  case $word in
    --*) ;;
    -*[tp]) value=next ;;
    -*) ;;
    *) exec /usr/bin/mktemp "$@" ;;
  esac
done
exec /usr/bin/mktemp -p "$TMPDIR" "$@"
`;

async function inside(run: string, words: readonly string[]): Promise<number> {
  const [program = "", ...rest] = words;
  // Each start has a folder of its own: a test may start another inside the same run, and must find its own still there.
  const start = sandboxStart(run);
  if (!start.ok) return refuse(`no place for this start: ${start.error.path}: ${start.error.why}`);
  const place = start.value.path;
  const [home, config, gate, temp, bin, keep] = [join(place, "home"), join(place, "config"), join(place, "gate"), join(place, "tmp"), join(place, "bin"), join(run, "keep")];
  for (const folder of [home, config, gate, temp, bin, keep]) mkdirSync(folder, { recursive: true });
  for (const [name, text] of [["mktemp", MKTEMP], ["gh", GH]] as const) writeFileSync(join(bin, name), text, { mode: 0o755 });

  const code = really(program === "bun" ? process.execPath : program, rest, {
    ...Object.fromEntries(Object.entries(process.env).filter(([name]) => PASSES.test(name))),
    ...GIT,
    PWD: ROOT, HOME: home, CLAUDE_CONFIG_DIR: config, BIONIC_GATE_DIR: gate, TMPDIR: temp, TMPPREFIX: join(temp, "zsh"),
    PATH: `${bin}:${process.env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"}`, BIONIC_FENCE_RUN: run, BIONIC_SANDBOX_KEEP: keep,
  });

  // What cannot be removed, such as a folder a test made unreadable, stays in the run's folder, which the system clears: the
  // program's own code is the answer.
  await removeOwned({ owner: start.value, names: [] });
  if (attempt(() => readdirSync(keep).length > 0) === true) process.stderr.write(`sandbox: what the run kept is in ${keep}\n`);
  return code;
}

if (import.meta.main) {
  const words = process.argv.slice(2);
  const run = process.env["BIONIC_FENCE_RUN"];
  const begin = async (): Promise<number> => {
    if (words.length === 0) return refuse("usage: bun tools/ts/sandbox.ts <program> [argument …]");
    if (run === undefined) return putUp(words);
    const why = whyNoSandbox(run);
    return why === undefined ? inside(run, words) : refuse(`nothing was started: ${why}`);
  };
  process.exit(await begin());
}
