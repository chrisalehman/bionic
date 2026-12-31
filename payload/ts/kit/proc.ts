// Other programs: run, started beside this one, waited for and signalled. A module never names `process`.
import { dlopen } from "bun:ffi";
import { spawn, spawnSync } from "node:child_process";
import { randomBytes, randomInt } from "node:crypto";
import { accessSync, closeSync, constants, fstatSync, openSync, readFileSync, readSync, statSync, unlinkSync, writeSync } from "node:fs";
import { constants as system } from "node:os";
import { isAbsolute, resolve } from "node:path/posix";
import type { Answer, BashVersion, LocaleName, Shell, TrapName, Voice } from "../shapes.ts";
import { atLeast, CRASH, during, exit, ok, orSignal, trap } from "./codes.ts";
import { codeOf } from "./fs.ts";
import { endProcess, streamOf } from "./out.ts";
import { decode, encode } from "./text.ts";

export type Signal = Exclude<TrapName, "EXIT"> | "KILL" | "STOP" | "CONT";
type Write = (text: string) => void;
interface Path {
  readonly file: string;
  readonly append?: boolean;
}

/** How a program is run. A field left out is what the shell does with no redirection. */
export interface RunOptions {
  /** `VAR=x cmd`: names given for this one run. */
  readonly env?: Readonly<Record<string, string>>;
  /** `env -u VAR cmd` */
  readonly unset?: readonly string[];
  /** `( cd <dir> && cmd )`: where the folder cannot be entered nothing is run, and the status is 1. */
  readonly cwd?: string;
  /** Standard input: a text, a file, `/dev/null`, or this program's own, which is what a program gets when nothing is said. */
  readonly input?: { readonly text: string } | { readonly file: string } | "null" | "own";
  /** `2>/dev/null` is "null", `2>&1` is "out", `2>file` is a file; left out it is this program's standard error. */
  readonly err?: "null" | "out" | Path;
  /** A limit in seconds. At it the program and its group are sent TERM, then KILL, and the status is 124. */
  readonly within?: number;
}
/** `>/dev/null` is "null" and `>file` a file; left out it is this program's standard output. */
export interface ThroughOptions extends RunOptions {
  readonly out?: "null" | Path;
}

// ---- finding a program

/** What bash looks through when no PATH is set. */
const NO_PATH = { older: "/usr/gnu/bin:/usr/local/bin:/bin:/usr/bin:.", later: "/usr/local/bin:/usr/local/sbin:/usr/bin:/usr/sbin:/bin:/sbin:." };

function isFolder(path: string): boolean {
  try {
    return statSync(path).isDirectory();
  } catch {
    return false;
  }
}
/** Whether a path is a file that can be run, a file that cannot, or no file. */
function runs(path: string): "yes" | "no" | "none" {
  try {
    if (!statSync(path).isFile()) return "none";
  } catch {
    return "none";
  }
  try {
    accessSync(path, constants.X_OK);
    return "yes";
  } catch {
    return "no";
  }
}
/** Where a program is, as bash would write it, and the status it gives at once where it is not there or cannot be run. */
function find(bash: BashVersion, path: string | undefined, folder: string, name: string): { readonly at: string; readonly rc?: 126 } | { readonly rc: 126 | 127 } {
  const from = (at: string): string => (isAbsolute(at) ? at : `${folder}/${at}`);
  if (name === "") return { rc: 127 };
  if (name.includes("/")) {
    const found = runs(from(name));
    if (found === "yes") return { at: name };
    return { rc: found === "no" || isFolder(from(name)) ? 126 : 127 };
  }
  let closed: string | undefined;
  for (const dir of (path ?? (atLeast(bash, 4, 0) ? NO_PATH.later : NO_PATH.older)).split(":")) {
    const at = `${dir === "" ? "." : dir}${dir.endsWith("/") ? "" : "/"}${name}`;
    const found = runs(from(at));
    if (found === "yes") return { at };
    if (found === "no") closed ??= at;
  }
  return closed === undefined ? { rc: 127 } : { at: closed, rc: 126 };
}

/** `command -v <name> >/dev/null` for a program. `declare -F` and `command -v` of a function of the script ask `st.loaded`. */
export function hasProgram(st: Shell, name: string): boolean {
  return ok(which(st, name));
}
/** `command -v <name>`: its path and a newline, or an empty text and status 1. A file on PATH that cannot be run is told where no other is there, as bash tells it. It is asked for programs: a word of the shell itself is not known. */
export function which(st: Shell, name: string): Answer<0 | 1> {
  const found = find(st.bash, st.env["PATH"], st.PWD, name);
  return "at" in found ? { out: `${found.at}\n`, rc: 0 } : { out: "", rc: 1 };
}

