// Other programs: run to their end, and asked about. A module never names `process`.
import { spawnSync } from "node:child_process";
import { randomInt } from "node:crypto";
import { accessSync, closeSync, constants, openSync, statSync } from "node:fs";
import { constants as system } from "node:os";
import { isAbsolute, resolve } from "node:path/posix";
import type { Answer, BashVersion, LocaleName, Shell } from "../shapes.ts";
import { atLeast } from "./codes.ts";
import { codeOf } from "./fs.ts";
import { streamOf } from "./out.ts";
import { decode, encode } from "./text.ts";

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

// ---- getting one ready

/** Where a stream goes: as the options say, to a writer of the state, or kept. */
type Place = "keep" | "null" | "out" | Path | Write;
interface Wants {
  readonly out: Place;
  readonly err: Place;
  readonly input: NonNullable<RunOptions["input"]>;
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

/**
 * The words that start a program by way of sh, which then gives its place up to it, so its id and its environment are what
 * they would have been. It is the way to what a call of the system cannot ask for: one stream joined to another, a
 * limit, and a word that holds bytes which are no text. An argument is text, so those are written in
 * it as numbers, and sh makes them bytes again.
 */
function bySh(words: readonly string[], how: { readonly joined: boolean; readonly within: number | undefined }): readonly string[] {
  const lines: string[] = [];
  const plain = words.every((word) => word.isWellFormed());
  if (!plain) {
    lines.push("set --");
    for (const word of words) {
      const numbers = [...encode(word)].map((byte) => `\\${byte.toString(8).padStart(3, "0")}`).join("");
      lines.push(`_bionic_w=$(printf '${numbers}.')`, `set -- "$@" "\${_bionic_w%.}"`);
    }
    lines.push("unset _bionic_w");
  }
  const joined = how.joined ? " 2>&1" : "";
  if (how.within === undefined) lines.push(`exec "$@"${joined}`);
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
    return at === undefined ? { stream: "pipe", taker: to } : { stream: at };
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
  const helped = joined || options.within !== undefined || !words.every((word) => word.isWellFormed());
  return {
    ...(helped
      ? { file: SH, name: "sh", args: bySh(words, { joined, within: options.within }) }
      : { file: isAbsolute(found.at) ? found.at : `${folder}/${found.at}`, name, args: words.slice(1) }),
    env,
    // Where the script's folder was removed under it, a program still starts, and finds nothing where it stands.
    folder: there ? folder : "/",
    stdio: [input, out.stream, err.stream],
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

// ---- waiting

/** `sleep <seconds>` where no trap is set: a short wait for a lock. */
export function sleep(seconds: number): void {
  Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, seconds * 1000);
}

// ---- processes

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
/** `LC_ALL=C TZ=UTC0 ps -o lstart= -p <pid>`, each run of spaces made one: what tells a holder from a later process of the same id. */
export function startOf(st: Shell, pid: number): string {
  return (ps(st, ["lstart"], ["-p", String(pid)], { env: { LC_ALL: "C", TZ: "UTC0" } })[0]?.[0] ?? "").replace(/\s+/g, " ");
}

// ---- exported names

/** The locale names a script set for itself, without those given: an exported one is no longer its own. */
function lessOwn(st: Shell, names: readonly string[]): Shell["ownLocale"] {
  const own: Partial<Record<LocaleName, string>> = { ...st.ownLocale };
  for (const name of ["LC_ALL", "LC_COLLATE", "LC_CTYPE", "LANG"] as const) if (names.includes(name)) delete own[name];
  return own;
}
/** `unset NAME` and `export -n NAME` for an exported name. */
export function unexport(st: Shell, name: string): void {
  const { [name]: _, ...others } = st.env;
  st.env = others;
  st.ownLocale = lessOwn(st, [name]);
}

// ---- chance

/** `$RANDOM`: 0 to 32767. */
export function random(): number {
  return randomInt(32768);
}
