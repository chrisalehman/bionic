// A unit's own comparison: each call of a shell function is made in the shell and in its translation, on the same inputs, and
// what the two printed, returned and changed is compared. It is the writer's fast check; the recordings are the proof.
//
//   const time = comparison({ load: ["payload/scripts/lib/time.sh"], state: (shell) => shell });
//   time.same("epoch_iso", epoch_iso, ["0"], ["12x"], { args: ["é"], ...EVERYWHERE });
//   time.same("log_row", log_row, { args: ["a"], input: "x\n", vars: { LOG_AT: "9" }, files: { "log/run": "one\n" } });
//
// `same` makes one test for the function. All calls of a test file are made together at its first test: each start of the shell
// loads the libraries once and runs each call in a subshell, since starting the shell is what costs.
//
// A call has a folder of its own, at the same path on both sides, and starts in it. In it are `home` ($HOME), `tmp` ($TMPDIR),
// `bin` (first on the PATH, for stand-ins of other programs) and what the call asks for. In every text of a call `{here}` is
// that folder and `{shell}` the shell's copy of the repository.
//
// Compared: standard output and error, the status, whether the function came back or ended the script, every variable that
// either side changed, the exported names, the folder, IFS, the options, which traps are set, and every file, folder and link
// left, with its bytes and mode. A file's time is compared where it is older than the run. Not compared: git's index, which
// holds the disk's own numbers, the work of a trap that did not run, and functions the shell defined.
//
// While a translation runs, or the unit makes a call's state, a function of another module whose body is not written yet is
// answered by the same function of the recorded shell, and so are a library's own lines. A written body is always called as it is, so nothing in a test changes when one lands. The run prints which
// functions the shell answered for, and `await time.stoodIn()` gives them.
import "../preload.ts";
import { expect, setSystemTime, spyOn, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { chmodSync, closeSync, existsSync, lstatSync, mkdirSync, mkdtempSync, openSync, readdirSync, readFileSync, readlinkSync, realpathSync, renameSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { homedir, tmpdir } from "node:os";
import { dirname, join, relative, resolve } from "node:path";
import { spawnSync as startSync } from "bun";
import { dlopen } from "bun:ffi";
import { exit, rcOf, setOptions, settle } from "../../payload/ts/kit/codes.ts";
import { thisShell } from "../../payload/ts/kit/out.ts";
import { exportVar, unexport } from "../../payload/ts/kit/proc.ts";
import { decode, encode } from "../../payload/ts/kit/text.ts";
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import type { LocaleName, Options, Said, Shell, Voice } from "../../payload/ts/shapes.ts";
import { LIBRARIES, type State } from "../../payload/ts/state.ts";
import { ROOT } from "../../tools/ts/fenced.ts";
import { MAP } from "../../tools/ts/map.ts";
import { recordedCommit } from "../../tools/ts/recorded.ts";
export { recordedCommit };

// ---- what a writer says

/** The shared variables of a state: what it holds beside the shell's own. */
export type Own<S extends Shell> = Omit<S, keyof Shell | keyof Voice>;
/** The translation, called with the arguments the shell was given. A function that takes these fits as it is. */
export type Translated<S extends Shell> = (st: S & Voice, ...args: string[]) => Said | Promise<Said>;

/** A file by its text, or with a mode or a time (epoch seconds), or a link. A name that ends in `/` is an empty folder. */
export type Given = string | { readonly text: string; readonly mode?: number; readonly at?: number } | { readonly link: string };

export interface Call<S extends Shell> {
  readonly args?: readonly string[];
  /** Standard input; empty when nothing is said. */
  readonly input?: string;
  /** Shared variables going in, by their names in the state. `undefined` is `unset`. */
  readonly vars?: Partial<Own<S>>;
  /** Exported names. The libraries see them while they load, but for a value that holds `{here}`. */
  readonly env?: Readonly<Record<string, string>>;
  /** `NAME=v f …`: names set for this one call. The translation takes them as arguments, so such a call has its own `call`. */
  readonly named?: Readonly<Record<string, string>>;
  readonly files?: Readonly<Record<string, Given>>;
  /** Makes what `files` cannot, such as a git repository. It runs once, and both sides get a copy. */
  readonly build?: (here: string) => void;
  readonly options?: Partial<Options>;
  /** What else has to be so before the call, said on both sides: a trap, a folder, a function in the place of another. */
  readonly before?: { readonly shell: string; readonly ts: (st: S & Voice) => void };
  /** The translation's call, where it is not the function's own with `args`. */
  readonly call?: Translated<S>;
  /** The second at which the clock of both sides stands. */
  readonly at?: number;
  readonly locale?: string | readonly string[];
  /** The bash to run: a path, or a name looked up on the PATH. Two that are the same version run once. */
  readonly bash?: string | readonly string[];
  /** Texts that differ at every run, such as a temporary name. Each is compared as `*`, and has to occur in the shell's answer. */
  readonly varies?: readonly RegExp[];
  /** What bash or a tool itself says on standard error, which a module does not copy: a line that holds one is left out. */
  readonly tools?: readonly string[];
}

export interface Unit<S extends Shell> {
  /** Shell files loaded whole, by their paths in the repository: the libraries. */
  readonly load?: readonly string[];
  /** Shell files of which only the functions are taken, since their own lines would run them: the scripts. */
  readonly take?: readonly string[];
  /** The state a call starts with, made from the shell's own part of it. Nothing is loaded in it yet, so it may load its libraries. */
  readonly state: (shell: Shell & Voice) => S & Voice;
  /** Variables the shell sets and no one reads, a `local` forgotten. The state has no field for them. */
  readonly leaks?: readonly string[];
  /** What every call has that does not say otherwise. */
  readonly each?: Call<S>;
  /** The seconds after which a start of the shell is ended. The calls it had not come to the end of are told of. */
  readonly limit?: number;
  /** The modules whose unwritten functions the shell answers for. Every one of the program, when nothing is said. */
  readonly callees?: readonly Module[];
}
/** A module and the shell file it stands for, by their paths in the repository. */
export interface Module {
  readonly module: string;
  readonly shell: string;
}

/** Where a class, a range, an order or a length decides: every locale and both versions of bash. */
export const EVERYWHERE = { locale: ["C", "C.UTF-8", "en_US.UTF-8"], bash: ["/bin/bash", "bash"] } as const;

export interface Comparison<S extends Shell> {
  /**
   * One test: the function answers each call as the shell's does. A list alone is a call's arguments. A name that holds a `/`
   * is a script, started as a program of its own; its variables end with it, so what they became is not compared.
   */
  readonly same: (name: string, call: Translated<S>, ...calls: readonly (readonly string[] | Call<S>)[]) => void;
  /** Asked inside a test: the callees the shell answered for in all calls of this comparison, each by its module and name. */
  readonly stoodIn: () => Promise<readonly string[]>;
}

/** Seconds, longer than any batch of calls takes. */
const LIMIT = 120;

export function comparison<S extends Shell>(unit: Unit<S>): Comparison<S> {
  const wanted: Wanted<S>[] = [];
  const stoodIn = new Set<string>();
  let found: Promise<readonly (readonly string[])[]> | undefined;
  const all = (): Promise<readonly (readonly string[])[]> => (found ??= differences(unit, wanted, stoodIn).finally(() => {
    if (stoodIn.size > 0) process.stdout.write(`the shell answered for ${stoodIn.size} functions that are not written:\n${[...stoodIn].sort().map((one) => `  ${one}\n`).join("")}`);
  }));
  return {
    same: (name, call, ...calls) => {
      const mine = wanted.push({ name, call, calls: calls.map((one) => (isList(one) ? { args: one } : one)) }) - 1;
      test(name, async () => {
        expect((await all())[mine]?.join("\n")).toBe("");
      }, ((unit.limit ?? LIMIT) * 2 + 60) * 1000);
    },
    stoodIn: async () => {
      await all();
      return [...stoodIn].sort();
    },
  };
}
const isList = <A>(one: readonly string[] | A): one is readonly string[] => Array.isArray(one);

export interface Wanted<S extends Shell> {
  readonly name: string;
  readonly call: Translated<S>;
  readonly calls: readonly Call<S>[];
}

// ---- the shell's copy

/**
 * The repository at that commit, in bionic's folder of the person, which the fenced start has put in the run's folder. It is
 * made once in a run and never changed: a batch that changes it is a fault.
 */
export function shellCopy(): string {
  const commit = recordedCommit();
  const folder = join(process.env["CLAUDE_CONFIG_DIR"] ?? join(homedir(), ".claude"), "bionic/shell", commit);
  if (existsSync(folder)) return folder;
  mkdirSync(dirname(folder), { recursive: true });
  const making = mkdtempSync(`${folder}.`);
  git("clone", "-q", "--shared", "--no-checkout", ROOT, making);
  git("-C", making, "checkout", "-q", "--detach", commit);
  try {
    renameSync(making, folder);
  } catch (error) {
    if (!existsSync(folder)) throw error; // else another test file of this run was first
  }
  return folder;
}
/** Every file of the copy with its size and time, which is quick to take and different after any write. */
function sizes(copy: string): ReadonlyMap<string, string> {
  const found = new Map<string, string>();
  for (const path of readdirSync(copy, { recursive: true, encoding: "utf8" })) {
    const facts = lstatSync(join(copy, path));
    if (!facts.isDirectory()) found.set(path, `${facts.size} ${facts.mtimeMs} ${facts.mode}`);
  }
  return found;
}
function git(...words: readonly string[]): string {
  const ran = spawnSync("git", words, { encoding: "utf8" });
  if (ran.status !== 0) throw new Error(`git ${words.join(" ")}: ${ran.error?.message ?? ran.stderr}`);
  return ran.stdout;
}

// ---- one call, made ready

interface Ready<S extends Shell> {
  readonly n: number;
  readonly owner: number;
  readonly label: string;
  readonly name: string;
  readonly call: Translated<S>;
  readonly said: Call<S>;
  readonly here: string;
  /** Puts the two folders into a text. */
  readonly fill: (text: string) => string;
  readonly args: readonly string[];
  readonly vars: Readonly<Record<string, unknown>>;
  readonly env: Readonly<Record<string, string>>;
  /** The names of `env` that are exported after the libraries were loaded, and names that are unset then. */
  readonly exported: readonly string[];
  readonly gone: readonly string[];
  readonly start: Start;
}
/** One start of the shell: every call in it has the same bash, locale and environment. */
interface Start {
  readonly n: number;
  readonly bash: string;
  readonly version: string;
  readonly env: Readonly<Record<string, string>>;
}

const HERE = "{here}";
/** Old enough that no rule about age takes a given file for a new one. */
const OLD = 1_767_225_600;

/** Every way in which the translation answers other than the shell, for each function asked about. `stoodIn` gains the callees the shell answered for. */
export async function differences<S extends Shell>(unit: Unit<S>, wanted: readonly Wanted<S>[], stoodIn = new Set<string>()): Promise<readonly (readonly string[])[]> {
  const began = Math.floor(Date.now() / 1000);
  const copy = shellCopy();
  const whole = sizes(copy);
  const batch = realpathSync(mkdtempSync(join(tmpdir(), "compare.")));
  const work = join(batch, "work");
  const starts = new Map<string, Start>();
  const calls: Ready<S>[] = [];
  const versions = new Map<string, string>();
  wanted.forEach(({ name, call, calls: list }, owner) => {
    for (const one of list) {
      const said = both(unit.each ?? {}, one);
      const seen = new Set<string>();
      for (const bash of many(said.bash ?? EVERYWHERE.bash)) {
        const version = versions.get(bash) ?? versionOf(bash);
        versions.set(bash, version);
        if (seen.has(version)) continue;
        seen.add(version);
        for (const locale of many(said.locale ?? "C.UTF-8")) {
          const n = calls.length;
          const here = join(work, String(n));
          const fill = (text: string): string => text.replaceAll(HERE, here).replaceAll("{shell}", copy);
          const path = [`${HERE}/bin`, ...(said.at === undefined ? [] : [stoppedDate(batch, said.at)]), process.env["PATH"] ?? "/usr/bin:/bin"].join(":");
          const env = { LANG: locale, HOME: `${HERE}/home`, TMPDIR: `${HERE}/tmp`, PATH: path, ...said.env };
          const key = JSON.stringify([bash, env]);
          const start = starts.get(key) ?? { n: starts.size, bash, version, env };
          starts.set(key, start);
          calls.push({
            n, owner, name, said, here, fill, start, call: said.call ?? call,
            label: `${name} ${JSON.stringify(said.args ?? [])} (call ${list.indexOf(one) + 1}, bash ${version}, ${locale})`,
            args: (said.args ?? []).map(fill),
            vars: Object.fromEntries(Object.entries<unknown>(said.vars ?? {}).map(([key, value]) => [key, filled(value, fill)])),
            env: Object.fromEntries(Object.entries(env).map(([key, value]) => [key, fill(value)])),
            exported: Object.entries(env).filter(([key, value]) => value.includes(HERE) || key === "PATH" || key === "TMPDIR").map(([key]) => key), gone: [],
          });
        }
      }
    }
  });

  // Both sides get a copy of the same folders, at the same path, one after the other.
  const fresh = join(batch, "fresh");
  for (const folder of [work, fresh]) mkdirSync(folder);
  for (const one of calls) {
    const other = join(fresh, String(one.n));
    prepare(one, one.here);
    if (one.said.build === undefined) prepare(one, other);
    else {
      one.said.build(one.here);
      const copied = spawnSync("/bin/cp", ["-Rp", one.here, other], { encoding: "utf8" });
      if (copied.status !== 0) throw new Error(`what \`build\` made could not be copied: ${copied.stderr}`);
    }
  }

  const modes = (): void => {
    for (const { said, here } of calls) {
      for (const [name, given] of Object.entries(said.files ?? {})) if (typeof given === "object" && "text" in given && given.mode !== undefined) chmodSync(join(here, name), given.mode);
    }
  };
  modes();
  const waiting = [...starts.values()];
  const ran = new Map<number, Loaded>();
  await Promise.all(Array.from({ length: 4 }, async () => {
    for (let start = waiting.shift(); start !== undefined; start = waiting.shift()) {
      const { n } = start;
      ran.set(n, await shellSide(unit, copy, batch, start, calls.filter((one) => one.start.n === n)));
    }
  }));
  const shell = calls.map((one) => shellAnswer(one, ran.get(one.start.n), began));
  renameSync(work, join(batch, "shell"));
  renameSync(fresh, work);
  modes();

  const found: string[][] = wanted.map((one) => (one.calls.length === 0 ? [`${one.name}: no call of it is given, so nothing is shown`] : []));
  const callees = await standing(unit, copy, batch, stoodIn);
  try {
    for (const [i, one] of calls.entries()) {
      const right = shell[i];
      if (right === undefined) continue;
      const said = typeof right === "string" ? [right] : apart(one, right, await tsSide(unit, one, ran.get(one.start.n), batch, began, callees), unit.leaks ?? []);
      if (said.length > 0) found[one.owner]?.push(`${one.label}\n${said.map((line) => `  ${line}`).join("\n")}`);
    }
  } finally {
    callees.end();
  }
  const now = sizes(copy);
  const touched = [...new Set([...whole.keys(), ...now.keys()])].filter((path) => whole.get(path) !== now.get(path));
  if (touched.length > 0) throw new Error(`a call changed the shell's copy, and every later one would see it: ${touched.join(", ")}`);
  return found;
}

function many(one: string | readonly string[]): readonly string[] {
  return typeof one === "string" ? [one] : one;
}
function filled(value: unknown, fill: (text: string) => string): unknown {
  if (typeof value === "string") return fill(value);
  return Array.isArray(value) ? value.map((one: unknown) => filled(one, fill)) : value;
}
/** What the unit says of every call under what this one says; names, files and variables are put together. */
function both<S extends Shell>(each: Call<S>, one: Call<S>): Call<S> {
  return { ...each, ...one, vars: { ...each.vars, ...one.vars }, env: { ...each.env, ...one.env }, files: { ...each.files, ...one.files }, options: { ...each.options, ...one.options } };
}
function versionOf(bash: string): string {
  const ran = spawnSync(bash, ["-c", "printf %s \"${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}\""], { encoding: "utf8" });
  if (ran.status !== 0) throw new Error(`${bash} did not start`);
  return ran.stdout;
}

/** A folder with a `date` for which now is always that second. A time it is handed is read as ever. */
function stoppedDate(batch: string, at: number): string {
  const folder = join(batch, `at-${at}`);
  if (existsSync(folder)) return folder;
  mkdirSync(folder);
  writeFileSync(join(folder, "date"), `#!/bin/sh
for word; do case $word in +*) ;; -*[rdjsfv]*) exec /bin/date "$@" ;; esac; done
/bin/date -r ${at} "$@" 2>/dev/null || exec /bin/date -d @${at} "$@"
`, { mode: 0o755 });
  return folder;
}

/** Lays out what a call asks for in a folder: its own, or the one that takes its place for the second side. */
function prepare<S extends Shell>({ said, fill }: Ready<S>, folder: string): void {
  for (const name of ["home", "tmp", "bin"]) mkdirSync(join(folder, name), { recursive: true });
  for (const [name, given] of Object.entries(said.files ?? {})) {
    const path = join(folder, name);
    mkdirSync(name.endsWith("/") ? path : dirname(path), { recursive: true });
    if (name.endsWith("/")) continue;
    if (typeof given === "object" && "link" in given) {
      symlinkSync(fill(given.link), path);
      continue;
    }
    writeFileSync(path, encode(fill(typeof given === "string" ? given : given.text)));
    const at = typeof given === "string" ? OLD : given.at ?? OLD;
    utimesSync(path, at, at);
  }
}

// ---- the shell's side

/** What a start of the shell held once its libraries were loaded. */
interface Loaded {
  /** Why nothing can be compared: the libraries did not load. */
  readonly fault?: string;
  readonly pid: number;
  readonly bash: string;
  /** The file of each function, by its path in the repository. */
  readonly from: ReadonlyMap<string, string>;
  readonly held: Held;
  /** What the shell itself said, outside any call. */
  readonly said: string;
  readonly answers: ReadonlyMap<number, Answered>;
}
/** What a call left in the files of its start. */
interface Answered {
  readonly out: string;
  readonly err: string;
  readonly rc: number;
  /** Its traps and its state, where it came back. */
  readonly after?: string;
}
/** What a shell, or a state, holds. */
interface Held {
  readonly PWD: string;
  readonly IFS: string;
  readonly options: readonly string[];
  readonly env: ReadonlyMap<string, unknown>;
  readonly vars: ReadonlyMap<string, unknown>;
}

const CALL = join(ROOT, "tests/units/call.sh");
const quoted = (text: string): string => `'${text.replaceAll("'", "'\\''")}'`;

/** A start of the shell with its lines written: how it is started, and where its answers will be. */
interface Written {
  readonly base: string;
  readonly words: readonly string[];
  readonly env: Readonly<Record<string, string>>;
}
/** The shell files a start holds: `load` whole, and of `take` the functions. The first of the unit's own is its `$0`. */
interface Sources {
  readonly self: string;
  readonly load: readonly string[];
  readonly take: readonly string[];
}
const sourcesOf = <S extends Shell>({ load = [], take = [] }: Unit<S>): Sources => ({ self: [...take, ...load][0] ?? "bash", load, take });

/** What is exported while the libraries of a start load: a value that holds a call's folder waits for the call. */
function exportedAtLoad(start: Start, batch: string): Readonly<Record<string, string>> {
  return { ...Object.fromEntries(Object.entries(start.env).filter(([, value]) => !value.includes(HERE))), TMPDIR: batch, PATH: process.env["PATH"] ?? "/usr/bin:/bin" };
}
/** Writes the lines of a start, `calls` last; a text says which file is not there. */
function written(copy: string, batch: string, base: string, start: Start, { self, load, take }: Sources, calls: readonly string[]): Written | string {
  const missing = [...take, ...load].map((path) => resolve(copy, path)).find((path) => !existsSync(path));
  if (missing !== undefined) return `the shell has no such file: ${missing}`;
  const lines = [
    `. ${quoted(CALL)} ${quoted(MARK)}`,
    "{",
    "set --",
    ...load.map((path) => `. ${quoted(resolve(copy, path))}`),
    ...take.map((path) => `_call_take < ${quoted(resolve(copy, path))} || echo ${quoted(`${path}: a function has no end`)} >&2`),
    `} > ${quoted(`${base}.load`)} 2>&1`,
    `_call_loaded ${quoted(`${base}.loaded`)}`,
    ...calls,
  ];
  writeFileSync(`${base}.sh`, encode(`${lines.join("\n")}\n`));
  return {
    base, words: ["-c", ". \"$1\"", self === "bash" ? self : resolve(copy, self), `${base}.sh`],
    env: exportedAtLoad(start, batch),
  };
}
/** Runs `run` with the files open that a start answers in: what it says itself, then the three of its calls. */
function answering<T>(base: string, run: (said: number, out: number, err: number, state: number) => T): T {
  const [said = -1, out = -1, err = -1, state = -1] = ["said", "out", "err", "state"].map((name) => openSync(`${base}.${name}`, "a"));
  try {
    return run(said, out, err, state);
  } finally {
    for (const file of [said, out, err, state]) closeSync(file);
  }
}
/** Ends a start and all that its calls started. */
function endAll(pid: number | undefined): void {
  try {
    if (pid !== undefined && pid > 0) process.kill(-pid, "SIGKILL");
  } catch {
    // Nothing of the group is left.
  }
}
const NONE: Loaded = { pid: 0, bash: "", from: new Map(), held: heldOf(""), said: "", answers: new Map() };
/** What a start left in its files. `late` says that it was ended. */
function loadedOf(copy: string, base: string, late: string): Loaded {
  const words = `${late}${readText(`${base}.said`)}`;
  const loading = existsSync(`${base}.load`) ? readText(`${base}.load`) : "";
  if (loading !== "" || !existsSync(`${base}.loaded`)) return { ...NONE, fault: `the shell did not load: ${loading}${words}` };
  const [pid = "", bash = "", from = "", ...rest] = readText(`${base}.loaded`).split("\0");
  return { pid: Number(pid), bash, from: filesOf(copy, from), held: heldOf(rest.join("\0")), said: words, answers: answersOf(base) };
}
/** The file of each function, from the lines of `_call_from`. A file of the shell's copy is named by its path in the repository. */
function filesOf(copy: string, text: string): ReadonlyMap<string, string> {
  const root = realpathSync(copy);
  const named = new Map<string, string>();
  return new Map(text.split("\n").flatMap((line): (readonly [string, string])[] => {
    const [, name = "", path = ""] = /^(\S+) \d+ (.*)$/.exec(line) ?? [];
    if (name === "" || name.startsWith("_call_")) return [];
    const kept = named.get(path);
    if (kept !== undefined) return [[name, kept]];
    const real = existsSync(path) ? realpathSync(path) : path;
    const file = real.startsWith(`${root}/`) ? relative(root, real) : path;
    named.set(path, file);
    return [[name, file]];
  }));
}
/** The files a script loaded. A function that was taken out of a script comes from the file that took it, and nothing was loaded for it. */
const loadedFiles = (from: ReadonlyMap<string, string>): ReadonlySet<string> => new Set([...from.values()].filter((path) => path !== CALL));

async function shellSide<S extends Shell>(unit: Unit<S>, copy: string, batch: string, start: Start, calls: readonly Ready<S>[]): Promise<Loaded> {
  const base = join(batch, `start-${start.n}`);
  const made = written(copy, batch, base, start, sourcesOf(unit), calls.map((one) => callText(one, quoted(inputOf(batch, one)))));
  if (typeof made === "string") return { ...NONE, fault: made };
  for (const one of calls) if (one.said.input !== undefined) writeFileSync(inputOf(batch, one), encode(one.fill(one.said.input)));

  const child = answering(base, (said, ...answers) => spawn(start.bash, made.words, { cwd: batch, env: made.env, detached: true, stdio: ["ignore", said, said, ...answers] }));
  const limit = unit.limit ?? LIMIT;
  let late = "";
  // The whole group goes, at the limit and after the end, so that nothing a call started runs on.
  const end = setTimeout(() => {
    late = endedAfter(limit);
    endAll(child.pid);
  }, limit * 1000);
  await new Promise<void>((done) => {
    child.on("error", () => { done(); });
    child.on("exit", () => { done(); });
  });
  clearTimeout(end);
  endAll(child.pid);
  return loadedOf(copy, base, late);
}
const endedAfter = (limit: number): string => `the shell was ended after ${limit} s\n`;

/** Where a call's standard input is. */
function inputOf<S extends Shell>(batch: string, one: Ready<S>): string {
  return one.said.input === undefined ? "/dev/null" : join(batch, `${one.n}.in`);
}

/** What no answer holds: it tells one answer in a file from the next. */
const MARK = `\u0001${randomUUID()} `;
function answersOf(base: string): ReadonlyMap<number, Answered> {
  const [outs, errs] = ["out", "err"].map((name) => readText(`${base}.${name}`).split(MARK));
  const afters = new Map<string, string>();
  const found = new Map<number, Answered>();
  // A text of the two streams stands before its own number, and after the number of the one before it.
  const text = (list: readonly string[] | undefined, i: number): string => (list?.[i] ?? "").slice(i === 0 ? 0 : (list?.[i] ?? "").indexOf(" ") + 1);
  for (const part of readText(`${base}.state`).split(MARK).slice(1)) {
    const [, n = "", kind = "", rest = ""] = /^(\d+) (\w+)\0([\s\S]*)$/.exec(part) ?? [];
    if (kind === "after") {
      afters.set(n, rest);
      continue;
    }
    const after = afters.get(n);
    found.set(Number(n), { out: text(outs, found.size), err: text(errs, found.size), rc: Number.parseInt(rest, 10), ...(after === undefined ? {} : { after }) });
  }
  return found;
}

/** The lines of a call. `input` is what bash reads its standard input from, as it is written after `<`. */
function callText<S extends Shell>(one: Ready<S>, input: string, words?: string): string {
  const { said, name } = one;
  const named = Object.entries(said.named ?? {}).map(([key, value]) => `${key}=${quoted(one.fill(value))} `).join("");
  const command = words ?? (name.includes("/") ? `exec "$BASH" ${quoted(resolve(one.fill("{shell}"), name))}` : name);
  return [
    "(",
    `cd ${quoted(one.here)} || exit`,
    ...one.gone.map((key) => `unset ${key}`),
    ...one.exported.map((key) => `export ${key}=${quoted(one.env[key] ?? "")}`),
    ...Object.entries(one.vars).map(([key, value]) => assignment(key, value)),
    ...(said.at === undefined || one.start.version.startsWith("3.") ? [] : [`_call_clock ${said.at}`]),
    ...(["pipefail", "nounset", "noglob"] as const).flatMap((option) => (said.options?.[option] === undefined ? [] : [`set ${said.options[option] ? "-" : "+"}o ${option}`])),
    ...(said.options?.nocasematch === true ? ["shopt -s nocasematch"] : []),
    ...(said.before === undefined ? [] : [one.fill(said.before.shell)]),
    `${named}${command} ${one.args.map(quoted).join(" ")}`,
    `_call_end $? ${one.n}${words === undefined ? "" : " from"}`,
    `) <${input} >&17 2>&18 17>&- 18>&-`,
    `_call_done $? ${one.n}`,
  ].join("\n");
}
/** A list is set one value at a time: bash 3.2 doubles the bytes 1 and 127 of a value in `NAME=( … )`. */
function assignment(name: string, value: unknown): string {
  if (value === undefined) return `unset ${name}`;
  const values = valuesOf(value);
  if (values === undefined) throw new Error(`${name}: the shell holds no such value: ${typeof value}`);
  return Array.isArray(value) ? [`${name}=()`, ...values.map((one, i) => `${name}[${i}]=${quoted(one)}`)].join("; ") : `${name}=${quoted(values[0] ?? "")}`;
}
/** A field of a state as the shell would hold it; undefined for one that it cannot. */
function valuesOf(value: unknown): readonly string[] | undefined {
  if (typeof value === "string") return [value];
  if (typeof value === "number") return [String(value)];
  return Array.isArray(value) ? value.map((one: unknown) => String(one)) : undefined;
}

function readText(path: string): string {
  return decode(readFileSync(path));
}
/** What `_call_state` wrote. */
function heldOf(text: string): Held {
  const [PWD = "", IFS = "", options = "", names = "", ...rest] = text.split("\0");
  const exported = new Set(names.split("\n"));
  const env = new Map<string, unknown>();
  const vars = new Map<string, unknown>();
  for (let at = 0; at + 1 < rest.length;) {
    const name = rest[at] ?? "";
    const count = Number(rest[at + 1]);
    const values = rest.slice(at + 2, at + 2 + count);
    at += 2 + count;
    if (exported.has(name)) env.set(name, values[0] ?? "");
    else vars.set(name, values);
  }
  return { PWD, IFS, options: options.split(" ").filter((one) => one !== "").sort(), env, vars };
}

// ---- the two answers

interface Heard {
  readonly out: string;
  readonly err: string;
  readonly rc: number;
  readonly files: readonly Left[];
  /** Absent where the function ended the script: nothing reads what a script held at its end. */
  readonly after?: Held & { readonly traps: readonly string[] };
  readonly before: Held;
}

/** The answer to a call but for the files it left, with the file of each function where they were asked for; or why there is none. */
function heardOf<S extends Shell>(one: Ready<S>, loaded: Loaded | undefined): (Omit<Heard, "files"> & { readonly from: string }) | string {
  if (loaded === undefined || loaded.fault !== undefined) return loaded?.fault ?? "the shell did not start";
  const answer = loaded.answers.get(one.n);
  if (answer === undefined) return `the shell made no such call, or did not come to its end: ${loaded.said}`;
  const held = loaded.held;
  const env = new Map([...held.env, ...Object.entries(one.env)]);
  for (const name of one.gone) env.delete(name);
  const vars = new Map(held.vars);
  for (const [name, value] of Object.entries(one.vars)) {
    if (value === undefined) vars.delete(name);
    else vars.set(name, valuesOf(value));
  }
  const [traps = "", from = "", ...state] = (answer.after ?? "").split("\0");
  const after = answer.after !== undefined && !one.name.includes("/")
    ? { ...heldOf(state.join("\0")), traps: [...traps.matchAll(/^(?:trap -- .*|.*') (?:SIG)?(EXIT|HUP|INT|QUIT|TERM|USR1|ALRM)$/gm)].map((found) => found[1] ?? "").sort() }
    : undefined;
  return { out: answer.out, err: answer.err, rc: answer.rc, from, before: { ...held, env, vars }, ...(after === undefined ? {} : { after }) };
}
function shellAnswer<S extends Shell>(one: Ready<S>, loaded: Loaded | undefined, began: number): Heard | string {
  const heard = heardOf(one, loaded);
  return typeof heard === "string" ? heard : { ...heard, files: left(one.here, began) };
}

const SHELL_NAMES: ReadonlySet<string> = new Set(Object.keys(thisShell()));
/** The variables a state holds: its fields but for the shell's own, and the locale names that are not exported. */
function varsOf(st: Shell): readonly (readonly [string, unknown])[] {
  const fields: readonly (readonly [string, unknown])[] = Object.entries(st);
  return [...fields.filter(([name]) => !SHELL_NAMES.has(name)), ...Object.entries(st.ownLocale)];
}

async function tsSide<S extends Shell>(unit: Unit<S>, one: Ready<S>, loaded: Loaded | undefined, batch: string, began: number, callees: Standing<S>): Promise<Heard> {
  let out = "";
  let err = "";
  const [major = "", minor = ""] = (loaded?.bash ?? "").split(".");
  // As the shell's side does it: the libraries load first, in the batch's folder and with nothing of the call, and the call's
  // own folder and exported names come after. A state that loads its libraries so meets what is not written as a call does.
  callees.begin(one, loaded ?? NONE);
  const st = unit.state({
    ...thisShell(), env: { ...exportedAtLoad(one.start, batch), PWD: batch }, PWD: batch, pid: loaded?.pid ?? 0, bash: { major: Number(major), minor: Number(minor) },
    out: (text) => { out += text; }, err: (text) => { err += text; },
  });
  st.loaded = new Set([...loadedFiles(loaded?.from ?? new Map()), ...(unit.take ?? [])]);
  st.PWD = one.here;
  st.env = { ...st.env, ...one.env, PWD: one.here };
  const fields = new Map(varsOf(st));
  for (const name of one.exported) if (typeof fields.get(name) === "string") Object.assign(st, { [name]: one.env[name] });
  callees.begin(one, loaded ?? NONE, new Map(varsOf(st)));
  Object.assign(st, one.vars);
  setOptions(st, one.said.options ?? {});
  one.said.before?.ts(st);

  const hold = (): Held & { readonly traps: readonly string[] } => ({
    PWD: st.PWD, IFS: st.IFS, options: Object.entries(st.options).flatMap(([name, on]) => (on === true ? [name] : [])).sort(), env: new Map(Object.entries(st.env)),
    vars: new Map(varsOf(st)), traps: Object.keys(st.traps).sort(),
  });
  const before = hold();
  let after: ReturnType<typeof hold> | undefined;
  let rc = -1;
  const input = openSync(inputOf(batch, one), "r");
  if (one.said.at !== undefined) setSystemTime(new Date(one.said.at * 1000));
  try {
    rc = await withInput(input, () => settle(st, async () => {
      const said = await one.call(st, ...one.args);
      if (typeof said === "string") st.out(said);
      else if (typeof said === "object") st.out(said.out);
      if (!one.name.includes("/")) after = hold();
      return rcOf(said);
    })) & 255;
  } catch (error) {
    err += `the translation broke: ${error instanceof Error ? error.stack ?? error.message : String(error)}\n`;
  } finally {
    callees.done();
    closeSync(input);
    setSystemTime();
  }
  return { out, err, rc, files: left(one.here, began), before, ...(after === undefined ? {} : { after }) };
}

// The kit reads standard input by its number, as the programs it starts do, so the number is pointed at the call's own file.
const libc = dlopen(process.platform === "darwin" ? "libSystem.B.dylib" : "libc.so.6", {
  dup: { args: ["i32"], returns: "i32" },
  dup2: { args: ["i32", "i32"], returns: "i32" },
});
async function withInput<T>(input: number, run: () => Promise<T>): Promise<T> {
  const kept = libc.symbols.dup(0);
  libc.symbols.dup2(input, 0);
  try {
    return await run();
  } finally {
    libc.symbols.dup2(kept, 0);
    closeSync(kept);
  }
}

/** A file, folder or link by its path under the call's folder, and what is so of it. */
interface Left {
  readonly path: string;
  readonly facts: string;
}
function left(root: string, began: number): Left[] {
  const found: Left[] = [];
  const add = (path: string, facts: string): void => { found.push({ path, facts }); };
  const visit = (folder: string): void => {
    for (const name of readdirSync(join(root, folder)).sort()) {
      const path = join(folder, name);
      const facts = lstatSync(join(root, path));
      const mode = (facts.mode & 0o7777).toString(8);
      if (facts.isSymbolicLink()) add(path, `link to ${readlinkSync(join(root, path))}`);
      else if (facts.isDirectory()) {
        add(path, `folder, mode ${mode}`);
        if ((facts.mode & 0o500) === 0o500) visit(path);
      } else if (!facts.isFile()) add(path, "no file, folder or link");
      else if (!path.endsWith(".git/index")) {
        const at = Math.floor(facts.mtimeMs / 1000);
        add(path, `file, mode ${mode}, ${at < began ? `written at ${at}` : "written in the call"}: ${(facts.mode & 0o400) === 0 ? "unreadable" : readText(join(root, path))}`);
      }
    }
  };
  visit("");
  return found;
}

// ---- a callee that is not written, answered by the shell

/** The body the declaring tool gives a function until it is written, with its arguments and its shape. No other body is taken for one. */
const EMPTY = /^export (?:async )?function (\w+)(?:<[^(]*>)?\(st: ([^,)]*)(?:, (.*))?\): (.*) \{\n {2}return unwritten\("\1"\);\n\}$/gm;
export interface Empty {
  readonly name: string;
  /** Whether it writes to standard output as it goes. */
  readonly voice: boolean;
  readonly params: string;
  /** What it answers, without the `Later<…>` of one that waits. */
  readonly shape: string;
  readonly later: boolean;
}
export function emptyBodies(module: string): readonly Empty[] {
  return [...module.matchAll(EMPTY)].map(([, name = "", state = "", params = "", type = ""]) => {
    const [, inner] = /^Later<(.*)>$/.exec(type) ?? [];
    return { name, voice: state.endsWith("Voice"), params, shape: inner ?? type, later: inner !== undefined };
  });
}
/** Every module of the program and the workshop, by the map of functions. */
function programModules(): readonly Module[] {
  const rows = readFileSync(join(ROOT, MAP), "utf8").split("\n").filter((line) => line !== "" && !line.startsWith("#")).slice(1).map((line) => line.split("\t"));
  const found = new Map(rows.map(([shell = "", , module = ""]) => [module, shell]));
  return [...found].filter(([module]) => module.endsWith(".ts")).map(([module, shell]) => ({ module, shell }));
}

/** The fields of the program's state that hold a number, or an empty text while it is not set. */
const NUMBERS: ReadonlySet<string> = new Set([...readFileSync(join(ROOT, "payload/ts/state.ts"), "utf8").matchAll(/(\w+): number \| "";/g)].map(([, name = ""]) => name));
/** What bash keeps for itself in the environment: no call hands it over. */
const BASH_KEEPS: ReadonlySet<string> = new Set(["PWD", "OLDPWD", "SHLVL", "_"]);
/** Variables a callee set and the state has no field for. The next callee finds them, and a subshell's copy of the state holds its own. */
const UNHELD = Symbol("unheld");
type WithUnheld = Shell & Partial<Voice> & { [UNHELD]?: ReadonlyMap<string, unknown> };

/** What stands in for the unwritten callees of a batch of calls, from here to `end`. */
interface Standing<S extends Shell> {
  /** `first` is what the state held as the call began; it is not there while the unit makes the state. */
  readonly begin: (one: Ready<S>, loaded: Loaded, first?: ReadonlyMap<string, unknown>) => void;
  readonly done: () => void;
  readonly end: () => void;
}
type Exports = Record<string, (st: WithUnheld, ...args: readonly unknown[]) => Said | Promise<Said>>;

async function standing<S extends Shell>(unit: Unit<S>, copy: string, batch: string, stoodIn: Set<string>): Promise<Standing<S>> {
  /** The call being compared, the shell as it was before it, and what the state held as it began. */
  let now: { readonly one: Ready<S>; readonly loaded: Loaded; readonly first: ReadonlyMap<string, unknown> | undefined } | undefined;
  /** The libraries whose own lines run now. What one of them needs is loaded before it is done, so the shell is not given it whole. */
  const running: string[] = [];
  /** What a library's own lines did as a state was made. Every state of one start of the shell is made alike, so the shell is asked once. */
  const made = new Map<string, Omit<Heard, "files"> & { readonly loaded: ReadonlySet<string> }>();
  const ends: (() => void)[] = [];
  let starts = 0;

  const answer = (at: Module, exports: Exports, callee: Empty, st: WithUnheld, args: readonly unknown[]): Said => {
    if (now === undefined) return unwritten(callee.name);
    const { one, loaded, first } = now;
    const label = `${at.module} ${callee.name}`;
    const refuse = (why: string): never => {
      throw new Error(`${label} is not written, and the shell cannot answer for it: ${why}`);
    };
    // A state is made from nothing: only what it has loaded by then is there.
    const { load = [], take = [] } = first === undefined ? {} : unit;
    const compared = loaded.from.get(one.name);
    if (one.name === at.shell || compared === at.shell || (compared === CALL && (unit.take ?? []).includes(at.shell) && one.name in exports)) refuse(`${one.name}, which is compared, is of the same module, and a unit writes its own`);
    if (Object.keys(st.standIns).length > 0) refuse(`the shell knows nothing of the functions in \`standIns\`: ${Object.keys(st.standIns).join(", ")}`);
    if (!existsSync(st.PWD)) refuse(`there is no folder ${st.PWD}`);

    // The arguments, by the names the declaration gives them.
    const texts = [...args];
    const feeds = callee.params.startsWith("input: ") ? texts.shift() : undefined;
    const given = /(?:^|, )given: \{/.exec(callee.params);
    const named = given === null ? undefined : texts.splice(callee.params.slice(0, given.index).split(", ").filter((name) => name !== "" && !name.startsWith("input: ")).length, 1)[0];
    while (texts.length > 0 && texts.at(-1) === undefined) texts.pop();
    const text = (value: unknown): string => (typeof value === "string" ? value : refuse(`it is handed ${value === undefined ? "nothing before a text" : `a value of type ${typeof value}`}, and the shell takes texts alone`));

    // The state as the shell holds it: what differs from the first state, and what the call was given by name.
    const same = (name: string, value: unknown): boolean => first === undefined ? valuesOf(value)?.some((one) => one !== "") !== true : first.has(name) && (Object.is(first.get(name), value) || (valuesOf(value) !== undefined && JSON.stringify(valuesOf(value)) === JSON.stringify(valuesOf(first.get(name)))));
    const held = new Map(varsOf(st));
    const vars = Object.fromEntries([
      ...[...(first?.keys() ?? [])].filter((name) => !held.has(name)).map((name) => [name, undefined] as const),
      ...[...held].filter(([name, value]) => (first !== undefined && name in one.vars) || !same(name, value)), ...(st[UNHELD] ?? []),
    ]);
    const env = Object.fromEntries(Object.entries(st.env).filter(([name]) => !BASH_KEEPS.has(name)));
    const own = callee.name === "load";
    const asked: Ready<S> = {
      ...one, n: 0, name: callee.name, here: st.PWD, fill: (words) => words, args: own ? [resolve(copy, at.shell)] : texts.map(text), vars, env, exported: Object.keys(env),
      gone: [...loaded.held.env.keys(), ...Object.keys(one.env)].filter((name) => !(name in env) && !BASH_KEEPS.has(name)),
      said: { named: Object.fromEntries(entriesOf(named).flatMap(([name, value]) => (value === undefined ? [] : [[name, text(value)]]))), options: st.options, ...(first === undefined || one.said.at === undefined ? {} : { at: one.said.at }) },
    };

    // What the script loaded meanwhile is loaded here too, and the callee's own file, which the program holds from the start.
    // A script's functions are taken last, so that no other script's function of that name is the one that answers.
    const isLibrary = (path: string): boolean => LIBRARIES.has(path) || (unit.load ?? []).includes(path);
    const library = isLibrary(at.shell);
    const there: ReadonlySet<string> = first === undefined ? new Set() : loadedFiles(loaded.from);
    const more = [...new Set([...st.loaded, ...(library && !own ? [at.shell] : [])])].filter((path) => !there.has(path) && !load.includes(path) && !take.includes(path) && !running.includes(path));
    const taken = [...take, ...more.filter((path) => !isLibrary(path))];
    const sources: Sources = { self: sourcesOf(unit).self, load: [...load, ...more.filter(isLibrary)], take: library ? taken : [...taken.filter((path) => path !== at.shell), at.shell] };
    const base = join(batch, `callee-${starts++}`);
    if (feeds !== undefined) writeFileSync(`${base}.in`, encode(text(feeds)));
    const input = feeds !== undefined ? quoted(`${base}.in`) : first === undefined ? "/dev/null" : "&0";
    const words = callText(asked, input, own ? "." : `_call_callee ${callee.name}`);
    const key = first === undefined && own ? JSON.stringify([one.start.n, sources, words]) : "";
    const known = made.get(key);
    if (known !== undefined) return takeBack(st, callee, known, known.loaded, refuse);
    const lines = written(copy, batch, base, one.start, sources, [words]);
    if (typeof lines === "string") return refuse(lines);
    const limit = unit.limit ?? LIMIT;
    const ran = answering(base, (said, ...answers) => startSync({ cmd: [one.start.bash, ...lines.words], cwd: batch, env: lines.env, detached: true, stdio: [0, said, said, ...answers], timeout: limit * 1000, killSignal: "SIGKILL" }));
    ends.push(() => { endAll(ran.pid); });
    const after = loadedOf(copy, base, ran.exitedDueToTimeout === true ? endedAfter(limit) : "");
    if (after.fault === undefined && !own && after.from.get(callee.name) !== (library ? at.shell : CALL)) refuse(`${at.shell} of the recorded shell has no such function`);
    const heard = heardOf(asked, after);
    if (typeof heard === "string") return refuse(heard);
    stoodIn.add(label);
    const gained = new Set([...loadedFiles(filesOf(copy, heard.from))].filter((path) => !loadedFiles(after.from).has(path)));
    if (key !== "") made.set(key, { ...heard, loaded: gained });
    return takeBack(st, callee, heard, gained, refuse);
  };

  const loads = new Map<string, (st: State) => void>();
  for (const at of unit.callees ?? programModules()) {
    const path = resolve(ROOT, at.module);
    const empty = emptyBodies(readFileSync(path, "utf8"));
    if (empty.length === 0) continue;
    const exports: Exports = await import(path);
    for (const callee of empty) {
      const spy = spyOn(exports, callee.name).mockImplementation(callee.later ? async (st, ...args) => answer(at, exports, callee, st, args) : (st, ...args) => answer(at, exports, callee, st, args));
      ends.push(() => { spy.mockRestore(); });
      if (callee.name === "load") loads.set(at.shell, (st) => { answer(at, exports, callee, st, []); });
    }
  }
  // The table of the libraries holds each `load` itself, so a new one in the module is not met through it.
  const table = new Map(LIBRARIES);
  const spy = spyOn(LIBRARIES, "get").mockImplementation((path) => {
    const own = loads.get(path) ?? table.get(path);
    return own === undefined ? undefined : (st) => {
      running.push(path);
      try {
        own(st);
      } finally {
        running.pop();
      }
    };
  });
  ends.push(() => { spy.mockRestore(); });
  return {
    begin: (one, loaded, first) => { now = { one, loaded, first }; },
    done: () => { now = undefined; },
    end: () => { for (const end of ends) end(); },
  };
}

/** Puts what the shell's function did to its script into the state, and gives what it answered in the shape its declaration has. */
function takeBack(st: WithUnheld, { shape, voice }: Empty, heard: Omit<Heard, "files">, loaded: ReadonlySet<string>, refuse: (why: string) => never): Said {
  st.err(heard.err);
  if (heard.after === undefined) {
    st.out?.(heard.out);
    return exit(heard.rc);
  }
  const { before, after } = heard;
  if (after.traps.length > 0) refuse(`it set a trap, for ${after.traps.join(" and ")}, whose work is shell`);
  if (loaded.size > 0) st.loaded = new Set([...st.loaded, ...loaded]);
  if (after.PWD !== st.PWD) {
    st.env = { ...st.env, OLDPWD: st.PWD, PWD: after.PWD };
    st.PWD = after.PWD;
  }
  st.IFS = after.IFS;
  setOptions(st, { pipefail: after.options.includes("pipefail"), nounset: after.options.includes("nounset"), noglob: after.options.includes("noglob"), nocasematch: after.options.includes("nocasematch") });

  const exported = moved(before.env, after.env).filter((name) => !BASH_KEEPS.has(name));
  for (const name of exported) {
    const value = after.env.get(name);
    if (typeof value === "string") exportVar(st, name, value);
    else unexport(st, name);
  }
  const fields = new Map(varsOf(st));
  for (const name of new Set([...moved(before.vars, after.vars), ...exported])) {
    const values = valuesOf(after.vars.get(name) ?? after.env.get(name));
    if (fields.has(name) && !isLocaleName(name)) Object.assign(st, { [name]: fieldOf(name, fields.get(name), values, refuse) });
    else if (after.env.has(name) || before.env.has(name) && !after.vars.has(name)) continue;
    else if (isLocaleName(name)) {
      const { [name]: _, ...others } = st.ownLocale;
      st.ownLocale = values?.[0] === undefined ? others : { ...others, [name]: values[0] };
    }
    else st[UNHELD] = new Map([...(st[UNHELD] ?? []), [name, values]]);
  }

  if (/^(?:Prints(?:Status|Sets)<|PrintsStatus$|Answer)/.test(shape)) return { out: heard.out, rc: heard.rc };
  if (shape === "Prints") return heard.out;
  // A function that neither gives a text nor has a voice prints what no caller hears.
  if (voice) st.out?.(heard.out);
  if (/^(?:StatusOnly|SetsStatus|Status)(?:<|$)/.test(shape)) return heard.rc;
  if (shape === "Acts" || shape.startsWith("Sets<")) return undefined;
  return refuse(`it came back, and it is declared as ${shape}`);
}
const entriesOf = (value: unknown): readonly (readonly [string, unknown])[] => (typeof value === "object" && value !== null ? Object.entries(value) : []);
/** A variable of the shell as its field holds it. */
function fieldOf(name: string, was: unknown, values: readonly string[] | undefined, refuse: (why: string) => never): unknown {
  if (Array.isArray(was)) return values ?? [];
  const [text = "", ...rest] = values ?? [];
  if (rest.length > 0) return refuse(`it made ${name} a list, and the state holds a text`);
  if (typeof was !== "number" && !NUMBERS.has(name)) return text;
  if (text === "" && NUMBERS.has(name)) return text;
  return /^-?\d+$/.test(text) ? Number(text) : refuse(`it set ${name} to ${JSON.stringify(text)}, and the state holds a number`);
}

// ---- the comparison

function apart<S extends Shell>(one: Ready<S>, shell: Heard, ts: Heard, leaks: readonly string[]): string[] {
  const found: string[] = [];
  const say = (what: string, right: unknown, mine: unknown): void => {
    if (right !== mine) found.push(...lines(what, right, mine));
  };
  // Every text of the shell's answer goes through `masked`, so a mask that found nothing there is known at the end.
  const met = new Set<RegExp>();
  const masks = (one.said.varies ?? []).map((mask) => ({ mask, every: new RegExp(mask.source, `${mask.flags.replace("g", "")}g`) }));
  const masked = (text: string, ofShell: boolean): string => masks.reduce((now, { mask, every }) => now.replace(every, () => {
    if (ofShell) met.add(mask);
    return "*";
  }), text);

  say("printed", masked(shell.out, true), masked(ts.out, false));
  const tools = one.said.tools ?? [];
  const words = shell.err.split(/(?<=\n)/);
  for (const tool of tools) if (!words.some((line) => line.includes(tool))) found.push(`no line of the shell's standard error holds ${JSON.stringify(tool)}, which \`tools\` names`);
  say("standard error", masked(words.filter((line) => !tools.some((tool) => line.includes(tool))).join(""), true), masked(ts.err, false));
  say("status", shell.rc, ts.rc);
  if (!one.name.includes("/")) say("how it ended", shell.after === undefined ? "it ended the script" : "it came back", ts.after === undefined ? "it ended the script" : "it came back");

  // Two paths may be one once they are masked: what is so of each is put together.
  const byPath = (files: readonly Left[], ofShell: boolean): ReadonlyMap<string, string> => {
    const all = new Map<string, string[]>();
    for (const { path, facts } of files) all.set(masked(path, ofShell), [...(all.get(masked(path, ofShell)) ?? []), masked(facts, ofShell)]);
    return new Map([...all].map(([path, facts]) => [path, facts.sort().join("\n")]));
  };
  const [right, mine] = [byPath(shell.files, true), byPath(ts.files, false)];
  for (const path of [...new Set([...right.keys(), ...mine.keys()])].sort()) say(`${path}, as it was left`, right.get(path), mine.get(path));

  if (shell.after !== undefined && ts.after !== undefined) {
    say("the folder it is in", masked(shell.after.PWD, true), masked(ts.after.PWD, false));
    say("IFS", shell.after.IFS, ts.after.IFS);
    say("options", shell.after.options.join(" "), ts.after.options.join(" "));
    say("traps", shell.after.traps.join(" "), ts.after.traps.join(" "));
    const values = (value: unknown, ofShell: boolean): readonly string[] | undefined => valuesOf(value)?.map((text) => masked(text, ofShell));
    for (const name of changed(shell.before.env, shell.after.env, ts.before.env, ts.after.env)) {
      if (BASH_KEEPS.has(name)) continue;
      say(`exported ${name}`, values(shell.after.env.get(name), true)?.[0], values(ts.after.env.get(name), false)?.[0]);
    }
    for (const name of changed(shell.before.vars, shell.after.vars, ts.before.vars, ts.after.vars)) {
      const held = values(shell.after.vars.get(name), true);
      if (!ts.after.vars.has(name) && !ts.before.vars.has(name) && !isLocaleName(name)) {
        if (!leaks.includes(name)) found.push(`the shell set ${name} to ${shown(held)}, and the state has no such field: name it in \`leaks\` where nothing reads it`);
        continue;
      }
      const field = ts.after.vars.get(name);
      const own = values(field, false);
      if (field !== undefined && own === undefined) found.push(`${name}: the state holds a value the shell cannot: ${typeof field}`);
      else if (!sameValue(held, field, own)) {
        const began = [shell.before.vars.get(name), ts.before.vars.get(name)].map((value) => shown(valuesOf(value)));
        found.push(...lines(name, held, own), ...(began[0] === began[1] ? [] : [`  it began as ${began[0]} in the shell and ${began[1]} in the translation`]));
      }
    }
  }
  for (const { mask } of masks) if (!met.has(mask)) found.push(`${String(mask)}, which \`varies\` names, is nowhere in the shell's answer`);
  return found;
}

function isLocaleName(name: string): name is LocaleName {
  return name === "LC_ALL" || name === "LC_COLLATE" || name === "LC_CTYPE" || name === "LC_TIME" || name === "LANG";
}
/** The names whose value either side changed. */
function changed(...[rightBefore, rightAfter, mineBefore, mineAfter]: readonly [ReadonlyMap<string, unknown>, ReadonlyMap<string, unknown>, ReadonlyMap<string, unknown>, ReadonlyMap<string, unknown>]): readonly string[] {
  return [...new Set([...moved(rightBefore, rightAfter), ...moved(mineBefore, mineAfter)])].sort();
}
function moved(before: ReadonlyMap<string, unknown>, after: ReadonlyMap<string, unknown>): readonly string[] {
  return [...new Set([...before.keys(), ...after.keys()])].filter((name) => JSON.stringify(valuesOf(before.get(name))) !== JSON.stringify(valuesOf(after.get(name))));
}
/** An empty text, or an empty list, is what a field of that type holds for a variable that is unset. */
function sameValue(held: readonly string[] | undefined, field: unknown, own: readonly string[] | undefined): boolean {
  if (own === undefined) return held === undefined;
  if (Array.isArray(field) || held !== undefined) return JSON.stringify(held ?? []) === JSON.stringify(own);
  return own[0] === "";
}

function lines(what: string, right: unknown, mine: unknown): string[] {
  const [one, other] = [shown(right), shown(mine)];
  let same = 0;
  while (same < one.length && one[same] === other[same]) same += 1;
  return [`${what}:`, `  shell       ${around(one, same)}`, `  translation ${around(other, same)}`];
}
/** A long text from shortly before the place where the two part. */
function around(text: string, at: number): string {
  const from = text.length <= 400 ? 0 : Math.max(at - 80, 0);
  return `${from > 0 ? "…" : ""}${text.slice(from, from + 400)}${text.length > from + 400 ? "…" : ""}`;
}
function shown(value: unknown): string {
  return JSON.stringify(value) ?? "not there";
}