// ---- getting one ready

/** Where a stream goes: as the options say, to a writer of the state, or kept. */
type Place = "keep" | "null" | "out" | Path | Write;
interface Wants {
  readonly out: Place;
  readonly err: Place;
  readonly input: NonNullable<RunOptions["input"]>;
  /** `&` with no `set -m`: INT and QUIT do not reach it. */
  readonly deaf?: boolean;
  /** What `exec` sends elsewhere, in the shell's own form. */
  readonly tail?: string;
  /** One more file, given to it as stream 3. */
  readonly more?: number;
}
interface Ready {
  readonly file: string;
  /** The word it finds as its own name. */
  readonly name: string;
  readonly args: readonly string[];
  readonly env: Readonly<Record<string, string>>;
  readonly folder: string;
  readonly stdio: ("ignore" | "pipe" | number)[];
  readonly input: Uint8Array | undefined;
  /** Who takes the text of a stream that this program reads; undefined where it is kept, or not read. */
  readonly takers: { readonly out: Write | undefined; readonly err: Write | undefined };
  /** Lets go of the files opened for it. */
  readonly close: () => void;
}

/** A word that sh reads back as it was. */
const quoted = (word: string): string => `'${word.replaceAll("'", "'\\''")}'`;

/**
 * The words that start a program by way of sh, which then gives its place up to it, so its id and its environment are what
 * they would have been. It is the way to what a call of the system cannot ask for: one stream joined to another, signals
 * that are not heard, a limit, and a word that holds bytes which are no text. An argument is text, so those are written in
 * it as numbers, and sh makes them bytes again.
 */
function bySh(words: readonly string[], how: { readonly joined: boolean; readonly deaf: boolean; readonly tail: string; readonly within: number | undefined; readonly first?: string }): readonly string[] {
  const lines = [how.first ?? ""];
  const plain = words.every((word) => word.isWellFormed());
  if (!plain) {
    lines.push("set --");
    for (const word of words) {
      const numbers = [...encode(word)].map((byte) => `\\${byte.toString(8).padStart(3, "0")}`).join("");
      lines.push(`_bionic_w=$(printf '${numbers}.')`, `set -- "$@" "\${_bionic_w%.}"`);
    }
    lines.push("unset _bionic_w");
  }
  if (how.deaf) lines.push("trap '' INT QUIT");
  const joined = how.joined ? " 2>&1" : "";
  if (how.within === undefined) lines.push(`exec "$@"${joined}${how.tail}`);
  // Sh leads the group, so its id is the group's. The part beside it waits for the limit; it is deaf to the TERM that it
  // then sends, and stays to send KILL to whoever was deaf to it too.
  else lines.push(`exec 9>&2 2>/dev/null
_bionic_late=
trap _bionic_late=1 TERM
( trap '' TERM; trap 'kill -KILL $!; exit' HUP; sleep ${how.within} & wait $!; trap '' HUP; kill -TERM -$$; sleep 1; kill -KILL -$$ ) </dev/null >/dev/null 9>&- &
_bionic_w=$!
"$@" ${how.joined ? "2>&1" : "2>&9"} 9>&-
_bionic_rc=$?
kill -HUP $_bionic_w
[ -z "$_bionic_late" ] || _bionic_rc=124
exit $_bionic_rc`);
  return ["-c", lines.join("\n"), "sh", ...(plain ? words : [])];
}

const SH = "/bin/sh";
/** Every file, name and word a program needs, or the status the shell gives when it cannot be started. The files are opened first, as the shell does. */
function ready(st: Shell, given: readonly string[], options: RunOptions, wants: Wants): Ready | number {
  // No variable of the shell can hold a NUL byte.
  const words = given.map((word) => word.replaceAll("\0", ""));
  const opened: number[] = [];
  const close = (): void => { for (const fd of opened) closeSync(fd); };
  const open = (path: string, flags: string): number | undefined => {
    try {
      const fd = openSync(resolve(st.PWD, path), flags, 0o666);
      opened.push(fd);
      return fd;
    } catch {
      return undefined;
    }
  };
  type Stream = Ready["stdio"][number];
  const place = (to: Exclude<Place, "out">): { readonly stream: Stream | undefined; readonly taker?: Write } => {
    if (to === "keep") return { stream: "pipe" };
    if (to === "null") return { stream: "ignore" };
    if (typeof to === "object") return { stream: open(to.file, to.append === true ? "a" : "w") };
    const at = streamOf(to);
    return at === undefined ? { stream: "pipe", taker: to } : { stream: at === "null" ? "ignore" : at };
  };
  const failed = (rc: number): number => { close(); return rc; };

  const input: Stream | undefined = wants.input === "null" ? "ignore" : wants.input === "own" ? 0 : "text" in wants.input ? "pipe" : open(wants.input.file, "r");
  const out = place(wants.out === "out" ? "keep" : wants.out);
  // A stream sent where the other goes, by name or because one writer takes both, must be the very same stream, or what
  // the program says would lose its order.
  let joined = false;
  let err: ReturnType<typeof place>;
  if (wants.err === "out" || (typeof wants.err === "function" && wants.err === wants.out)) {
    joined = out.stream === "pipe";
    err = { stream: joined ? "ignore" : out.stream };
  } else {
    err = place(wants.err);
  }
  if (input === undefined || out.stream === undefined || err.stream === undefined) return failed(1);

  const folder = options.cwd === undefined ? st.PWD : resolve(st.PWD, options.cwd);
  const there = isFolder(folder);
  if (options.cwd !== undefined && !there) return failed(1);
  const env: Record<string, string> = { ...st.env, PWD: folder };
  if (options.cwd !== undefined) env["OLDPWD"] = st.PWD;
  for (const name of options.unset ?? []) delete env[name];
  Object.assign(env, options.env);

  const [name = ""] = words;
  const found = find(st.bash, env["PATH"], folder, name);
  if (!("at" in found)) return failed(found.rc);
  if (found.rc !== undefined) return failed(found.rc);
  env["_"] = found.at;
  const helped = joined || wants.deaf === true || wants.tail !== undefined || options.within !== undefined || !words.every((word) => word.isWellFormed());
  return {
    ...(helped
      ? { file: SH, name: "sh", args: bySh(words, { joined, deaf: wants.deaf === true, tail: wants.tail ?? "", within: options.within }) }
      : { file: isAbsolute(found.at) ? found.at : `${folder}/${found.at}`, name, args: words.slice(1) }),
    env,
    // Where the script's folder was removed under it, a program still starts, and finds nothing where it stands.
    folder: there ? folder : "/",
    stdio: [input, out.stream, err.stream, ...(wants.more === undefined ? [] : [wants.more])],
    input: typeof wants.input === "object" && "text" in wants.input ? encode(wants.input.text) : undefined,
    takers: { out: out.taker, err: err.taker },
    close,
  };
}
/** The same program, run by bash: a file with no first line that names its program is a script of the shell that starts it. */
function byBash(st: Shell, one: Ready): Ready {
  const bash = atLeast(st.bash, 4, 0) ? find(st.bash, st.env["PATH"], st.PWD, "bash") : { at: "/bin/bash" };
  const at = "at" in bash ? bash.at : "/bin/bash";
  return { ...one, file: isAbsolute(at) ? at : `${st.PWD}/${at}`, name: "bash", args: [one.file, ...one.args] };
}
function statusOf(code: number | null, signal: NodeJS.Signals | null): number {
  return code ?? 128 + (signal === null ? 0 : system.signals[signal]);
}

// ---- running one, and waiting for its end

function runReady(st: Shell, one: Ready | number, within?: number): Answer {
  if (typeof one === "number") return { out: "", rc: one };
  const how = {
    argv0: one.name, cwd: one.folder, env: { ...one.env }, stdio: one.stdio, maxBuffer: Infinity, detached: within !== undefined,
    ...(one.input === undefined ? {} : { input: one.input }),
  };
  let ran = spawnSync(one.file, one.args, how);
  if (codeOf(ran.error) === "ENOEXEC") {
    const again = byBash(st, one);
    ran = spawnSync(again.file, again.args, { ...how, argv0: again.name });
  }
  one.close();
  const text = (bytes: Uint8Array | null | undefined): string => (bytes === null || bytes === undefined ? "" : decode(bytes));
  const out = text(ran.stdout);
  if (one.takers.out !== undefined && out !== "") one.takers.out(out);
  const err = text(ran.stderr);
  if (one.takers.err !== undefined && err !== "") one.takers.err(err);
  if (ran.pid === 0 || (ran.status === null && ran.signal === null)) return { out: "", rc: 126 };
  return { out: one.takers.out === undefined ? out : "", rc: within !== undefined && ran.signal === "SIGKILL" ? 124 : statusOf(ran.status, ran.signal) };
}

/** `$( cmd … )` and `cmd … | …`: its standard output caught whole. A program that is not there is status 127, one ended by a signal is 128 and its number. */
export function run(st: Shell, words: readonly string[], options: RunOptions = {}): Answer {
  return runReady(st, ready(st, words, options, { out: "keep", err: options.err ?? st.err, input: options.input ?? "own" }), options.within);
}

/** `cmd …` with its output written straight on; `>/dev/null` is "null" and `>file` a file. */
export function runThrough(st: Shell & Voice, words: readonly string[], options: ThroughOptions = {}): number {
  return runReady(st, ready(st, words, options, { out: options.out ?? st.out, err: options.err ?? st.err, input: options.input ?? "own" }), options.within).rc;
}

/**
 * `exec cmd …`: the program takes this one's place, so nothing after it runs and no EXIT trap does; in a subshell it takes
 * the subshell's. A name that PATH does not lead to ends the script with 127, its EXIT trap run; under bash 3.2 that is 0
 * where such a trap is set. A file that cannot be run ends it with 126 and no trap, and so does a path where nothing is,
 * with 127 from bash 4 on. Where a file for a stream cannot be opened, or the folder entered, the script goes on, with 1.
 */
export function replaceProcess(st: Shell & Voice, words: readonly string[], options: ThroughOptions = {}): 1 {
  const wants = { out: options.out ?? st.out, err: options.err ?? st.err, input: options.input ?? "own" };
  const tail = st.subshell || options.within !== undefined ? undefined : tailOf(st, wants);
  const one = ready(st, words, options, { ...wants, ...(tail === undefined || tail === "" ? {} : { tail }) });
  if (one === 1) return 1;
  if (typeof one === "number") {
    const early = !atLeast(st.bash, 4, 0);
    if (one === 127 && words[0]?.includes("/") !== true) return exit(early && st.traps.EXIT !== undefined ? 0 : 127);
    trap(st, "EXIT", undefined);
    return exit(early ? 126 : one);
  }
  if (tail !== undefined) {
    one.close();
    // This process ignores SIGPIPE, and the program would go on ignoring it. A signal that is caught goes back to what the
    // system does with it when a program takes another's place.
    process.on("SIGPIPE", () => {});
    process.chdir(one.folder);
    for (const it of [one, byBash(st, one)]) {
      try {
        process.execve?.(it.file, [it.name, ...it.args], { ...it.env });
      } catch (error) {
        if (codeOf(error) !== "ENOEXEC") break;
      }
    }
  }
  const { rc } = runReady(st, tail === undefined ? one : ready(st, words, options, wants), options.within);
  trap(st, "EXIT", undefined);
  return exit(rc);
}
/** What an `exec` sends elsewhere, as sh reads it; undefined where only this program can take the text, or give it. */
function tailOf(st: Shell, wants: Pick<Wants, "out" | "err" | "input">): string | undefined {
  const file = (path: Path): string => `${path.append === true ? ">>" : ">"}${quoted(resolve(st.PWD, path.file))}`;
  const stream = (n: 1 | 2, to: Place): string | undefined => {
    if (to === "null") return ` ${n}>/dev/null`;
    if (to === "out") return ` ${n}>&1`;
    if (typeof to === "object") return ` ${n}${file(to)}`;
    const at = to === "keep" ? undefined : streamOf(to);
    if (at === "null") return ` ${n}>/dev/null`;
    return at === undefined ? undefined : at === n ? "" : ` ${n}>&${at}`;
  };
  const [out, err] = [stream(1, wants.out), stream(2, wants.err)];
  if (out === undefined || err === undefined || (out === " 1>&2" && err === " 2>&1")) return undefined;
  if (typeof wants.input === "object" && "text" in wants.input) return undefined;
  return `${wants.input === "own" ? "" : wants.input === "null" ? " </dev/null" : ` <${quoted(resolve(st.PWD, wants.input.file))}`}${out}${err}`;
}

// ---- programs beside this one

/** A program started beside this one: `cmd … &`, with `$!` as its `pid`. */
export interface Job {
  readonly pid: number;
}
/** Standard input left out is `/dev/null`, as for `cmd &`, and with `group` this program's own, as under `set -m`. */
export interface StartOptions extends Omit<RunOptions, "within"> {
  /** `keep`: held for `waitFor`, which is `<( cmd … )`. */
  readonly out?: "null" | "keep" | Path;
  /** `set -m`: the job leads a process group of its own, so a signal to `-pid` reaches all it started. It leads a session too, which the shell's does not. */
  readonly group?: boolean;
}
interface Held {
  /** What a signal is sent to: the job, or the group it leads. Undefined once nothing of it is left, since the system gives the number to another program then. */
  reach: number | undefined;
  /** Its status once it has ended. */
  rc: number | undefined;
  readonly gone: Promise<void>;
  /** With all it printed, once nobody can print more. */
  readonly done: Promise<Answer>;
}
const jobs = new WeakMap<Job, Held>();

function startReady(st: Shell, one: Ready | number, group: boolean): Job {
  if (typeof one === "number") {
    // The shell had made a process before it found that it could not go on, so there is one to wait for.
    const failed = ready(st, [SH, "-c", `exit ${one}`], {}, { out: "null", err: "null", input: "null" });
    if (typeof failed === "number") throw new Error(`${SH} cannot be started`);
    return startReady(st, failed, group);
  }
  const start = (it: Ready): ReturnType<typeof spawn> => spawn(it.file, it.args, { argv0: it.name, cwd: it.folder, env: { ...it.env }, stdio: it.stdio, detached: group });
  let child = start(one);
  child.on("error", () => {});
  if (child.pid === undefined) {
    child = start(byBash(st, one));
    child.on("error", () => {});
  }
  one.close();
  if (child.pid === undefined) return startReady(st, 126, group);
  const parts: Uint8Array[] = [];
  const { takers } = one;
  child.stdout?.on("data", (part: Buffer) => { if (takers.out === undefined) parts.push(part); else takers.out(decode(part)); });
  child.stderr?.on("data", (part: Buffer) => { takers.err?.(decode(part)); });
  child.stdin?.on("error", () => {}); // one that ended before it read all of its input
  child.stdin?.end(one.input);

  const { pid } = child;
  const held: Held = {
    reach: group ? -pid : pid,
    rc: undefined,
    gone: new Promise((resolve) => {
      child.on("exit", (code, signal) => {
        held.rc = statusOf(code, signal);
        // The number of a group is kept from others while one program is in it.
        if (!group || !isAlive(-pid)) held.reach = undefined;
        resolve();
      });
    }),
    done: new Promise((resolve) => { child.on("close", (code, signal) => { resolve({ out: decode(Buffer.concat(parts)), rc: statusOf(code, signal) }); }); }),
  };
  const job = { pid };
  jobs.set(job, held);
  return job;
}

export function start(st: Shell & Voice, words: readonly string[], options: StartOptions = {}): Job {
  return startReady(st, ready(st, words, options, wantsOf(st, options)), options.group === true);
}
function wantsOf(st: Shell & Voice, options: StartOptions): Wants {
  const group = options.group === true;
  return { out: options.out ?? st.out, err: options.err ?? st.err, input: options.input ?? (group ? "own" : "null"), deaf: !group };
}

/** The first word of a program started by `startPart`. */
export const PART = "--part";
/** The stream a part finds its state on. */
const STATE = 3;

/**
 * `f … &`, `( … ) &` and `exec 3< <( f … )` for a function: a program cannot split in two, so it starts itself again on
 * that function, named in the entry's table of parts, with a copy of the state. What it sets is lost, as in the shell.
 * The words after `PART` are those a launcher gives: the part's name, a `$0`, which is empty, the version of bash, the
 * parent of the script where the state knows it, the arguments. A stand-in is a function and cannot be handed over, so a part started while one is set is a fault.
 */
export function startPart(st: Shell & Voice, part: string, args: readonly string[], options: StartOptions = {}): Job {
  const [standIn] = Object.keys(st.standIns);
  if (standIn !== undefined) throw new Error(`the part '${part}' was started while '${standIn}' stands in the place of a function, which cannot be handed over`);
  // A built program stands in no file of its own; one run from its source is Bun, handed that source.
  const [, source = ""] = process.argv;
  const self = source.startsWith("/$bunfs/") ? [process.execPath] : [process.execPath, source];
  const words = [...self, PART, part, "", `${st.bash.major}.${st.bash.minor}`, ...("ppid" in st ? [String(st.ppid)] : []), ...args];
  const env: Record<string, string> = { ...st.env };
  for (const name of options.unset ?? []) delete env[name];
  const state = { ...st, env: { ...env, ...options.env }, PWD: options.cwd === undefined ? st.PWD : resolve(st.PWD, options.cwd) };
  const more = handedOver(st, JSON.stringify(Object.entries(state).filter(([name]) => !OWN.has(name)).map(([name, value]) => [name, packed(name, value)])));
  try {
    return startReady(st, ready(st, words, options, { ...wantsOf(st, options), more }), options.group === true);
  } finally {
    closeSync(more);
  }
}
/** What a part has of its own: its streams, no traps and no stand-ins, and its place as no subshell. */
const OWN: ReadonlySet<string> = new Set(["out", "err", "traps", "standIns", "subshell"]);

/** An open file that holds `text` and has no name any more, so nothing of it is left whoever ends first. */
function handedOver(st: Shell, text: string): number {
  const path = `${st.env["TMPDIR"] || "/tmp"}/bionic-part.${process.pid}.${randomHex(8)}`;
  const fd = openSync(resolve(st.PWD, path), "wx+", 0o600);
  unlinkSync(resolve(st.PWD, path));
  const bytes = encode(text);
  for (let at = 0; at < bytes.length;) at += writeSync(fd, bytes, at);
  return fd;
}

/** Plain data as JSON can say it: a list, a map, a set and what JSON has no word for each stand under a letter. */
type Packed = string | boolean | null | number | readonly ["list" | "set", readonly Packed[]] | readonly ["map" | "record", readonly (readonly [Packed, Packed])[]] | readonly ["unset"] | readonly ["number", string];
function packed(name: string, value: unknown): Packed {
  const inside = (one: unknown): Packed => packed(name, one);
  if (value === undefined) return ["unset"];
  if (value === null || typeof value === "string" || typeof value === "boolean") return value;
  if (typeof value === "number") return Number.isFinite(value) ? value : ["number", String(value)];
  if (Array.isArray(value)) return ["list", value.map(inside)];
  if (value instanceof Set) return ["set", [...value].map(inside)];
  if (value instanceof Map) return ["map", [...value].map(([key, one]) => [inside(key), inside(one)])];
  if (typeof value === "object" && value.constructor === Object) return ["record", Object.entries(value).map(([key, one]) => [key, inside(one)])];
  throw new Error(`the state's '${name}' holds ${typeof value === "function" ? "a function" : "no plain data"}, which cannot be handed over to a part`);
}
function unpacked(value: Packed): unknown {
  if (value === null || typeof value !== "object") return value;
  switch (value[0]) {
    case "unset": return undefined;
    case "number": return Number(value[1]);
    case "list": return value[1].map(unpacked);
    case "set": return new Set(value[1].map(unpacked));
    case "map": return new Map(value[1].map(([key, one]) => [unpacked(key), unpacked(one)]));
    case "record": return Object.fromEntries(value[1].map(([key, one]) => [String(key), unpacked(one)]));
  }
}

/** In a program started by `startPart`: the state it was handed, over the one it starts with. */
export function partOf<S extends Shell & Voice>(st: S): S {
  try {
    const bytes = new Uint8Array(fstatSync(STATE).size);
    for (let at = 0; at < bytes.length;) {
      const n = readSync(STATE, bytes, at, bytes.length - at, at);
      if (n === 0) throw new Error("it is cut short");
      at += n;
    }
    closeSync(STATE);
    const state = JSON.parse(decode(bytes)) as readonly (readonly [string, Packed])[];
    return { ...st, ...Object.fromEntries(state.map(([name, value]) => [name, unpacked(value)])) };
  } catch (error) {
    st.err(`bionic: a part was started with no state: ${String(error)}\n`);
    return endProcess(CRASH);
  }
}

/**
 * `detach_start` and `nohup`: a session of its own, standard input closed, both streams to `log`, its id written to
 * `<log>.pid` before it begins. It outlives this program. Undefined when it could not be started; a program that is not
 * there is started and ends at once, as the shell's did.
 */
export function startDetached(st: Shell, words: readonly string[], log: string, options: { readonly unset?: readonly string[] } = {}): Job | undefined {
  const path = resolve(st.PWD, log);
  const note = `printf '%s\\n' "$$" > ${quoted(`${path}.pid`)} || exit 5`;
  const one = ready(st, [SH], options, { out: { file: path, append: true }, err: "out", input: "null" });
  if (typeof one === "number") return undefined;
  const job = startReady(st, { ...one, name: "sh", args: bySh(words, { joined: false, deaf: false, tail: "", within: undefined, first: note }) }, true);
  for (let tries = 0; tries < 1000; tries += 1) {
    try {
      if (readFileSync(`${path}.pid`, "utf8") === `${job.pid}\n`) return job;
    } catch {
      // Not written yet.
    }
    sleep(0.01);
  }
  return undefined;
}

// ---- waiting

/** `wait <pid>`: its status, and what it printed where that was kept; 127 for one this program did not start. A signal with a trap ends the wait at once with 128 and its number, after the trap ran, and the job can be waited for again. */
export async function waitFor(st: Shell, job: Job): Promise<Answer> {
  const held = jobs.get(job);
  if (held === undefined) return { out: "", rc: 127 };
  const got = await orSignal(st, "wait", held.done);
  return "value" in got ? got.value : { out: "", rc: got.signal };
}
/** `kill -0 $! || …` for a job of this program: its status when it has ended, undefined while it runs. */
export async function ended(job: Job): Promise<number | undefined> {
  await after(0).done; // the system tells of an end between two steps
  const held = jobs.get(job);
  if (held !== undefined) return held.rc;
  return isAlive(job.pid) ? undefined : 127;
}
/** The hand-made time limits: waits for the job, and at the limit ends it, or the group it leads, with TERM and then KILL and gives undefined. What has ended by itself is sent nothing, also where a program it started still holds its output. A trap whose signal comes meanwhile runs, and the wait goes on. */
export async function withDeadline(st: Shell, job: Job, seconds: number): Promise<Answer | undefined> {
  const held = jobs.get(job);
  if (held === undefined) return { out: "", rc: 127 };
  const limit = after(seconds);
  const first = Promise.race([held.done, limit.done.then(() => undefined)]);
  try {
    for (;;) {
      const got = await orSignal(st, "wait", first);
      if (!("value" in got)) continue;
      if (got.value !== undefined) return got.value;
      break;
    }
  } finally {
    limit.drop();
  }
  const left = (): number | undefined => {
    if (held.rc !== undefined && held.reach !== undefined && !isAlive(held.reach)) held.reach = undefined;
    return held.reach;
  };
  const end = (name: Signal): void => {
    const reach = left();
    if (reach !== undefined) signal(name, reach);
  };
  end("TERM");
  for (let tries = 0; tries < 20 && left() !== undefined; tries += 1) await after(0.05).done;
  end("KILL");
  await held.gone;
  return undefined;
}
function after(seconds: number): { readonly done: Promise<void>; readonly drop: () => void } {
  let timer: NodeJS.Timeout | undefined;
  return { done: new Promise((resolve) => { timer = setTimeout(resolve, seconds * 1000); }), drop: () => { clearTimeout(timer); } };
}
/** `sleep <seconds>` in a script that has a trap, and in a loop that watches a job: a trap whose signal comes meanwhile runs at its end, as after the shell's `sleep`. */
export async function pause(st: Shell, seconds: number): Promise<void> {
  const end = after(seconds);
  try {
    await orSignal(st, "sleep", end.done);
  } finally {
    end.drop();
  }
}
/** `sleep <seconds>` where no trap is set and no job is watched: a short wait for a lock. */
export function sleep(seconds: number): void {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, seconds * 1000);
}

// ---- processes

/** `kill -<signal> <pid> 2>/dev/null`: a negative number is a process group. Every process, and this program's own group by a pid of nothing, is never what a line of the shell means, so it is a fault. */
export function signal(signal: Signal, pid: number): 0 | 1 {
  if (pid === 0 || pid === -1) throw new Error(`${signal} was not sent to ${pid}, which is every process or this program's own group`);
  try {
    process.kill(pid, `SIG${signal}`);
    return 0;
  } catch {
    return 1;
  }
}
/** `kill -0 <pid> 2>/dev/null`: true while a process has that id and may be signalled. */
export function isAlive(pid: number): boolean {
  try {
    return process.kill(pid, 0);
  } catch {
    return false;
  }
}

/** One row of ps. Only the last column may hold spaces, but for a start, which is five words. */
function rowOf(columns: readonly string[], line: string): readonly string[] {
  let rest = line;
  return columns.map((column, i) => {
    rest = rest.trimStart();
    if (i === columns.length - 1) return rest.trimEnd();
    const size = (column === "lstart" ? /^(?:\S+\s+){4}\S+/ : /^\S+/).exec(rest)?.[0].length ?? 0;
    const text = rest.slice(0, size);
    rest = rest.slice(size);
    return text;
  });
}
function ps(st: Shell, columns: readonly string[], who: readonly string[], options: RunOptions = {}): readonly (readonly string[])[] {
  const loose = columns.slice(0, -1).find((column) => column === "command" || column === "comm" || column === "args");
  if (loose !== undefined) throw new Error(`the column '${loose}' of ps holds spaces, so it must be the last`);
  const said = run(st, ["ps", ...who, ...columns.flatMap((column) => ["-o", `${column}=`])], { err: "null", ...options });
  return said.out.split("\n").filter((line) => line.trim() !== "").map((line) => rowOf(columns, line));
}
/** `ps -o <column>= -o … -p <pid>`: the columns in their order, with no blanks round them; undefined when there is no such process. `wide` is `-ww`, a command that no terminal's width cuts. */
export function processInfo(st: Shell, pid: number, columns: readonly string[], wide = false): readonly string[] | undefined {
  return ps(st, columns, [...(wide ? ["-ww"] : []), "-p", String(pid)])[0];
}
/** `ps -A -o <column>= -o …`: a row for each process. */
export function allProcesses(st: Shell, columns: readonly string[]): readonly (readonly string[])[] {
  return ps(st, columns, ["-A"]);
}
/** `LC_ALL=C TZ=UTC0 ps -o lstart= -p <pid>`, each run of spaces made one: what tells a holder from a later process of the same id. */
export function startOf(st: Shell, pid: number): string {
  return (ps(st, ["lstart"], ["-p", String(pid)], { env: { LC_ALL: "C", TZ: "UTC0" } })[0]?.[0] ?? "").replace(/\s+/g, " ");
}

/** The C library's count of what the programs waited for have used. */
function openUsage(): (into: Uint8Array) => number {
  const name = process.platform === "darwin" ? "/usr/lib/libSystem.B.dylib" : "libc.so.6";
  const { symbols } = dlopen(name, { getrusage: { args: ["i32", "ptr"], returns: "i32" } });
  return (into) => symbols.getrusage(-1, into);
}
let usage: ((into: Uint8Array) => number) | undefined;
/** The seconds of processor time of the programs this one has waited for, as `times` counts them, `%.2f`. Where the system does not tell, it is a fault and no figure: the gate would admit too much on a wrong one. */
export function childSeconds(): string {
  // Two times of a whole second in 8 bytes and its millionths in the next 4 of 8, then figures that nothing here reads.
  const into = new Uint8Array(256);
  usage ??= openUsage();
  if (usage(into) !== 0) throw new Error("getrusage gave no figure for the programs waited for");
  const view = new DataView(into.buffer);
  const milliseconds = (at: number): number => Number(view.getBigInt64(at, true)) * 1000 + Math.round(view.getInt32(at + 8, true) / 1000);
  return ((milliseconds(0) + milliseconds(16)) / 1000).toFixed(2);
}
/** `$BASHPID` as `bionic_id` finds it: this process's id. A subshell is no process here, so it has the same one; the number drawn beside it is what tells two names apart. */
export function ownId(_: Shell): string {
  return String(process.pid);
}

// ---- exported names

/** The locale names a script set for itself, without those given: an exported one is no longer its own. */
function lessOwn(st: Shell, names: readonly string[]): Shell["ownLocale"] {
  const own: Partial<Record<LocaleName, string>> = { ...st.ownLocale };
  for (const name of ["LC_ALL", "LC_COLLATE", "LC_CTYPE", "LANG"] as const) if (names.includes(name)) delete own[name];
  return own;
}
/** `export NAME=value` */
export function exportVar(st: Shell, name: string, value: string): void {
  st.env = { ...st.env, [name]: value };
  st.ownLocale = lessOwn(st, [name]);
}
/** `unset NAME` and `export -n NAME` for an exported name. */
export function unexport(st: Shell, name: string): void {
  const { [name]: _, ...others } = st.env;
  st.env = others;
  st.ownLocale = lessOwn(st, [name]);
}
/** `f` with `NAME=value` before it: the names are exported while `run` runs, then put back as they were. */
export function withEnv(st: Shell, names: Readonly<Record<string, string>>, run: () => never): never;
export function withEnv<T>(st: Shell, names: Readonly<Record<string, string>>, run: () => Promise<T>): Promise<T>;
export function withEnv<T>(st: Shell, names: Readonly<Record<string, string>>, run: () => T): T;
export function withEnv(st: Shell, names: Readonly<Record<string, string>>, run: () => unknown): unknown {
  const given = Object.keys(names);
  const before = { env: st.env, ownLocale: st.ownLocale };
  st.env = { ...st.env, ...names };
  st.ownLocale = lessOwn(st, given);
  return during(run, () => {
    const env: Record<string, string> = { ...st.env };
    for (const name of given) {
      const was = before.env[name];
      if (was === undefined) delete env[name];
      else env[name] = was;
    }
    st.env = env;
    const taken = Object.entries(before.ownLocale).filter(([name]) => given.includes(name));
    st.ownLocale = { ...lessOwn(st, given), ...Object.fromEntries(taken) };
  });
}

// ---- chance

/** `$RANDOM`: 0 to 32767. */
export function random(): number {
  return randomInt(32768);
}
/** `od -An -N<bytes> -tx1 /dev/urandom | tr -d ' \n'` */
export function randomHex(bytes: number): string {
  return randomBytes(bytes).toString("hex");
}
